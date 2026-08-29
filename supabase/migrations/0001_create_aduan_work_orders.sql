create table aduan2.aduan_work_orders (
  id text primary key,
  source text not null check (source in ('iot','citizen')),
  asset_id text,
  asset_name text not null,
  zone_id text,
  type text not null,
  label text not null,
  priority text not null check (priority in ('low','medium','high','emergency')),
  sla_hours integer,
  status text not null check (status in ('acknowledged','assigned','dispatched','in_progress','resolved')),
  submitted_at timestamptz not null default now(),
  report_count integer not null default 1,
  remark text,
  photo_data_url text,
  updated_at timestamptz not null default now()
);

create index aduan_work_orders_status_idx on aduan2.aduan_work_orders (status);
create index aduan_work_orders_asset_idx on aduan2.aduan_work_orders (asset_id, label);

alter table aduan2.aduan_work_orders enable row level security;

-- Demo/prototype policy: this table holds fictional mock data only.
-- Open read/write so the citizen app and dashboard can both operate
-- without an auth layer, matching the current prototype's scope.
-- TODO before any real launch: replace with scoped policies once an
-- auth layer exists (see README "Known gaps").
create policy "public read" on aduan2.aduan_work_orders for select using (true);
create policy "public insert" on aduan2.aduan_work_orders for insert with check (true);
create policy "public update" on aduan2.aduan_work_orders for update using (true);
