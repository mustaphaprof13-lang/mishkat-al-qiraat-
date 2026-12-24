-- Mishkat Al-Qiraat — security lockdown baseline
-- Safe default: no browser role receives table access until reviewed policies
-- and explicit grants are added in a later migration.
BEGIN;

DO $$
DECLARE
  item record;
BEGIN
  FOR item IN
    SELECT tablename
    FROM pg_tables
    WHERE schemaname = 'public'
  LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', item.tablename);
    EXECUTE format('REVOKE ALL PRIVILEGES ON TABLE public.%I FROM anon, authenticated', item.tablename);
  END LOOP;
END
$$;

REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  REVOKE ALL ON TABLES FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  REVOKE ALL ON SEQUENCES FROM anon, authenticated;

COMMIT;

-- This migration intentionally grants no client access. The application remains
-- unavailable until identity mapping, table grants, and narrowly scoped RLS
-- policies are reviewed and tested. Never disable RLS to make a page work.
