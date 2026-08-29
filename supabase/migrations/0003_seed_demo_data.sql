-- Demo seed data — fictional tickets for the demo town ("Bandar Meranti"),
-- used to populate the dashboard on first load.

insert into aduan2.aduan_work_orders
  (id, source, asset_id, asset_name, zone_id, type, label, priority, sla_hours, status, submitted_at, report_count, remark)
values
  ('WO-IOT-2291','iot','SP-JLN12-0047','Lampu Jalan SP-JLN12-0047','Z-14','streetlight','Tiada bekalan elektrik','medium',48,'assigned', now() - interval '28 hours', 1, null),
  ('WO-CIT-2287','citizen','SP-DRN-0090','Perparitan SP-DRN-0090','Z-11','drainage','Penutup hilang (bahaya keselamatan)','high',6,'in_progress', now() - interval '5 hours', 2, 'Penutup longkang hilang berhampiran pejalan kaki, berbahaya waktu malam.'),
  ('WO-IOT-2299','iot','SP-CCTV-0233','CCTV SP-CCTV-0233','Z-08','cctv','Tidak berfungsi','medium',48,'acknowledged', now() - interval '2 hours', 1, null),
  ('WO-CIT-2301','citizen',null,'Laporan zon — berhampiran Sungai Meranti','Z-09','zone','Banjir','emergency',null,'dispatched', now() - interval '1 hours', 5, 'Air naik dengan cepat, beberapa kereta terperangkap.'),
  ('WO-CIT-2298','citizen','SP-BIN-0117','Tong Sampah SP-BIN-0117','Z-14','bin','Melimpah','medium',24,'resolved', now() - interval '40 hours', 1, null),
  ('WO-IOT-2276','iot','SP-JLN04-0019','Lampu Jalan SP-JLN04-0019','Z-05','streetlight','Tiang senget atau roboh','high',12,'in_progress', now() - interval '9 hours', 1, null);
