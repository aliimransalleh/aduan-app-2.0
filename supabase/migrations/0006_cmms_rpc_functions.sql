-- Replaces submit_complaint to accept optional citizen contact info and log
-- a 'submitted' event; adds assign_crew and a closure-photo-gated
-- advance_status.

create or replace function aduan2.submit_complaint(
  p_asset_id text,
  p_asset_name text,
  p_zone_id text,
  p_type text,
  p_label text,
  p_priority text,
  p_sla_hours int,
  p_remark text,
  p_photo_data_url text,
  p_zone_fallback boolean,
  p_citizen_name text default null,
  p_citizen_phone text default null
) returns aduan2.aduan_work_orders
language plpgsql
security definer
set search_path = aduan2
as $$
declare
  v_id text;
  v_row aduan2.aduan_work_orders;
  v_merged boolean := false;
begin
  if not p_zone_fallback then
    update aduan2.aduan_work_orders
      set report_count = report_count + 1, updated_at = now()
      where asset_id = p_asset_id and label = p_label and status <> 'resolved'
      returning id into v_id;
    if v_id is not null then v_merged := true; end if;
  end if;

  if v_id is null then
    v_id := 'WO-CIT-' || to_char(now(), 'YYMMDDHH24MISS') || '-' || substr(md5(random()::text), 1, 4);
    insert into aduan2.aduan_work_orders
      (id, source, asset_id, asset_name, zone_id, type, label, priority, sla_hours, status, remark, photo_data_url, citizen_name, citizen_phone)
    values
      (v_id, 'citizen', p_asset_id, p_asset_name, p_zone_id, p_type, p_label, p_priority, p_sla_hours, 'acknowledged', p_remark, p_photo_data_url, p_citizen_name, p_citizen_phone);
  end if;

  insert into aduan2.work_order_events (work_order_id, event_type, to_status, note)
    values (v_id, 'submitted', 'acknowledged', case when v_merged then 'Merged into existing ticket' else 'New citizen report' end);

  select * into v_row from aduan2.aduan_work_orders where id = v_id;
  return v_row;
end;
$$;

grant execute on function aduan2.submit_complaint(text,text,text,text,text,text,int,text,text,boolean,text,text) to anon, authenticated;

-- Old 10-arg signature is now shadowed by the 12-arg one above (Postgres
-- overloads by signature) — drop it so old callers get a clear error
-- instead of silently losing the new fields.
drop function if exists aduan2.submit_complaint(text,text,text,text,text,text,int,text,text,boolean);

create or replace function aduan2.assign_crew(
  p_id text,
  p_crew text,
  p_officer_name text default null
) returns aduan2.aduan_work_orders
language plpgsql
security definer
set search_path = aduan2
as $$
declare
  v_row aduan2.aduan_work_orders;
begin
  update aduan2.aduan_work_orders
    set assigned_crew = p_crew, officer_name = coalesce(p_officer_name, officer_name), updated_at = now()
    where id = p_id
    returning * into v_row;
  if v_row is null then
    raise exception 'not_found';
  end if;
  insert into aduan2.work_order_events (work_order_id, event_type, officer_name, note)
    values (p_id, 'assigned', p_officer_name, 'Assigned to ' || p_crew);
  return v_row;
end;
$$;

grant execute on function aduan2.assign_crew(text,text,text) to anon, authenticated;

create or replace function aduan2.advance_status(
  p_id text,
  p_officer_name text default null,
  p_closure_photo_url text default null
) returns aduan2.aduan_work_orders
language plpgsql
security definer
set search_path = aduan2
as $$
declare
  v_row aduan2.aduan_work_orders;
  v_stages text[];
  v_idx int;
  v_next text;
  v_from text;
begin
  select * into v_row from aduan2.aduan_work_orders where id = p_id;
  if v_row is null then
    raise exception 'not_found';
  end if;
  if v_row.priority = 'emergency' then
    v_stages := array['acknowledged','dispatched','in_progress','resolved'];
  else
    v_stages := array['acknowledged','assigned','in_progress','resolved'];
  end if;
  v_idx := array_position(v_stages, v_row.status);
  if v_idx is null or v_idx >= array_length(v_stages,1) then
    return v_row;
  end if;
  v_next := v_stages[v_idx+1];
  v_from := v_row.status;

  -- C. Require a close-out photo before a ticket can be marked resolved.
  if v_next = 'resolved' and p_closure_photo_url is null and v_row.closure_photo_url is null then
    raise exception 'closure_photo_required';
  end if;

  update aduan2.aduan_work_orders
    set status = v_next,
        updated_at = now(),
        officer_name = coalesce(p_officer_name, officer_name),
        closure_photo_url = coalesce(p_closure_photo_url, closure_photo_url)
    where id = p_id
    returning * into v_row;

  insert into aduan2.work_order_events (work_order_id, event_type, from_status, to_status, officer_name)
    values (p_id, 'status_change', v_from, v_next, p_officer_name);

  return v_row;
end;
$$;

grant execute on function aduan2.advance_status(text,text,text) to anon, authenticated;

-- Old 1-arg signature is now shadowed — drop it so old callers fail loudly.
drop function if exists aduan2.advance_status(text);
