-- Aduan App 2.0 lives in its own schema so it can share the "Smart City App"
-- Supabase project with the original MBSP prototype (public schema) without
-- table-name collisions. PostgREST only exposes schemas listed in
-- pgrst.db_schemas, so we add aduan2 alongside public and ask PostgREST to
-- reload its config.

create schema if not exists aduan2;

alter role authenticator set pgrst.db_schemas = 'public, aduan2';
notify pgrst, 'reload config';

-- A fresh schema doesn't inherit public's default grants to anon/authenticated.
grant usage on schema aduan2 to anon, authenticated, service_role;
grant all on all tables in schema aduan2 to anon, authenticated, service_role;
grant all on all sequences in schema aduan2 to anon, authenticated, service_role;
alter default privileges in schema aduan2 grant all on tables to anon, authenticated, service_role;
alter default privileges in schema aduan2 grant all on sequences to anon, authenticated, service_role;
