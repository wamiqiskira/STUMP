-- P&O Clinical Studio — Security Hardening, RLS Performance & Auth Bootstrap
-- Applies Supabase Postgres best practices on top of migrations 0001-0003:
--   1. Storage UPDATE policy so authenticated file upserts succeed.
--   2. Explicit REVOKE/GRANT on SECURITY DEFINER helper & RPC functions.
--   3. (SELECT auth.uid()) initplan optimization on RLS policies + auth check in RPC.
--   4. Idempotent auth.users -> profiles + default clinic + clinic_members bootstrap trigger.
--   5. Foreign-key and RLS lookup indexes for multi-tenant query speed.

-- ============================================================================
-- 1. Storage Upsert Support (INSERT + SELECT + UPDATE)
-- ============================================================================

DROP POLICY IF EXISTS clinical_media_update ON storage.objects;
CREATE POLICY clinical_media_update ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id IN ('clinical-photos', 'scans-3d', 'clinical-docs')
    AND public.has_clinic_role(
      (split_part(name, '/', 1))::uuid,
      ARRAY['clinic_admin','prosthetist','orthotist','supervisor','technician','student']
    )
  )
  WITH CHECK (
    bucket_id IN ('clinical-photos', 'scans-3d', 'clinical-docs')
    AND public.has_clinic_role(
      (split_part(name, '/', 1))::uuid,
      ARRAY['clinic_admin','prosthetist','orthotist','supervisor','technician','student']
    )
  );

-- ============================================================================
-- 2. Lock Down SECURITY DEFINER Function Execution Grants
-- ============================================================================

REVOKE ALL ON FUNCTION public.current_profile_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.current_profile_id() TO authenticated;

REVOKE ALL ON FUNCTION public.is_platform_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_platform_admin() TO authenticated;

REVOKE ALL ON FUNCTION public.clinic_role(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.clinic_role(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.is_clinic_member(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_clinic_member(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.has_clinic_role(UUID, TEXT[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.has_clinic_role(UUID, TEXT[]) TO authenticated;

REVOKE ALL ON FUNCTION public.sync_apply_operation(TEXT, UUID, TEXT, UUID, TEXT, INTEGER, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_apply_operation(TEXT, UUID, TEXT, UUID, TEXT, INTEGER, JSONB) TO authenticated;

-- ============================================================================
-- 3. Initplan Optimization ((SELECT auth.uid())) on Hot RLS Policies
-- ============================================================================

DROP POLICY IF EXISTS profiles_select_self_or_colleague ON public.profiles;
CREATE POLICY profiles_select_self_or_colleague ON public.profiles
  FOR SELECT TO authenticated
  USING (
    id = (SELECT auth.uid())
    OR public.is_platform_admin()
    OR EXISTS (
      SELECT 1
      FROM public.clinic_members mine
      JOIN public.clinic_members theirs ON theirs.clinic_id = mine.clinic_id
      WHERE mine.profile_id = (SELECT auth.uid())
        AND mine.is_active = TRUE
        AND theirs.profile_id = profiles.id
    )
  );

DROP POLICY IF EXISTS profiles_update_self ON public.profiles;
CREATE POLICY profiles_update_self ON public.profiles
  FOR UPDATE TO authenticated
  USING (id = (SELECT auth.uid()) OR public.is_platform_admin())
  WITH CHECK (id = (SELECT auth.uid()) OR public.is_platform_admin());

DROP POLICY IF EXISTS ai_wallets_select ON public.ai_wallets;
CREATE POLICY ai_wallets_select ON public.ai_wallets
  FOR SELECT TO authenticated
  USING (
    profile_id = (SELECT auth.uid())
    OR (clinic_id IS NOT NULL AND public.is_clinic_member(clinic_id))
    OR public.is_platform_admin()
  );

DROP POLICY IF EXISTS ai_transactions_select ON public.ai_transactions;
CREATE POLICY ai_transactions_select ON public.ai_transactions
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.ai_wallets w
      WHERE w.id = ai_transactions.wallet_id
        AND (
          w.profile_id = (SELECT auth.uid())
          OR (w.clinic_id IS NOT NULL AND public.has_clinic_role(w.clinic_id, ARRAY['clinic_admin','supervisor']))
          OR public.is_platform_admin()
        )
    )
  );

-- Explicit auth.uid() guard inside sync_apply_operation RPC
CREATE OR REPLACE FUNCTION public.sync_apply_operation(
  p_idempotency_key TEXT,
  p_clinic_id UUID,
  p_entity_type TEXT,
  p_entity_id UUID,
  p_operation_type TEXT,
  p_base_revision INTEGER,
  p_payload JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_existing RECORD;
  v_allowed TEXT[] := ARRAY[
    'patients','patient_consents','cases','visits',
    'clinical_histories','clinical_notes','clinical_assessments',
    'measurements','measurement_revisions','measurement_templates',
    'anatomical_landmarks','anatomical_annotations',
    'photographs','photo_annotations','documents','prescriptions',
    'casting_records','scan_records','design_records',
    'fabrication_records','fitting_records','delivery_records','follow_ups'
  ];
  v_current_rev INTEGER;
  v_remote_row JSONB;
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT public.has_clinic_role(
    p_clinic_id,
    ARRAY['clinic_admin','prosthetist','orthotist','supervisor','technician','student']
  ) THEN
    RAISE EXCEPTION 'Unauthorized clinic sync write';
  END IF;

  IF NOT (p_entity_type = ANY(v_allowed)) THEN
    RAISE EXCEPTION 'Entity type % is not syncable', p_entity_type;
  END IF;

  SELECT * INTO v_existing
  FROM public.sync_applied_keys
  WHERE idempotency_key = p_idempotency_key;

  IF FOUND THEN
    RETURN jsonb_build_object(
      'status', 'duplicate',
      'remote_revision', v_existing.applied_revision
    );
  END IF;

  EXECUTE format(
    'SELECT revision, to_jsonb(t) FROM public.%I t WHERE id = $1 AND clinic_id = $2',
    p_entity_type
  )
  INTO v_current_rev, v_remote_row
  USING p_entity_id, p_clinic_id;

  IF v_current_rev IS NOT NULL AND v_current_rev > p_base_revision THEN
    RETURN jsonb_build_object(
      'status', 'conflict',
      'remote_revision', v_current_rev,
      'remote_payload', v_remote_row
    );
  END IF;

  INSERT INTO public.sync_applied_keys (
    idempotency_key, clinic_id, entity_type, entity_id, applied_revision
  )
  VALUES (
    p_idempotency_key, p_clinic_id, p_entity_type, p_entity_id,
    COALESCE(v_current_rev, p_base_revision) + 1
  );

  INSERT INTO public.audit_logs (
    clinic_id, actor_id, entity_type, entity_id, action, summary, diff_json
  )
  VALUES (
    p_clinic_id,
    (SELECT auth.uid()),
    p_entity_type,
    p_entity_id,
    'sync_' || p_operation_type,
    'Applied idempotent sync op ' || p_idempotency_key,
    p_payload
  );

  RETURN jsonb_build_object(
    'status', 'applied',
    'remote_revision', COALESCE(v_current_rev, p_base_revision) + 1
  );
END;
$$;

REVOKE ALL ON FUNCTION public.sync_apply_operation(TEXT, UUID, TEXT, UUID, TEXT, INTEGER, JSONB) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.sync_apply_operation(TEXT, UUID, TEXT, UUID, TEXT, INTEGER, JSONB) TO authenticated;

-- ============================================================================
-- 4. Auth User Bootstrap Trigger (profiles + personal clinic + clinic_members)
-- ============================================================================

CREATE OR REPLACE FUNCTION public.handle_new_auth_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_full_name TEXT;
  v_clinic_id UUID;
  v_clinic_code TEXT;
BEGIN
  v_full_name := COALESCE(
    NULLIF(TRIM(NEW.raw_user_meta_data ->> 'full_name'), ''),
    split_part(COALESCE(NEW.email, 'clinician'), '@', 1)
  );

  INSERT INTO public.profiles (id, email, full_name, default_role)
  VALUES (NEW.id, NEW.email, v_full_name, 'prosthetist')
  ON CONFLICT (id) DO NOTHING;

  -- Create a personal clinic workspace for immediate offline-to-cloud sync.
  v_clinic_code := 'CLINIC-' || UPPER(SUBSTRING(REPLACE(NEW.id::text, '-', '') FROM 1 FOR 8));

  INSERT INTO public.clinics (code, name)
  VALUES (v_clinic_code, v_full_name || '''s Clinic')
  ON CONFLICT (code) DO UPDATE SET code = EXCLUDED.code
  RETURNING id INTO v_clinic_id;

  INSERT INTO public.clinic_members (clinic_id, profile_id, role, is_active)
  VALUES (v_clinic_id, NEW.id, 'clinic_admin', TRUE)
  ON CONFLICT (clinic_id, profile_id) DO NOTHING;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.handle_new_auth_user() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_auth_user();

-- ============================================================================
-- 5. Multi-Tenant Foreign-Key & RLS Lookup Indexes
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_clinic_members_profile_clinic
  ON public.clinic_members (profile_id, clinic_id)
  WHERE is_active = TRUE AND deleted_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_sync_applied_keys_clinic
  ON public.sync_applied_keys (clinic_id);

CREATE INDEX IF NOT EXISTS idx_patient_consents_patient
  ON public.patient_consents (patient_id);

CREATE INDEX IF NOT EXISTS idx_clinical_notes_case
  ON public.clinical_notes (case_id);

CREATE INDEX IF NOT EXISTS idx_clinical_histories_case
  ON public.clinical_histories (case_id);

CREATE INDEX IF NOT EXISTS idx_clinical_assessments_case
  ON public.clinical_assessments (case_id);

CREATE INDEX IF NOT EXISTS idx_photographs_case
  ON public.photographs (case_id);

CREATE INDEX IF NOT EXISTS idx_documents_case
  ON public.documents (case_id);
