-- P&O Clinical Studio — Phase 8 Row Level Security (RLS) & Private Storage Buckets
-- Enforces clinic-scoped multi-tenant RBAC server-side across all 8 roles:
--   platform_admin, clinic_admin, prosthetist, orthotist,
--   technician, student, supervisor, read_only.

-- ============================================================================
-- 1. Security Helper Functions (SECURITY DEFINER, stable, search_path locked)
-- ============================================================================

CREATE OR REPLACE FUNCTION public.current_profile_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT auth.uid();
$$;

CREATE OR REPLACE FUNCTION public.is_platform_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND p.default_role = 'platform_admin'
      AND p.is_active = TRUE
      AND p.deleted_at IS NULL
  );
$$;

CREATE OR REPLACE FUNCTION public.clinic_role(target_clinic_id UUID)
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT cm.role
  FROM public.clinic_members cm
  WHERE cm.clinic_id = target_clinic_id
    AND cm.profile_id = auth.uid()
    AND cm.is_active = TRUE
    AND cm.deleted_at IS NULL
  LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.is_clinic_member(target_clinic_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.is_platform_admin()
    OR public.clinic_role(target_clinic_id) IS NOT NULL;
$$;

CREATE OR REPLACE FUNCTION public.has_clinic_role(
  target_clinic_id UUID,
  allowed_roles TEXT[]
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.is_platform_admin()
    OR COALESCE(public.clinic_role(target_clinic_id) = ANY(allowed_roles), FALSE);
$$;

-- ============================================================================
-- 2. Enable RLS Across All 39 Normalized Tables
-- ============================================================================

DO $$
DECLARE
  tbl TEXT;
BEGIN
  FOREACH tbl IN ARRAY ARRAY[
    'profiles','clinics','clinic_members','patients','patient_consents',
    'device_categories','devices','cases','visits',
    'clinical_histories','clinical_notes','clinical_assessments',
    'measurement_templates','template_versions','template_measurements',
    'measurements','measurement_revisions','anatomical_landmarks','anatomical_annotations',
    'photographs','photo_annotations','documents','prescriptions',
    'casting_records','scan_records','design_records','fabrication_records',
    'fitting_records','delivery_records','follow_ups',
    'ai_sessions','ai_transcripts','ai_extractions','ai_wallets',
    'ai_transactions','ai_usage','audit_logs','sync_operations','sync_metadata'
  ]
  LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY;', tbl);
  END LOOP;
END $$;

-- ============================================================================
-- 3. Identity & Clinic Membership Policies
-- ============================================================================

DROP POLICY IF EXISTS profiles_select_self_or_colleague ON public.profiles;
CREATE POLICY profiles_select_self_or_colleague ON public.profiles
  FOR SELECT TO authenticated
  USING (
    id = auth.uid()
    OR public.is_platform_admin()
    OR EXISTS (
      SELECT 1
      FROM public.clinic_members mine
      JOIN public.clinic_members theirs ON theirs.clinic_id = mine.clinic_id
      WHERE mine.profile_id = auth.uid()
        AND mine.is_active = TRUE
        AND theirs.profile_id = profiles.id
    )
  );

DROP POLICY IF EXISTS profiles_update_self ON public.profiles;
CREATE POLICY profiles_update_self ON public.profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid() OR public.is_platform_admin())
  WITH CHECK (id = auth.uid() OR public.is_platform_admin());

DROP POLICY IF EXISTS clinics_select_member ON public.clinics;
CREATE POLICY clinics_select_member ON public.clinics
  FOR SELECT TO authenticated
  USING (public.is_clinic_member(id));

DROP POLICY IF EXISTS clinics_manage_admin ON public.clinics;
CREATE POLICY clinics_manage_admin ON public.clinics
  FOR ALL TO authenticated
  USING (public.has_clinic_role(id, ARRAY['clinic_admin']))
  WITH CHECK (public.has_clinic_role(id, ARRAY['clinic_admin']));

DROP POLICY IF EXISTS clinic_members_select ON public.clinic_members;
CREATE POLICY clinic_members_select ON public.clinic_members
  FOR SELECT TO authenticated
  USING (public.is_clinic_member(clinic_id));

DROP POLICY IF EXISTS clinic_members_manage_admin ON public.clinic_members;
CREATE POLICY clinic_members_manage_admin ON public.clinic_members
  FOR ALL TO authenticated
  USING (public.has_clinic_role(clinic_id, ARRAY['clinic_admin']))
  WITH CHECK (public.has_clinic_role(clinic_id, ARRAY['clinic_admin']));

-- ============================================================================
-- 4. Standard Clinic-Scoped Clinical Tables (Role-Matrix Enforced)
-- ============================================================================

-- Clinician writers (students may create/update drafts but cannot approve restricted records).
DO $$
DECLARE
  tbl TEXT;
BEGIN
  FOREACH tbl IN ARRAY ARRAY[
    'patients','patient_consents','cases','visits','clinical_notes',
    'clinical_assessments','measurements','measurement_revisions',
    'anatomical_annotations','photographs','photo_annotations',
    'documents','casting_records','scan_records','design_records',
    'delivery_records','follow_ups'
  ]
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I_select ON public.%I;', tbl, tbl);
    EXECUTE format($q$
      CREATE POLICY %I_select ON public.%I
        FOR SELECT TO authenticated
        USING (public.is_clinic_member(clinic_id));
    $q$, tbl, tbl);

    EXECUTE format('DROP POLICY IF EXISTS %I_insert ON public.%I;', tbl, tbl);
    EXECUTE format($q$
      CREATE POLICY %I_insert ON public.%I
        FOR INSERT TO authenticated
        WITH CHECK (
          public.has_clinic_role(
            clinic_id,
            ARRAY['clinic_admin','prosthetist','orthotist','supervisor','student']
          )
        );
    $q$, tbl, tbl);

    EXECUTE format('DROP POLICY IF EXISTS %I_update ON public.%I;', tbl, tbl);
    EXECUTE format($q$
      CREATE POLICY %I_update ON public.%I
        FOR UPDATE TO authenticated
        USING (
          public.has_clinic_role(
            clinic_id,
            ARRAY['clinic_admin','prosthetist','orthotist','supervisor','student']
          )
        )
        WITH CHECK (
          public.has_clinic_role(
            clinic_id,
            ARRAY['clinic_admin','prosthetist','orthotist','supervisor','student']
          )
        );
    $q$, tbl, tbl);
  END LOOP;
END $$;

-- Measurement revisions are strictly append-only (no UPDATE or DELETE).
DROP POLICY IF EXISTS measurement_revisions_update ON public.measurement_revisions;
DROP POLICY IF EXISTS measurement_revisions_delete ON public.measurement_revisions;

-- Fabrication records: technicians + clinicians + admins can write.
DROP POLICY IF EXISTS fabrication_records_select ON public.fabrication_records;
CREATE POLICY fabrication_records_select ON public.fabrication_records
  FOR SELECT TO authenticated
  USING (public.is_clinic_member(clinic_id));

DROP POLICY IF EXISTS fabrication_records_write ON public.fabrication_records;
CREATE POLICY fabrication_records_write ON public.fabrication_records
  FOR ALL TO authenticated
  USING (
    public.has_clinic_role(
      clinic_id,
      ARRAY['clinic_admin','prosthetist','orthotist','supervisor','technician']
    )
  )
  WITH CHECK (
    public.has_clinic_role(
      clinic_id,
      ARRAY['clinic_admin','prosthetist','orthotist','supervisor','technician']
    )
  );

-- Restricted approval tables: students may draft, but approved_by/signed_at require clinician/supervisor/admin.
DROP POLICY IF EXISTS clinical_histories_select ON public.clinical_histories;
CREATE POLICY clinical_histories_select ON public.clinical_histories
  FOR SELECT TO authenticated
  USING (public.is_clinic_member(clinic_id));

DROP POLICY IF EXISTS clinical_histories_insert ON public.clinical_histories;
CREATE POLICY clinical_histories_insert ON public.clinical_histories
  FOR INSERT TO authenticated
  WITH CHECK (
    public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor'])
    OR (
      public.has_clinic_role(clinic_id, ARRAY['student'])
      AND approved_by IS NULL
      AND approved_at IS NULL
    )
  );

DROP POLICY IF EXISTS clinical_histories_update ON public.clinical_histories;
CREATE POLICY clinical_histories_update ON public.clinical_histories
  FOR UPDATE TO authenticated
  USING (public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor','student']))
  WITH CHECK (
    public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor'])
    OR (
      public.has_clinic_role(clinic_id, ARRAY['student'])
      AND approved_by IS NULL
      AND approved_at IS NULL
    )
  );

DROP POLICY IF EXISTS prescriptions_select ON public.prescriptions;
CREATE POLICY prescriptions_select ON public.prescriptions
  FOR SELECT TO authenticated
  USING (public.is_clinic_member(clinic_id));

DROP POLICY IF EXISTS prescriptions_write ON public.prescriptions;
CREATE POLICY prescriptions_write ON public.prescriptions
  FOR ALL TO authenticated
  USING (public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor']))
  WITH CHECK (public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor']));

DROP POLICY IF EXISTS fitting_records_select ON public.fitting_records;
CREATE POLICY fitting_records_select ON public.fitting_records
  FOR SELECT TO authenticated
  USING (public.is_clinic_member(clinic_id));

DROP POLICY IF EXISTS fitting_records_insert ON public.fitting_records;
CREATE POLICY fitting_records_insert ON public.fitting_records
  FOR INSERT TO authenticated
  WITH CHECK (
    public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor'])
    OR (
      public.has_clinic_role(clinic_id, ARRAY['student','technician'])
      AND approved_by IS NULL
      AND approved_at IS NULL
    )
  );

DROP POLICY IF EXISTS fitting_records_update ON public.fitting_records;
CREATE POLICY fitting_records_update ON public.fitting_records
  FOR UPDATE TO authenticated
  USING (public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor','student','technician']))
  WITH CHECK (
    public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor'])
    OR (
      public.has_clinic_role(clinic_id, ARRAY['student','technician'])
      AND approved_by IS NULL
      AND approved_at IS NULL
    )
  );

-- ============================================================================
-- 5. Shared Catalog & Template Library Tables (clinic_id nullable = global)
-- ============================================================================

DO $$
DECLARE
  tbl TEXT;
BEGIN
  FOREACH tbl IN ARRAY ARRAY['device_categories','devices','measurement_templates','anatomical_landmarks']
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I_select ON public.%I;', tbl, tbl);
    EXECUTE format($q$
      CREATE POLICY %I_select ON public.%I
        FOR SELECT TO authenticated
        USING (clinic_id IS NULL OR public.is_clinic_member(clinic_id));
    $q$, tbl, tbl);

    EXECUTE format('DROP POLICY IF EXISTS %I_write ON public.%I;', tbl, tbl);
    EXECUTE format($q$
      CREATE POLICY %I_write ON public.%I
        FOR ALL TO authenticated
        USING (
          (clinic_id IS NULL AND public.is_platform_admin())
          OR (clinic_id IS NOT NULL AND public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor']))
        )
        WITH CHECK (
          (clinic_id IS NULL AND public.is_platform_admin())
          OR (clinic_id IS NOT NULL AND public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor']))
        );
    $q$, tbl, tbl);
  END LOOP;
END $$;

DROP POLICY IF EXISTS template_versions_select ON public.template_versions;
CREATE POLICY template_versions_select ON public.template_versions
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.measurement_templates mt
      WHERE mt.id = template_versions.template_id
        AND (mt.clinic_id IS NULL OR public.is_clinic_member(mt.clinic_id))
    )
  );

DROP POLICY IF EXISTS template_measurements_select ON public.template_measurements;
CREATE POLICY template_measurements_select ON public.template_measurements
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.template_versions tv
      JOIN public.measurement_templates mt ON mt.id = tv.template_id
      WHERE tv.id = template_measurements.template_version_id
        AND (mt.clinic_id IS NULL OR public.is_clinic_member(mt.clinic_id))
    )
  );

-- ============================================================================
-- 6. AI, Billing & Immutable Audit Tables
-- ============================================================================

DROP POLICY IF EXISTS ai_sessions_select ON public.ai_sessions;
CREATE POLICY ai_sessions_select ON public.ai_sessions
  FOR SELECT TO authenticated
  USING (public.is_clinic_member(clinic_id));

DROP POLICY IF EXISTS ai_sessions_write ON public.ai_sessions;
CREATE POLICY ai_sessions_write ON public.ai_sessions
  FOR INSERT TO authenticated
  WITH CHECK (public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor','student']));

DROP POLICY IF EXISTS ai_transcripts_select ON public.ai_transcripts;
CREATE POLICY ai_transcripts_select ON public.ai_transcripts
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.ai_sessions s
      WHERE s.id = ai_transcripts.ai_session_id
        AND public.is_clinic_member(s.clinic_id)
    )
  );

DROP POLICY IF EXISTS ai_extractions_select ON public.ai_extractions;
CREATE POLICY ai_extractions_select ON public.ai_extractions
  FOR SELECT TO authenticated
  USING (public.is_clinic_member(clinic_id));

DROP POLICY IF EXISTS ai_extractions_review ON public.ai_extractions;
CREATE POLICY ai_extractions_review ON public.ai_extractions
  FOR UPDATE TO authenticated
  USING (public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor']))
  WITH CHECK (public.has_clinic_role(clinic_id, ARRAY['clinic_admin','prosthetist','orthotist','supervisor']));

DROP POLICY IF EXISTS ai_wallets_select ON public.ai_wallets;
CREATE POLICY ai_wallets_select ON public.ai_wallets
  FOR SELECT TO authenticated
  USING (
    profile_id = auth.uid()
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
          w.profile_id = auth.uid()
          OR (w.clinic_id IS NOT NULL AND public.has_clinic_role(w.clinic_id, ARRAY['clinic_admin','supervisor']))
          OR public.is_platform_admin()
        )
    )
  );

DROP POLICY IF EXISTS ai_usage_select ON public.ai_usage;
CREATE POLICY ai_usage_select ON public.ai_usage
  FOR SELECT TO authenticated
  USING (public.has_clinic_role(clinic_id, ARRAY['clinic_admin','supervisor']));

-- Audit logs: strictly append-only; readable by clinic_admin, supervisor, platform_admin.
DROP POLICY IF EXISTS audit_logs_select ON public.audit_logs;
CREATE POLICY audit_logs_select ON public.audit_logs
  FOR SELECT TO authenticated
  USING (
    public.is_platform_admin()
    OR (clinic_id IS NOT NULL AND public.has_clinic_role(clinic_id, ARRAY['clinic_admin','supervisor']))
  );

DROP POLICY IF EXISTS audit_logs_insert ON public.audit_logs;
CREATE POLICY audit_logs_insert ON public.audit_logs
  FOR INSERT TO authenticated
  WITH CHECK (
    clinic_id IS NULL OR public.is_clinic_member(clinic_id)
  );

-- Local sync bookkeeping tables: accessible only to platform admin / service role on cloud.
DROP POLICY IF EXISTS sync_operations_admin ON public.sync_operations;
CREATE POLICY sync_operations_admin ON public.sync_operations
  FOR ALL TO authenticated
  USING (public.is_platform_admin())
  WITH CHECK (public.is_platform_admin());

DROP POLICY IF EXISTS sync_metadata_admin ON public.sync_metadata;
CREATE POLICY sync_metadata_admin ON public.sync_metadata
  FOR ALL TO authenticated
  USING (public.is_platform_admin())
  WITH CHECK (public.is_platform_admin());

-- ============================================================================
-- 7. Private Supabase Storage Buckets & Clinic-Scoped Object Policies
-- ============================================================================

INSERT INTO storage.buckets (id, name, public)
VALUES
  ('clinical-photos', 'clinical-photos', FALSE),
  ('scans-3d', 'scans-3d', FALSE),
  ('clinical-docs', 'clinical-docs', FALSE)
ON CONFLICT (id) DO NOTHING;

-- Object path convention: <clinic_id>/<patient_id>/<filename>
DROP POLICY IF EXISTS clinical_media_read ON storage.objects;
CREATE POLICY clinical_media_read ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id IN ('clinical-photos', 'scans-3d', 'clinical-docs')
    AND public.is_clinic_member((split_part(name, '/', 1))::uuid)
  );

DROP POLICY IF EXISTS clinical_media_upload ON storage.objects;
CREATE POLICY clinical_media_upload ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id IN ('clinical-photos', 'scans-3d', 'clinical-docs')
    AND public.has_clinic_role(
      (split_part(name, '/', 1))::uuid,
      ARRAY['clinic_admin','prosthetist','orthotist','supervisor','technician','student']
    )
  );

DROP POLICY IF EXISTS clinical_media_delete ON storage.objects;
CREATE POLICY clinical_media_delete ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id IN ('clinical-photos', 'scans-3d', 'clinical-docs')
    AND public.has_clinic_role(
      (split_part(name, '/', 1))::uuid,
      ARRAY['clinic_admin','supervisor']
    )
  );
