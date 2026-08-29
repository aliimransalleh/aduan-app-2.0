-- Replaces the old "assign a free-text crew name" action with assigning a
-- named internal staff member. Assigning staff is also the moment a ticket
-- actually becomes "Assigned" — previously assignment and status advance were
-- two disconnected manual actions, so a ticket could sit "Assigned" with
-- nobody actually assigned to it.

create or replace function aduan2.assign_staff(
  p_id text,
  p_staff_id text,
  p_contractor_required boolean default false,
  p_officer_name text default null
) returns aduan2.aduan_work_orders
language plpgsql
security definer
set search_path = aduan2
as $$
declare
  v_row aduan2.aduan_work_orders;
  v_staff aduan2.staff;
  v_from_status text;
  v_next_status text;
  v_note text;
begin
  select * into v_row from aduan2.aduan_work_orders where id = p_id;
  if v_row is null then
    raise exception 'not_found';
  end if;

  select * into v_staff from aduan2.staff where id = p_staff_id;
  if v_staff is null then
    raise exception 'staff_not_found';
  end if;

  v_from_status := v_row.status;
  v_next_status := v_row.status;
  if v_row.status = 'acknowledged' then
    v_next_status := case when v_row.priority = 'emergency' then 'dispatched' else 'assigned' end;
  end if;

  update aduan2.aduan_work_orders
    set assigned_staff_id = p_staff_id,
        contractor_required = p_contractor_required,
        status = v_next_status,
        officer_name = coalesce(p_officer_name, officer_name),
        updated_at = now()
    where id = p_id
    returning * into v_row;

  v_note := 'Ditugaskan kepada ' || v_staff.name || ' (' || v_staff.role || ')'
    || case when p_contractor_required then ' — kontraktor aset turut diperlukan' else '' end;

  insert into aduan2.work_order_events (work_order_id, event_type, from_status, to_status, officer_name, note)
    values (p_id, 'assigned', v_from_status, v_next_status, p_officer_name, v_note);

  return v_row;
end;
$$;

grant execute on function aduan2.assign_staff(text,text,boolean,text) to anon, authenticated;
