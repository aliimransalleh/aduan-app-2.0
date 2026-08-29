-- Seed the asset registry with the assets the citizen app already references
-- (previously hardcoded JS mock data — now the real source of truth), plus
-- the zones referenced by existing seed work orders.

-- Fictional demo town ("Bandar Meranti") — not a real municipality or address.
insert into aduan2.zones (id, name, responsible_contractor) values
  ('Z-14', 'Taman Meranti Tengah', 'Cahaya Elektrik Sdn Bhd'),
  ('Z-11', 'Taman Meranti Utara', 'Bina Awam & Perparitan Sdn Bhd'),
  ('Z-08', 'Bandar Baru Jaya', 'Jaya Infra Services'),
  ('Z-09', 'Kampung Sungai Baru', 'Unit Tindak Balas Zon'),
  ('Z-05', 'Taman Bukit Indah', 'Bina Awam & Perparitan Sdn Bhd');

insert into aduan2.cafm_assets (id, type, street, zone_id, map_x, map_y, install_date) values
  ('SP-JLN12-0047', 'streetlight', 'Jalan Meranti 12', 'Z-14', 54, 44, '2021-03-14'),
  ('SP-JLN12-0051', 'streetlight', 'Jalan Meranti 12', 'Z-14', 63, 36, '2021-03-14'),
  ('SP-CCTV-0512',  'cctv',        'Jalan Angsana Utama', 'Z-14', 38, 60, '2022-07-01'),
  ('SP-DRN-1187',   'drainage',    'Lorong Meranti 3', 'Z-14', 60, 65, '2019-11-20'),
  ('SP-BIN-0334',   'bin',         'Taman Bukit Indah', 'Z-14', 28, 32, '2023-01-05'),
  ('SP-TREE-0022',  'tree',        'Jalan Meranti 12', 'Z-14', 70, 52, null),
  ('SP-PARK-011',   'park',        'Taman Cempaka', 'Z-14', 14, 18, '2020-06-10'),
  -- Spread across the demo map rather than stacked on the centre point: the
  -- citizen picker pans the map per asset, so co-located assets would look
  -- like the map is stuck and their markers would overlap into one blob.
  ('SP-DRN-0090',   'drainage',    'Jalan Besar Taman Meranti', 'Z-11', 34, 24, '2018-09-01'),
  ('SP-CCTV-0233',  'cctv',        'Jalan Berjaya 4', 'Z-08', 78, 72, '2022-02-18'),
  ('SP-BIN-0117',   'bin',         'Jalan Meranti 12', 'Z-14', 58, 40, '2023-01-05'),
  ('SP-JLN04-0019', 'streetlight', 'Jalan Cempaka', 'Z-05', 22, 78, '2020-04-22');
