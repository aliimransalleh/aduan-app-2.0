-- The citizen app used to fake a map: nine baked-in raster tiles and assets
-- placed by map_x/map_y percentages across that image. That capped the map at
-- one small fixed area with no real zoom. Moving to a real slippy map (OSM via
-- Leaflet) needs real coordinates.
--
-- lat/lon here are the existing map_x/map_y percentages converted through the
-- inverse Web Mercator of the tile block the demo already used, so the demo
-- layout is preserved exactly — the assets keep their relative positions and
-- still land on real streets.
--
-- map_x/map_y are kept (nothing else reads them today) as the fallback for any
-- asset that has no surveyed coordinate yet; a real council rollout would
-- populate lat/lon from its GIS and drop the percentage columns.

alter table aduan2.cafm_assets add column lat double precision;
alter table aduan2.cafm_assets add column lon double precision;

update aduan2.cafm_assets set lat = 2.947649, lon = 101.776300 where id = 'SP-JLN12-0047';
update aduan2.cafm_assets set lat = 2.948307, lon = 101.777042 where id = 'SP-JLN12-0051';
update aduan2.cafm_assets set lat = 2.946332, lon = 101.774982 where id = 'SP-CCTV-0512';
update aduan2.cafm_assets set lat = 2.945921, lon = 101.776794 where id = 'SP-DRN-1187';
update aduan2.cafm_assets set lat = 2.948637, lon = 101.774158 where id = 'SP-BIN-0334';
update aduan2.cafm_assets set lat = 2.946991, lon = 101.777618 where id = 'SP-TREE-0022';
update aduan2.cafm_assets set lat = 2.949789, lon = 101.773004 where id = 'SP-PARK-011';
update aduan2.cafm_assets set lat = 2.949295, lon = 101.774652 where id = 'SP-DRN-0090';
update aduan2.cafm_assets set lat = 2.945345, lon = 101.778278 where id = 'SP-CCTV-0233';
update aduan2.cafm_assets set lat = 2.947978, lon = 101.776630 where id = 'SP-BIN-0117';
update aduan2.cafm_assets set lat = 2.944851, lon = 101.773663 where id = 'SP-JLN04-0019';
