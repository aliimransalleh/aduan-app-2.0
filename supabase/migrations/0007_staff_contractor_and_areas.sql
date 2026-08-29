-- Fixes the "flow is wrong" gaps flagged after the CAFM/CMMS round:
-- 1. A contractor belongs to the asset (fixed by contract), not to a ticket.
-- 2. Work orders get handed to a named internal staff member, not a contractor.
-- 3. A real CAFM registry needs a level above "zone" to zoom out to.

-- A. Areas — one level up from zones, for the CAFM registry tree.
create table aduan2.areas (
  id text primary key,
  name text not null
);

alter table aduan2.areas enable row level security;
create policy "public read areas" on aduan2.areas for select using (true);

insert into aduan2.areas (id, name) values
  ('AREA-01', 'Zon Utara'),
  ('AREA-02', 'Zon Selatan');

alter table aduan2.zones add column area_id text references aduan2.areas(id);

update aduan2.zones set area_id = 'AREA-01' where id in ('Z-14','Z-11','Z-05');
update aduan2.zones set area_id = 'AREA-02' where id in ('Z-08','Z-09');

-- B. Contractor is now a property of the asset (one fixed contractor per asset,
-- already under contract) instead of a free-text field typed per work order.
alter table aduan2.cafm_assets add column contractor text;

update aduan2.cafm_assets set contractor = 'Cahaya Elektrik & Pencahayaan Sdn Bhd' where id in ('SP-JLN12-0047','SP-JLN12-0051','SP-JLN04-0019');
update aduan2.cafm_assets set contractor = 'Bina Awam & Perparitan Sdn Bhd' where id in ('SP-DRN-1187','SP-DRN-0090');
update aduan2.cafm_assets set contractor = 'Jaya Sistem Keselamatan Sdn Bhd' where id in ('SP-CCTV-0512','SP-CCTV-0233');
update aduan2.cafm_assets set contractor = 'Hijau Landskap & Kebersihan Sdn Bhd' where id in ('SP-BIN-0334','SP-BIN-0117','SP-TREE-0022','SP-PARK-011');

-- C. Internal technical staff — who a work order actually gets handed to.
create table aduan2.staff (
  id text primary key,
  name text not null,
  role text not null,
  phone text,
  active boolean not null default true
);

alter table aduan2.staff enable row level security;
create policy "public read staff" on aduan2.staff for select using (true);

insert into aduan2.staff (id, name, role, phone) values
  ('STF-01', 'Azman Hashim', 'Juruteknik Elektrik', '012-3450101'),
  ('STF-02', 'Ravi Kumaran', 'Krew Perparitan/Awam', '012-3450102'),
  ('STF-03', 'Wei Ling Tan', 'Juruteknik CCTV & IT', '012-3450103'),
  ('STF-04', 'Faridah Zainal', 'Pegawai Landskap & Kebersihan', '012-3450104'),
  ('STF-05', 'Suresh Nair', 'Pegawai Penyelenggaraan Am', '012-3450105'),
  ('STF-06', 'Nur Aisyah Rahman', 'Penyelia Lapangan', '012-3450106');

-- D. A work order is handed to a staff member; whether the asset's on-file
-- contractor also needs to attend is a per-ticket flag the staff/admin sets.
alter table aduan2.aduan_work_orders add column assigned_staff_id text references aduan2.staff(id);
alter table aduan2.aduan_work_orders add column contractor_required boolean not null default false;
