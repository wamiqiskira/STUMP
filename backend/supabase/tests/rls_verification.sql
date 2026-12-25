-- P&O Clinical Studio — RLS & Security Policy Verification Script
-- Run against a disposable local/staging Supabase database:
--   psql "$DATABASE_URL" -f backend/supabase/tests/rls_verification.sql

BEGIN;

-- 1. Confirm RLS is enabled on all 39 core tables + clinic_ai_credentials.
DO $$
DECLARE
  v_missing INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_missing
  FROM pg_tables t
  WHERE t.schemaname = 'public'
    AND t.tablename IN (
      'profiles','clinics','clinic_members','patients','patient_consents',
      'device_categories','devices','cases','visits',
      'clinical_histories','clinical_notes','clinical_assessments',
      'measurement_templates','template_versions','template_measurements',
      'measurements','measurement_revisions','anatomical_landmarks','anatomical_annotations',
      'photographs','photo_annotations','documents','prescriptions',
      'casting_records','scan_records','design_records','fabrication_records',
      'fitting_records','delivery_records','follow_ups',
      'ai_sessions','ai_transcripts','ai_extractions','ai_wallets',
      'ai_transactions','ai_usage','audit_logs','sync_operations','sync_metadata',
      'clinic_ai_credentials','sync_applied_keys'
    )
    AND t.rowsecurity = FALSE;

  IF v_missing > 0 THEN
    RAISE EXCEPTION 'FAIL: % table(s) do not have RLS enabled', v_missing;
  END IF;
  RAISE NOTICE 'PASS: All clinical and platform tables have RLS enabled.';
END $$;

-- 2. Confirm clinic_ai_credentials exposes zero policies to client roles.
DO $$
DECLARE
  v_policies INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_policies
  FROM pg_policies
  WHERE schemaname = 'public'
    AND tablename = 'clinic_ai_credentials';

  IF v_policies > 0 THEN
    RAISE EXCEPTION 'FAIL: clinic_ai_credentials must have 0 client RLS policies, found %', v_policies;
  END IF;
  RAISE NOTICE 'PASS: clinic_ai_credentials is server-only (0 client policies).';
END $$;

-- 3. Confirm all 3 private storage buckets exist and are NOT public.
DO $$
DECLARE
  v_public INTEGER;
  v_count INTEGER;
BEGIN
  SELECT COUNT(*), COUNT(*) FILTER (WHERE public = TRUE)
  INTO v_count, v_public
  FROM storage.buckets
  WHERE id IN ('clinical-photos', 'scans-3d', 'clinical-docs');

  IF v_count <> 3 OR v_public > 0 THEN
    RAISE EXCEPTION 'FAIL: Expected 3 private buckets, got count=% public=%', v_count, v_public;
  END IF;
  RAISE NOTICE 'PASS: clinical-photos, scans-3d, and clinical-docs are private.';
END $$;

-- 4. Confirm audit_logs has no UPDATE or DELETE policy.
DO $$
DECLARE
  v_mutating INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_mutating
  FROM pg_policies
  WHERE schemaname = 'public'
    AND tablename = 'audit_logs'
    AND cmd IN ('UPDATE', 'DELETE');

  IF v_mutating > 0 THEN
    RAISE EXCEPTION 'FAIL: audit_logs must be append-only (no UPDATE/DELETE policies).';
  END IF;
  RAISE NOTICE 'PASS: audit_logs is strictly append-only.';
END $$;

ROLLBACK;
