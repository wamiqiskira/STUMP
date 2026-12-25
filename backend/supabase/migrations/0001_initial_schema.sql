-- P&O Clinical Studio — Initial Normalized PostgreSQL Schema (39 tables)
-- Mirrors Drift SQLite schema in lib/database/tables/
-- Phase 0 skeleton: RLS is enabled on tenant tables; granular policies apply in Phase 8.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ============================================================================
-- A. Core Identity, Clinic, Patient & Case Tables (9)
-- ============================================================================

CREATE TABLE IF NOT EXISTS profiles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email TEXT UNIQUE NOT NULL,
  full_name TEXT NOT NULL,
  default_role TEXT NOT NULL DEFAULT 'clinician',
  registration_code TEXT,
  preferred_language TEXT NOT NULL DEFAULT 'en',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS clinics (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  address TEXT,
  phone TEXT,
  email TEXT,
  branding_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  settings_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS clinic_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  profile_id UUID NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
  role TEXT NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ,
  UNIQUE (clinic_id, profile_id)
);

CREATE TABLE IF NOT EXISTS patients (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  patient_number TEXT NOT NULL,
  full_name TEXT NOT NULL,
  date_of_birth DATE,
  sex TEXT,
  mobile_number TEXT,
  alt_phone TEXT,
  email TEXT,
  address TEXT,
  emergency_contact TEXT,
  height_cm DOUBLE PRECISION,
  weight_kg DOUBLE PRECISION,
  dominant_hand TEXT,
  occupation TEXT,
  medical_history TEXT,
  surgical_history TEXT,
  existing_devices TEXT,
  allergies TEXT,
  registration_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  referring_clinician TEXT,
  referral_hospital TEXT,
  assigned_clinician_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  last_accessed_at TIMESTAMPTZ,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ,
  UNIQUE (clinic_id, patient_number)
);
CREATE INDEX IF NOT EXISTS idx_patients_clinic_name ON patients (clinic_id, full_name);
CREATE INDEX IF NOT EXISTS idx_patients_clinic_mobile ON patients (clinic_id, mobile_number);

CREATE TABLE IF NOT EXISTS patient_consents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
  consent_type TEXT NOT NULL, -- data_processing | photography | ai_processing
  granted BOOLEAN NOT NULL,
  granted_at TIMESTAMPTZ,
  revoked_at TIMESTAMPTZ,
  recorded_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  notes TEXT,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS device_categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID REFERENCES clinics(id) ON DELETE RESTRICT,
  parent_id UUID REFERENCES device_categories(id) ON DELETE RESTRICT,
  domain TEXT NOT NULL, -- prosthetics | orthotics
  anatomical_region TEXT NOT NULL,
  name TEXT NOT NULL,
  code TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS devices (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID REFERENCES clinics(id) ON DELETE RESTRICT,
  category_id UUID NOT NULL REFERENCES device_categories(id) ON DELETE RESTRICT,
  name TEXT NOT NULL,
  code TEXT NOT NULL,
  description TEXT,
  design_attributes_schema_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS cases (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
  job_number TEXT NOT NULL,
  registration_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  domain TEXT NOT NULL, -- prosthetics | orthotics
  anatomical_region TEXT NOT NULL,
  device_id UUID REFERENCES devices(id) ON DELETE RESTRICT,
  device_name_snapshot TEXT,
  design_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  laterality TEXT NOT NULL, -- right | left | bilateral | midline | not_applicable
  diagnosis TEXT,
  referral_info TEXT,
  clinician_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  technician_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  priority TEXT NOT NULL DEFAULT 'routine',
  status TEXT NOT NULL DEFAULT 'registered',
  notes TEXT,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ,
  UNIQUE (clinic_id, job_number)
);
CREATE INDEX IF NOT EXISTS idx_cases_clinic_status ON cases (clinic_id, status);
CREATE INDEX IF NOT EXISTS idx_cases_patient ON cases (patient_id);

CREATE TABLE IF NOT EXISTS visits (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
  clinician_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  visit_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  visit_type TEXT NOT NULL,
  summary TEXT,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

-- ============================================================================
-- B. Clinical Documentation, Measurements, Anatomy & Media Tables (14)
-- ============================================================================

CREATE TABLE IF NOT EXISTS clinical_histories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
  case_id UUID REFERENCES cases(id) ON DELETE RESTRICT,
  visit_id UUID REFERENCES visits(id) ON DELETE SET NULL,
  source TEXT NOT NULL DEFAULT 'manual', -- manual | ai_approved
  structured_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  recorded_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  approved_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  approved_at TIMESTAMPTZ,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS clinical_notes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  visit_id UUID REFERENCES visits(id) ON DELETE SET NULL,
  author_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  note_type TEXT NOT NULL DEFAULT 'general',
  body TEXT NOT NULL,
  linked_entity_type TEXT,
  linked_entity_id UUID,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS clinical_assessments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  visit_id UUID REFERENCES visits(id) ON DELETE SET NULL,
  clinician_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  assessment_type TEXT NOT NULL, -- general | orthotic | prosthetic
  findings_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  status TEXT NOT NULL DEFAULT 'draft',
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS measurement_templates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID REFERENCES clinics(id) ON DELETE RESTRICT,
  category_id UUID REFERENCES device_categories(id) ON DELETE SET NULL,
  device_id UUID REFERENCES devices(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  domain TEXT NOT NULL,
  anatomical_region TEXT NOT NULL,
  applicable_laterality TEXT NOT NULL DEFAULT 'bilateral',
  review_status TEXT NOT NULL DEFAULT 'draft', -- draft | in_review | clinically_reviewed | archived
  author_name TEXT,
  source_ref TEXT,
  license TEXT NOT NULL DEFAULT 'CC-BY-4.0',
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS template_versions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  template_id UUID NOT NULL REFERENCES measurement_templates(id) ON DELETE RESTRICT,
  version_number INTEGER NOT NULL,
  version_label TEXT NOT NULL,
  changelog TEXT,
  reviewed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  is_published BOOLEAN NOT NULL DEFAULT FALSE,
  metadata_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (template_id, version_number)
);

CREATE TABLE IF NOT EXISTS template_measurements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  template_version_id UUID NOT NULL REFERENCES template_versions(id) ON DELETE RESTRICT,
  sort_order INTEGER NOT NULL,
  code TEXT NOT NULL,
  label TEXT NOT NULL,
  measurement_type TEXT NOT NULL,
  measurement_method TEXT NOT NULL,
  canonical_unit TEXT NOT NULL,
  allowed_units_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  is_required BOOLEAN NOT NULL DEFAULT FALSE,
  patient_position TEXT,
  landmark_code TEXT,
  instructions TEXT,
  illustration_asset TEXT,
  validation_rules_json JSONB NOT NULL DEFAULT '{}'::jsonb
);
CREATE INDEX IF NOT EXISTS idx_template_measurements_version ON template_measurements (template_version_id, sort_order);

CREATE TABLE IF NOT EXISTS measurements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  visit_id UUID REFERENCES visits(id) ON DELETE SET NULL,
  template_id UUID REFERENCES measurement_templates(id) ON DELETE SET NULL,
  template_version_id UUID REFERENCES template_versions(id) ON DELETE SET NULL,
  measurement_name TEXT NOT NULL,
  measurement_type TEXT NOT NULL,
  numeric_value DOUBLE PRECISION,
  text_value TEXT,
  canonical_unit TEXT NOT NULL,
  display_unit TEXT NOT NULL,
  laterality TEXT NOT NULL,
  anatomical_region TEXT,
  anatomical_landmark TEXT,
  patient_position TEXT,
  measurement_technique TEXT,
  clinician_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  measured_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  notes TEXT,
  photograph_id UUID,
  annotation_3d_id UUID,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_measurements_case ON measurements (case_id, laterality);

CREATE TABLE IF NOT EXISTS measurement_revisions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  measurement_id UUID NOT NULL REFERENCES measurements(id) ON DELETE RESTRICT,
  previous_numeric_value DOUBLE PRECISION,
  new_numeric_value DOUBLE PRECISION,
  previous_text_value TEXT,
  new_text_value TEXT,
  unit TEXT NOT NULL,
  reason TEXT,
  changed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS anatomical_landmarks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID REFERENCES clinics(id) ON DELETE RESTRICT,
  patient_id UUID REFERENCES patients(id) ON DELETE RESTRICT,
  model_id TEXT NOT NULL,
  code TEXT NOT NULL,
  label TEXT NOT NULL,
  anatomical_region TEXT NOT NULL,
  laterality TEXT NOT NULL DEFAULT 'midline',
  pos_x DOUBLE PRECISION NOT NULL,
  pos_y DOUBLE PRECISION NOT NULL,
  pos_z DOUBLE PRECISION NOT NULL,
  is_custom BOOLEAN NOT NULL DEFAULT FALSE,
  notes TEXT,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS anatomical_annotations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  landmark_id UUID REFERENCES anatomical_landmarks(id) ON DELETE SET NULL,
  model_id TEXT NOT NULL,
  annotation_type TEXT NOT NULL, -- point | line | path | plane | note
  geometry_json JSONB NOT NULL,
  notes TEXT,
  author_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS photographs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  visit_id UUID REFERENCES visits(id) ON DELETE SET NULL,
  category TEXT NOT NULL,
  anatomical_region TEXT,
  laterality TEXT,
  local_path TEXT,
  thumbnail_path TEXT,
  storage_key TEXT,
  sha256_checksum TEXT,
  mime_type TEXT NOT NULL DEFAULT 'image/jpeg',
  width_px INTEGER,
  height_px INTEGER,
  photographer_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  consent_id UUID REFERENCES patient_consents(id) ON DELETE SET NULL,
  captured_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  upload_state TEXT NOT NULL DEFAULT 'local_only',
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS photo_annotations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  photograph_id UUID NOT NULL REFERENCES photographs(id) ON DELETE RESTRICT,
  author_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  layers_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS documents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
  case_id UUID REFERENCES cases(id) ON DELETE RESTRICT,
  document_type TEXT NOT NULL,
  title TEXT NOT NULL,
  local_path TEXT,
  storage_key TEXT,
  sha256_checksum TEXT,
  mime_type TEXT NOT NULL DEFAULT 'application/pdf',
  generated_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS prescriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  prescriber_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  prescription_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  status TEXT NOT NULL DEFAULT 'draft',
  signed_at TIMESTAMPTZ,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

-- ============================================================================
-- C. Fabrication & Lifecycle Workflow Tables (7)
-- ============================================================================

CREATE TABLE IF NOT EXISTS casting_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  visit_id UUID REFERENCES visits(id) ON DELETE SET NULL,
  casting_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  method TEXT,
  patient_position TEXT,
  materials TEXT,
  notes TEXT,
  clinician_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS scan_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  visit_id UUID REFERENCES visits(id) ON DELETE SET NULL,
  scan_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  scanner_info TEXT,
  anatomical_region TEXT,
  file_format TEXT NOT NULL, -- stl | obj
  local_path TEXT,
  storage_key TEXT,
  file_size_bytes BIGINT,
  sha256_checksum TEXT,
  notes TEXT,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS design_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  design_version INTEGER NOT NULL DEFAULT 1,
  device_design TEXT,
  material TEXT,
  components_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  suspension TEXT,
  alignment_notes TEXT,
  rectification_notes TEXT,
  author_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS fabrication_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  technician_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  started_at TIMESTAMPTZ,
  completed_at TIMESTAMPTZ,
  materials_used TEXT,
  components_used_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  instructions TEXT,
  quality_checks_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  remarks TEXT,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS fitting_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  visit_id UUID REFERENCES visits(id) ON DELETE SET NULL,
  trial_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  alignment_notes TEXT,
  pressure_areas TEXT,
  comfort_score INTEGER,
  gait_observations TEXT,
  rom_notes TEXT,
  patient_feedback TEXT,
  modifications TEXT,
  approved_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  approved_at TIMESTAMPTZ,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS delivery_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  delivery_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  device_summary TEXT,
  patient_education TEXT,
  wearing_instructions TEXT,
  maintenance_instructions TEXT,
  delivered_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS follow_ups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
  scheduled_date TIMESTAMPTZ NOT NULL,
  completed_date TIMESTAMPTZ,
  observations TEXT,
  status TEXT NOT NULL DEFAULT 'scheduled',
  clinician_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  deleted_at TIMESTAMPTZ
);

-- ============================================================================
-- D. AI, Governance, Audit & Synchronization Tables (9)
-- ============================================================================

CREATE TABLE IF NOT EXISTS ai_sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
  case_id UUID NOT NULL REFERENCES cases(id) ON DELETE RESTRICT,
  clinician_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  mode TEXT NOT NULL, -- patient | caregiver | clinician_dictation | combined
  language TEXT NOT NULL DEFAULT 'en',
  provider_mode TEXT NOT NULL DEFAULT 'shared_pool', -- shared_pool | byok
  status TEXT NOT NULL DEFAULT 'pending',
  started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  ended_at TIMESTAMPTZ,
  revision INTEGER NOT NULL DEFAULT 1,
  sync_state TEXT NOT NULL DEFAULT 'synced',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS ai_transcripts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ai_session_id UUID NOT NULL REFERENCES ai_sessions(id) ON DELETE RESTRICT,
  sequence_no INTEGER NOT NULL,
  speaker TEXT NOT NULL, -- patient | caregiver | clinician | ai
  text_content TEXT NOT NULL,
  audio_ref TEXT,
  is_pending_upload BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ai_transcripts_session ON ai_transcripts (ai_session_id, sequence_no);

CREATE TABLE IF NOT EXISTS ai_extractions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  ai_session_id UUID NOT NULL REFERENCES ai_sessions(id) ON DELETE RESTRICT,
  payload_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  unanswered_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  contradictions_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  label TEXT NOT NULL DEFAULT 'ai_generated',
  review_status TEXT NOT NULL DEFAULT 'pending_review',
  reviewed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS ai_wallets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID REFERENCES clinics(id) ON DELETE RESTRICT,
  profile_id UUID REFERENCES profiles(id) ON DELETE RESTRICT,
  plan_tier TEXT NOT NULL DEFAULT 'student',
  balance_credits NUMERIC(12, 2) NOT NULL DEFAULT 0,
  monthly_quota NUMERIC(12, 2) NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS ai_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  wallet_id UUID NOT NULL REFERENCES ai_wallets(id) ON DELETE RESTRICT,
  ai_session_id UUID REFERENCES ai_sessions(id) ON DELETE SET NULL,
  amount_credits NUMERIC(12, 2) NOT NULL,
  transaction_type TEXT NOT NULL, -- allocation | deduction | adjustment
  description TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS ai_usage (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID NOT NULL REFERENCES clinics(id) ON DELETE RESTRICT,
  ai_session_id UUID REFERENCES ai_sessions(id) ON DELETE SET NULL,
  model_name TEXT NOT NULL,
  input_tokens INTEGER NOT NULL DEFAULT 0,
  output_tokens INTEGER NOT NULL DEFAULT 0,
  audio_seconds DOUBLE PRECISION NOT NULL DEFAULT 0,
  realtime_seconds DOUBLE PRECISION NOT NULL DEFAULT 0,
  transcription_seconds DOUBLE PRECISION NOT NULL DEFAULT 0,
  estimated_cost_usd NUMERIC(12, 6) NOT NULL DEFAULT 0,
  credits_charged NUMERIC(12, 2) NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clinic_id UUID REFERENCES clinics(id) ON DELETE RESTRICT,
  actor_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  entity_type TEXT NOT NULL,
  entity_id UUID NOT NULL,
  action TEXT NOT NULL,
  summary TEXT NOT NULL,
  diff_json JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_audit_logs_entity ON audit_logs (entity_type, entity_id);
CREATE INDEX IF NOT EXISTS idx_audit_logs_created ON audit_logs (created_at DESC);

CREATE TABLE IF NOT EXISTS sync_operations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  idempotency_key TEXT UNIQUE NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id UUID NOT NULL,
  operation_type TEXT NOT NULL, -- insert | update | soft_delete
  base_revision INTEGER NOT NULL DEFAULT 0,
  payload_json JSONB NOT NULL DEFAULT '{}'::jsonb,
  sync_state TEXT NOT NULL DEFAULT 'pending', -- pending | in_progress | synced | failed | conflict
  retry_count INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_sync_operations_state ON sync_operations (sync_state, created_at);

CREATE TABLE IF NOT EXISTS sync_metadata (
  key TEXT PRIMARY KEY,
  value_text TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
