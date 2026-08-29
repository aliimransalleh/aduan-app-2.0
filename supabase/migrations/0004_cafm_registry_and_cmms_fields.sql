-- A. Asset registry (CAFM) — the citizen app's "nearby assets" list currently
-- reads from hardcoded JS mock data; this makes it a real registry.
create table aduan2.cafm_assets (
  id text primary key,
  type text not null,
  street text,
  zone_id text,
  map_x numeric not null, -- % position on the demo map canvas (0-100) — this
  map_y numeric not null, -- prototype doesn't have real per-asset GPS coords yet
  status text not null default 'active' check (status in ('active','maintenance','decommissioned')),
  install_date date,
  last_photo_url text,
  created_at timestamptz not null default now()
);

alter table aduan2.cafm_assets enable row level security;
create policy "public read assets" on aduan2.cafm_assets for select using (true);

-- B. Zones + responsible contractor
create table aduan2.zones (
  id text primary key,
  name text not null,
  responsible_contractor text
);

alter table aduan2.zones enable row level security;
create policy "public read zones" on aduan2.zones for select using (true);

-- B/C/E. Work order additions: crew assignment, close-out proof, last-touched officer
alter table aduan2.aduan_work_orders add column assigned_crew text;
alter table aduan2.aduan_work_orders add column closure_photo_url text;
alter table aduan2.aduan_work_orders add column officer_name text;

-- 1. Optional citizen contact info (for future status notifications)
alter table aduan2.aduan_work_orders add column citizen_name text;
alter table aduan2.aduan_work_orders add column citizen_phone text;

-- D. Audit trail — every assignment / status change, who did it, and when.
create table aduan2.work_order_events (
  id bigint generated always as identity primary key,
  work_order_id text not null references aduan2.aduan_work_orders(id) on delete cascade,
  event_type text not null check (event_type in ('submitted','assigned','status_change')),
  from_status text,
  to_status text,
  officer_name text,
  note text,
  created_at timestamptz not null default now()
);
create index work_order_events_wo_idx on aduan2.work_order_events (work_order_id, created_at);

alter table aduan2.work_order_events enable row level security;
create policy "public read events" on aduan2.work_order_events for select using (true);
create policy "public insert events" on aduan2.work_order_events for insert with check (true);
