const JSON_HEADERS = { 'content-type': 'application/json; charset=utf-8' };
const ASSET_TYPES = ['streetlight', 'cctv', 'drainage', 'bin', 'road', 'tree', 'park', 'zone'];
const PRIORITIES = ['low', 'medium', 'high', 'emergency'];
const MAX_REMARK = 500;
const MAX_PHOTO_BYTES = 900 * 1024; // ~900KB data-URL cap (client already downsamples to ~JPEG q0.72 @1000px)
const MAX_NAME = 100;
const MAX_PHONE = 20;
const MAX_CREW = 150;

function json(data, status) {
  return new Response(JSON.stringify(data), { status: status || 200, headers: JSON_HEADERS });
}
function badRequest(msg) { return json({ error: msg }, 400); }

// Aduan 2.0's tables live in the `aduan2` Postgres schema (shares the Supabase
// project with the original MBSP prototype's `public` schema) — PostgREST
// needs the *-Profile headers to route requests there instead of public.
function sb(env, path, init) {
  const url = env.SUPABASE_URL.replace(/\/$/, '') + '/rest/v1' + path;
  const method = (init && init.method) || 'GET';
  const profileHeader = method === 'GET' || method === 'HEAD' ? 'Accept-Profile' : 'Content-Profile';
  const headers = Object.assign(
    {
      apikey: env.SUPABASE_ANON_KEY,
      authorization: 'Bearer ' + env.SUPABASE_ANON_KEY,
      'content-type': 'application/json',
      [profileHeader]: 'aduan2',
    },
    (init && init.headers) || {}
  );
  return fetch(url, Object.assign({}, init, { headers }));
}

function isNonEmptyStr(v, max) {
  return typeof v === 'string' && v.trim().length > 0 && v.length <= (max || 300);
}
function isValidPhoto(v) {
  return typeof v === 'string' && v.startsWith('data:image/') && v.length <= MAX_PHOTO_BYTES;
}

async function rpcErrorMessage(res) {
  const text = await res.text().catch(function () { return ''; });
  try {
    const parsed = JSON.parse(text);
    return parsed && parsed.message;
  } catch (e) {
    return null;
  }
}

const COMPLAINT_SELECT = '*,staff(id,name,role,phone)';

async function listComplaints(env) {
  const res = await sb(env, '/aduan_work_orders?select=' + COMPLAINT_SELECT + '&order=submitted_at.desc');
  if (!res.ok) return json({ error: 'upstream_error' }, 502);
  const rows = await res.json();
  return json(rows);
}

async function getComplaint(env, id) {
  const res = await sb(env, '/aduan_work_orders?select=' + COMPLAINT_SELECT + '&id=eq.' + encodeURIComponent(id));
  if (!res.ok) return json({ error: 'upstream_error' }, 502);
  const rows = await res.json();
  if (!rows[0]) return json({ error: 'not_found' }, 404);
  return json(rows[0]);
}

async function getComplaintEvents(env, id) {
  const res = await sb(env, '/work_order_events?select=*&work_order_id=eq.' + encodeURIComponent(id) + '&order=created_at.asc');
  if (!res.ok) return json({ error: 'upstream_error' }, 502);
  const rows = await res.json();
  return json(rows);
}

async function listAssets(env) {
  const res = await sb(env, '/cafm_assets?select=*&order=id.asc');
  if (!res.ok) return json({ error: 'upstream_error' }, 502);
  const rows = await res.json();
  return json(rows);
}

async function listZones(env) {
  const res = await sb(env, '/zones?select=*,areas(id,name)&order=id.asc');
  if (!res.ok) return json({ error: 'upstream_error' }, 502);
  const rows = await res.json();
  return json(rows);
}

async function listStaff(env) {
  const res = await sb(env, '/staff?select=*&order=role.asc,name.asc');
  if (!res.ok) return json({ error: 'upstream_error' }, 502);
  const rows = await res.json();
  return json(rows);
}

async function submitComplaint(env, request) {
  let body;
  try { body = await request.json(); } catch (e) { return badRequest('invalid_json'); }

  const zoneFallback = !!body.zoneFallback;
  if (!isNonEmptyStr(body.label, 200)) return badRequest('label is required');
  if (!PRIORITIES.includes(body.priority)) return badRequest('invalid priority');
  if (body.slaHours != null && (typeof body.slaHours !== 'number' || body.slaHours < 0 || body.slaHours > 1000))
    return badRequest('invalid slaHours');
  if (body.remark != null && (typeof body.remark !== 'string' || body.remark.length > MAX_REMARK))
    return badRequest('remark too long');
  if (body.photoDataUrl != null && !isValidPhoto(body.photoDataUrl)) return badRequest('invalid photoDataUrl');
  if (body.citizenName != null && (typeof body.citizenName !== 'string' || body.citizenName.length > MAX_NAME))
    return badRequest('citizenName too long');
  if (body.citizenPhone != null && (typeof body.citizenPhone !== 'string' || body.citizenPhone.length > MAX_PHONE))
    return badRequest('citizenPhone too long');

  if (!zoneFallback) {
    if (!isNonEmptyStr(body.assetId, 100)) return badRequest('assetId is required');
    if (!isNonEmptyStr(body.assetName, 200)) return badRequest('assetName is required');
    if (!ASSET_TYPES.includes(body.type)) return badRequest('invalid type');
  } else if (body.type && !ASSET_TYPES.includes(body.type)) {
    return badRequest('invalid type');
  }

  const payload = {
    p_asset_id: zoneFallback ? null : body.assetId,
    p_asset_name: zoneFallback ? (body.assetName || 'Laporan zon — berhampiran lokasi pin') : body.assetName,
    p_zone_id: body.zoneId || 'Z-14',
    p_type: zoneFallback ? 'zone' : body.type,
    p_label: body.label,
    p_priority: body.priority,
    p_sla_hours: body.slaHours != null ? body.slaHours : null,
    p_remark: body.remark || null,
    p_photo_data_url: body.photoDataUrl || null,
    p_zone_fallback: zoneFallback,
    p_citizen_name: (body.citizenName && body.citizenName.trim()) || null,
    p_citizen_phone: (body.citizenPhone && body.citizenPhone.trim()) || null,
  };

  const res = await sb(env, '/rpc/submit_complaint', { method: 'POST', body: JSON.stringify(payload) });
  if (!res.ok) {
    const text = await res.text().catch(function () { return ''; });
    return json({ error: 'upstream_error', detail: text.slice(0, 300) }, 502);
  }
  const row = await res.json();
  return json(row, 201);
}

async function advanceStatus(env, id, request) {
  let body = {};
  try { body = await request.json(); } catch (e) { /* body optional */ }

  if (body.officerName != null && (typeof body.officerName !== 'string' || body.officerName.length > MAX_NAME))
    return badRequest('officerName too long');
  if (body.closurePhotoDataUrl != null && !isValidPhoto(body.closurePhotoDataUrl))
    return badRequest('invalid closurePhotoDataUrl');

  const payload = {
    p_id: id,
    p_officer_name: (body.officerName && body.officerName.trim()) || null,
    p_closure_photo_url: body.closurePhotoDataUrl || null,
  };

  const res = await sb(env, '/rpc/advance_status', { method: 'POST', body: JSON.stringify(payload) });
  if (!res.ok) {
    const message = await rpcErrorMessage(res);
    if (message === 'closure_photo_required') return json({ error: 'closure_photo_required' }, 409);
    if (message === 'not_found') return json({ error: 'not_found' }, 404);
    return json({ error: 'upstream_error' }, 502);
  }
  const row = await res.json();
  if (!row || (Array.isArray(row) && !row.length)) return json({ error: 'not_found' }, 404);
  return json(Array.isArray(row) ? row[0] : row);
}

async function assignCrew(env, id, request) {
  let body;
  try { body = await request.json(); } catch (e) { return badRequest('invalid_json'); }

  if (!isNonEmptyStr(body.crew, MAX_CREW)) return badRequest('crew is required');
  if (body.officerName != null && (typeof body.officerName !== 'string' || body.officerName.length > MAX_NAME))
    return badRequest('officerName too long');

  const payload = {
    p_id: id,
    p_crew: body.crew.trim(),
    p_officer_name: (body.officerName && body.officerName.trim()) || null,
  };

  const res = await sb(env, '/rpc/assign_crew', { method: 'POST', body: JSON.stringify(payload) });
  if (!res.ok) {
    const message = await rpcErrorMessage(res);
    if (message === 'not_found') return json({ error: 'not_found' }, 404);
    return json({ error: 'upstream_error' }, 502);
  }
  const row = await res.json();
  if (!row || (Array.isArray(row) && !row.length)) return json({ error: 'not_found' }, 404);
  return json(Array.isArray(row) ? row[0] : row);
}

async function assignStaff(env, id, request) {
  let body;
  try { body = await request.json(); } catch (e) { return badRequest('invalid_json'); }

  if (!isNonEmptyStr(body.staffId, 100)) return badRequest('staffId is required');
  if (body.contractorRequired != null && typeof body.contractorRequired !== 'boolean')
    return badRequest('invalid contractorRequired');
  if (body.officerName != null && (typeof body.officerName !== 'string' || body.officerName.length > MAX_NAME))
    return badRequest('officerName too long');

  const payload = {
    p_id: id,
    p_staff_id: body.staffId,
    p_contractor_required: !!body.contractorRequired,
    p_officer_name: (body.officerName && body.officerName.trim()) || null,
  };

  const res = await sb(env, '/rpc/assign_staff', { method: 'POST', body: JSON.stringify(payload) });
  if (!res.ok) {
    const message = await rpcErrorMessage(res);
    if (message === 'not_found') return json({ error: 'not_found' }, 404);
    if (message === 'staff_not_found') return json({ error: 'staff_not_found' }, 400);
    return json({ error: 'upstream_error' }, 502);
  }
  const row = await res.json();
  if (!row || (Array.isArray(row) && !row.length)) return json({ error: 'not_found' }, 404);
  return json(Array.isArray(row) ? row[0] : row);
}

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    const path = url.pathname;

    if (!path.startsWith('/api/')) {
      return env.ASSETS.fetch(request);
    }

    try {
      if (path === '/api/complaints' && request.method === 'GET') return await listComplaints(env);
      if (path === '/api/complaints' && request.method === 'POST') return await submitComplaint(env, request);
      if (path === '/api/assets' && request.method === 'GET') return await listAssets(env);
      if (path === '/api/zones' && request.method === 'GET') return await listZones(env);
      if (path === '/api/staff' && request.method === 'GET') return await listStaff(env);

      let m = path.match(/^\/api\/complaints\/([^/]+)$/);
      if (m && request.method === 'GET') return await getComplaint(env, decodeURIComponent(m[1]));

      m = path.match(/^\/api\/complaints\/([^/]+)\/events$/);
      if (m && request.method === 'GET') return await getComplaintEvents(env, decodeURIComponent(m[1]));

      m = path.match(/^\/api\/complaints\/([^/]+)\/advance$/);
      if (m && request.method === 'POST') return await advanceStatus(env, decodeURIComponent(m[1]), request);

      m = path.match(/^\/api\/complaints\/([^/]+)\/assign$/);
      if (m && request.method === 'POST') return await assignCrew(env, decodeURIComponent(m[1]), request);

      m = path.match(/^\/api\/complaints\/([^/]+)\/assign-staff$/);
      if (m && request.method === 'POST') return await assignStaff(env, decodeURIComponent(m[1]), request);

      return json({ error: 'not_found' }, 404);
    } catch (err) {
      return json({ error: 'internal_error', detail: String((err && err.message) || err).slice(0, 300) }, 500);
    }
  },
};
