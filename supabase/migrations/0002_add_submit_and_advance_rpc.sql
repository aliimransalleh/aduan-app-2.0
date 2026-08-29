-- Centralizes the two write operations both apps need, so any future
-- client (not just these two front ends) gets consistent behaviour.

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
  p_zone_fallback boolean
) returns aduan2.aduan_work_orders
language plpgsql
security definer
set search_path = aduan2
as $$
declare
  v_id text;
  v_row aduan2.aduan_work_orders;
begin
  -- Dedup: merge into an existing open ticket on the same asset + complaint
  -- type rather than opening a duplicate (architecture note §6).
  if not p_zone_fallback then
    update aduan2.aduan_work_orders
      set report_count = report_count + 1, updated_at = now()
      where asset_id = p_asset_id and label = p_label and status <> 'resolved'
      returning id into v_id;
  end if;

  if v_id is null then
    v_id := 'WO-CIT-' || to_char(now(), 'YYMMDDHH24MISS') || '-' || substr(md5(random()::text), 1, 4);
    insert into aduan2.aduan_work_orders
      (id, source, asset_id, asset_name, zone_id, type, label, priority, sla_hours, status, remark, photo_data_url)
    values
      (v_id, 'citizen', p_asset_id, p_asset_name, p_zone_id, p_type, p_label, p_priority, p_sla_hours, 'acknowledged', p_remark, p_photo_data_url);
  end if;

  select * into v_row from aduan2.aduan_work_orders where id = v_id;
  return v_row;
end;
$$;

grant execute on function aduan2.submit_complaint(text,text,text,text,text,text,int,text,text,boolean) to anon, authenticated;

create or replace function aduan2.advance_status(p_id text) returns aduan2.aduan_work_orders
language plpgsql
security definer
set search_path = aduan2
as $$
declare
  v_row aduan2.aduan_work_orders;
  v_stages text[];
  v_idx int;
  v_next text;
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
  update aduan2.aduan_work_orders set status = v_next, updated_at = now() where id = p_id returning * into v_row;
  return v_row;
end;
$$;

grant execute on function aduan2.advance_status(text) to anon, authenticated;
