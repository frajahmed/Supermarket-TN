-- =============================================================================
--  Test: Struktur-Invarianten der Mandantentrennung
--
--  Dieser Test gehört zu keiner einzelnen Migration. Er prüft nicht einzelne
--  Tabellen, sondern Regeln über ALLE Tabellen und Funktionen. Dadurch fällt
--  eine künftig hinzugefügte Tabelle ohne RLS automatisch durch die CI, auch
--  wenn niemand daran denkt, einen Test dafür zu schreiben.
--
--  Läuft nach allen Migrationen:
--    psql -v ON_ERROR_STOP=1 -f db/tests/000_isolation_invariants_test.sql
-- =============================================================================
\set QUIET on
BEGIN;

-- Tabellen ohne tenant_id, die bewusst global sind (Stammdaten, für alle gleich).
-- Wer hier etwas einträgt, muss begründen, warum die Daten keinem Mandanten gehören.
CREATE TEMP TABLE global_tables (name text PRIMARY KEY);
INSERT INTO global_tables VALUES
  ('currencies'), ('permissions'), ('role_permissions'), ('tax_rates'), ('tenants');

-- app.installation ist kein Mandantendatensatz, sondern die Identität des Servers
-- selbst (eine Zeile, enthält das Lizenz-Token). Sie ist für app_user vollständig
-- gesperrt und daher absichtlich ohne RLS.
CREATE TEMP TABLE no_rls_by_design (name text PRIMARY KEY);
INSERT INTO no_rls_by_design VALUES ('installation');

-- ---------- I1: app_user darf RLS nicht umgehen können ----------
DO $$
DECLARE r record;
BEGIN
  SELECT rolsuper, rolbypassrls, rolcreaterole, rolcreatedb INTO r
    FROM pg_roles WHERE rolname = 'app_user';
  IF r IS NULL THEN RAISE EXCEPTION 'I1 FAIL: Rolle app_user fehlt'; END IF;
  IF r.rolsuper OR r.rolbypassrls OR r.rolcreaterole OR r.rolcreatedb THEN
    RAISE EXCEPTION 'I1 FAIL: app_user hat zu viele Rechte (super=% bypassrls=% createrole=% createdb=%)',
      r.rolsuper, r.rolbypassrls, r.rolcreaterole, r.rolcreatedb;
  END IF;
  RAISE NOTICE 'I1 ok: app_user ohne SUPERUSER, BYPASSRLS, CREATEROLE, CREATEDB';
END $$;

-- ---------- I2: jede Tabelle mit tenant_id hat RLS, FORCE und eine Policy ----------
DO $$
DECLARE missing text;
BEGIN
  SELECT string_agg(
           c.relname || ' (' ||
           concat_ws(', ',
             CASE WHEN NOT c.relrowsecurity      THEN 'kein ENABLE' END,
             CASE WHEN NOT c.relforcerowsecurity THEN 'kein FORCE'  END,
             CASE WHEN NOT EXISTS (SELECT 1 FROM pg_policies p
                                    WHERE p.schemaname = 'app' AND p.tablename = c.relname)
                  THEN 'keine Policy' END) || ')', ', ' ORDER BY c.relname)
    INTO missing
    FROM pg_class c
   WHERE c.relnamespace = 'app'::regnamespace
     AND c.relkind = 'r'
     AND c.relname NOT IN (SELECT name FROM no_rls_by_design)
     AND EXISTS (SELECT 1 FROM pg_attribute a
                  WHERE a.attrelid = c.oid AND a.attname = 'tenant_id'
                    AND a.attnum > 0 AND NOT a.attisdropped)
     AND (NOT c.relrowsecurity
          OR NOT c.relforcerowsecurity
          OR NOT EXISTS (SELECT 1 FROM pg_policies p
                          WHERE p.schemaname = 'app' AND p.tablename = c.relname));
  IF missing IS NOT NULL THEN
    RAISE EXCEPTION 'I2 FAIL: Tabellen mit tenant_id ohne vollen RLS-Schutz: %', missing;
  END IF;
  RAISE NOTICE 'I2 ok: alle Tabellen mit tenant_id haben ENABLE, FORCE und Policy';
END $$;

-- ---------- I3: keine unbekannte Tabelle ohne tenant_id ----------
DO $$
DECLARE stray text;
BEGIN
  SELECT string_agg(c.relname, ', ' ORDER BY c.relname) INTO stray
    FROM pg_class c
   WHERE c.relnamespace = 'app'::regnamespace
     AND c.relkind = 'r'
     AND c.relname NOT IN (SELECT name FROM global_tables)
     AND c.relname NOT IN (SELECT name FROM no_rls_by_design)
     AND NOT EXISTS (SELECT 1 FROM pg_attribute a
                      WHERE a.attrelid = c.oid AND a.attname = 'tenant_id'
                        AND a.attnum > 0 AND NOT a.attisdropped);
  IF stray IS NOT NULL THEN
    RAISE EXCEPTION 'I3 FAIL: Tabelle ohne tenant_id und ohne Eintrag in der Ausnahmeliste: %. '
                    'Entweder tenant_id plus RLS ergänzen oder die Ausnahme hier begründen.', stray;
  END IF;
  RAISE NOTICE 'I3 ok: jede Tabelle hat tenant_id oder steht begründet in der Ausnahmeliste';
END $$;

-- ---------- I4: SECURITY DEFINER nur mit festem search_path ----------
DO $$
DECLARE bad text;
BEGIN
  SELECT string_agg(n.nspname || '.' || p.proname, ', ' ORDER BY p.proname) INTO bad
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
   WHERE n.nspname IN ('app', 'auth')
     AND p.prosecdef
     AND (p.proconfig IS NULL
          OR NOT EXISTS (SELECT 1 FROM unnest(p.proconfig) k WHERE k LIKE 'search_path=%'));
  IF bad IS NOT NULL THEN
    RAISE EXCEPTION 'I4 FAIL: SECURITY DEFINER ohne festes search_path: %', bad;
  END IF;
  RAISE NOTICE 'I4 ok: jede SECURITY-DEFINER-Funktion hat ein festes search_path';
END $$;

-- ---------- I5: app_user hat keine Rechte auf die Server-Identität ----------
DO $$
DECLARE granted text;
BEGIN
  SELECT string_agg(privilege_type, ', ') INTO granted
    FROM information_schema.table_privileges
   WHERE table_schema = 'app' AND table_name = 'installation' AND grantee = 'app_user';
  IF granted IS NOT NULL THEN
    RAISE EXCEPTION 'I5 FAIL: app_user hat Rechte auf app.installation (%). Das Lizenz-Token wäre lesbar.', granted;
  END IF;
  RAISE NOTICE 'I5 ok: app.installation ist für app_user gesperrt';
END $$;

-- ---------- I6: fremder Mandant ist in KEINER Tabelle sichtbar ----------
-- Zwei Mandanten mit je einer Zeile in jeder Tabelle anzulegen wäre nicht wartbar.
-- Stattdessen: Kontext auf einen Mandanten setzen, der nichts besitzt. Danach muss
-- jede Tabelle, die app_user lesen darf, leer sein. Eine fehlende oder zu weite
-- Policy fällt hier sofort auf, egal welche Tabelle neu hinzukommt.
INSERT INTO app.tenants (id, slug, name)
VALUES ('00000000-dead-beef-0000-000000000001', 'audit-fremd', 'Fremder Mandant');

DO $$
DECLARE
  names text[];
  name text;
  n bigint;
  leaks text := '';
  checked int := 0;
BEGIN
  -- Liste vor dem Rollenwechsel einsammeln: app_user darf die Temp-Tabellen nicht lesen.
  SELECT array_agg(c.relname ORDER BY c.relname) INTO names
    FROM pg_class c
   WHERE c.relnamespace = 'app'::regnamespace
     AND c.relkind = 'r'
     AND c.relname NOT IN (SELECT g.name FROM global_tables g)
     AND c.relname NOT IN (SELECT d.name FROM no_rls_by_design d)
     AND has_table_privilege('app_user', c.oid, 'SELECT');

  PERFORM set_config('app.tenant_id', '00000000-dead-beef-0000-000000000001', true);
  PERFORM set_config('app.user_id',   '00000000-dead-beef-0000-0000000000ff', true);
  PERFORM set_config('app.role',      'owner', true);
  PERFORM set_config('app.store_ids', '', true);
  SET LOCAL ROLE app_user;

  FOREACH name IN ARRAY names LOOP
    EXECUTE format('SELECT count(*) FROM app.%I', name) INTO n;
    checked := checked + 1;
    IF n > 0 THEN
      leaks := leaks || format('%s (%s Zeilen), ', name, n);
    END IF;
  END LOOP;

  RESET ROLE;
  IF leaks <> '' THEN
    RAISE EXCEPTION 'I6 FAIL: fremde Daten sichtbar in: %', rtrim(leaks, ', ');
  END IF;
  RAISE NOTICE 'I6 ok: % Tabellen geprüft, ein fremder Mandant sieht in keiner davon eine Zeile', checked;
END $$;

-- ---------- I7: ohne Mandantenkontext ist alles leer ----------
DO $$
DECLARE
  names text[];
  name text;
  n bigint;
  leaks text := '';
  checked int := 0;
BEGIN
  SELECT array_agg(c.relname ORDER BY c.relname) INTO names
    FROM pg_class c
   WHERE c.relnamespace = 'app'::regnamespace
     AND c.relkind = 'r'
     AND c.relname NOT IN (SELECT g.name FROM global_tables g)
     AND c.relname NOT IN (SELECT d.name FROM no_rls_by_design d)
     AND has_table_privilege('app_user', c.oid, 'SELECT');

  PERFORM set_config('app.tenant_id', '', true);
  PERFORM set_config('app.user_id',   '', true);
  PERFORM set_config('app.role',      '', true);
  PERFORM set_config('app.store_ids', '', true);
  SET LOCAL ROLE app_user;

  FOREACH name IN ARRAY names LOOP
    EXECUTE format('SELECT count(*) FROM app.%I', name) INTO n;
    checked := checked + 1;
    IF n > 0 THEN leaks := leaks || format('%s (%s), ', name, n); END IF;
  END LOOP;

  RESET ROLE;
  IF leaks <> '' THEN
    RAISE EXCEPTION 'I7 FAIL: ohne Kontext sichtbar: %', rtrim(leaks, ', ');
  END IF;
  RAISE NOTICE 'I7 ok: % Tabellen geprüft, ohne Mandantenkontext 0 Zeilen', checked;
END $$;

-- ---------- I8: Schreiben in einen fremden Mandanten wird abgewiesen ----------
DO $$
DECLARE
  tenant_a uuid;
BEGIN
  SELECT id INTO tenant_a FROM app.tenants
   WHERE id <> '00000000-dead-beef-0000-000000000001' LIMIT 1;
  IF tenant_a IS NULL THEN
    INSERT INTO app.tenants (id, slug, name)
    VALUES ('00000000-dead-beef-0000-000000000002', 'audit-eigen', 'Eigener Mandant')
    RETURNING id INTO tenant_a;
  END IF;

  PERFORM set_config('app.tenant_id', '00000000-dead-beef-0000-000000000001', true);
  PERFORM set_config('app.user_id',   '00000000-dead-beef-0000-0000000000ff', true);
  PERFORM set_config('app.role',      'owner', true);
  SET LOCAL ROLE app_user;

  BEGIN
    EXECUTE format(
      'INSERT INTO app.products (tenant_id, sku, name) VALUES (%L, %L, %L)',
      tenant_a, 'AUDIT-HACK', '{"fr":"x"}');
    RESET ROLE;
    RAISE EXCEPTION 'I8 FAIL: Insert in fremden Mandanten möglich';
  EXCEPTION WHEN insufficient_privilege THEN
    RESET ROLE;
    RAISE NOTICE 'I8 ok: Insert mit fremder tenant_id von der Policy abgewiesen';
  END;
END $$;

ROLLBACK;
\echo 'ALLE TESTS BESTANDEN'
