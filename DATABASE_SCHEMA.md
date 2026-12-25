# Database Schema Specification — P&O Clinical Studio

Both the local **Drift SQLite** database (`lib/database/`) and the cloud **Supabase PostgreSQL** schema (`backend/supabase/migrations/0001_initial_schema.sql`) implement the same **39 normalized relational tables**.

## Common Column Conventions

- **Primary keys:** `id` (`TEXT` UUIDv4 in SQLite, `UUID PRIMARY KEY` in PostgreSQL). Never auto-increment integers for synced clinical entities.
- **Clinic scoping:** Tenant-owned tables include `clinic_id` referencing `clinics(id)` for PostgreSQL Row Level Security (RLS).
- **Timestamps:** UTC ISO-8601 (`TIMESTAMPTZ` in PostgreSQL, `INTEGER` epoch ms / Drift `DateTimeColumn` in SQLite).
- **Optimistic concurrency & sync:** Mutable synced tables include `revision INTEGER NOT NULL DEFAULT 1`, `sync_state TEXT NOT NULL DEFAULT 'local_only'`, and `deleted_at` for soft deletion.
- **Structured extensibility:** Template definitions, AI extraction payloads, and vector annotation geometry use `JSONB` (PostgreSQL) / validated JSON `TEXT` (SQLite).
- **Binary files:** Photographs, 3D scans (`STL`/`OBJ`), and PDFs are stored on local filesystem / object storage and referenced by path + SHA-256 checksum — never as SQL BLOBs.

## Table Inventory (39 Tables)

### A. Core Identity, Clinic, Patient & Case Tables (9)

| Table | Purpose | Key Foreign Keys & Indexes |
| --- | --- | --- |
| `profiles` | Authenticated clinician/user profiles and default role metadata | Unique `email` |
| `clinics` | Rehabilitation centres / clinics (multi-tenant root) | Unique `code` |
| `clinic_members` | User membership and granular RBAC role per clinic | FK `clinic_id`, `profile_id`; unique `(clinic_id, profile_id)` |
| `patients` | Patient master identity (`patient_number` `PO-YYYY-NNNNNN`), contact, medical baseline | FK `clinic_id`, `assigned_clinician_id`; unique `(clinic_id, patient_number)`, index `full_name`, `mobile_number` |
| `patient_consents` | Separate consent records (`data_processing`, `photography`, `ai_processing`) | FK `clinic_id`, `patient_id` |
| `device_categories` | Configurable hierarchical P&O category tree (`prosthetics` / `orthotics`) | Self-FK `parent_id`, FK `clinic_id` (nullable for global defaults) |
| `devices` | Configurable device definitions & design attribute schemas | FK `category_id`, `clinic_id` |
| `cases` | Clinical jobs (`job_number` `PO-YYYY-NNNNNN-NN`), status, laterality, diagnosis | FK `clinic_id`, `patient_id`, `device_id`, `clinician_id`, `technician_id`; unique `(clinic_id, job_number)`, index `status` |
| `visits` | Individual clinical encounters linked to a case | FK `clinic_id`, `case_id`, `patient_id`, `clinician_id` |

### B. Clinical Documentation, Measurements, Anatomy & Media Tables (14)

| Table | Purpose | Key Foreign Keys & Indexes |
| --- | --- | --- |
| `clinical_histories` | Structured clinical history entries (manual or clinician-approved AI draft) | FK `clinic_id`, `patient_id`, `case_id`, `visit_id` |
| `clinical_notes` | Free-text, structured, measurement-linked, or photo-linked notes | FK `clinic_id`, `case_id`, `visit_id`, `author_id` |
| `clinical_assessments` | General, orthotic, and prosthetic examination observations (JSONB payloads) | FK `clinic_id`, `case_id`, `visit_id`, `clinician_id` |
| `measurement_templates` | Template identity, device mapping, review status (`draft`/`clinically_reviewed`/`archived`) | FK `clinic_id`, `device_id`, `category_id` |
| `template_versions` | Immutable versioned snapshots of templates with license & reviewer metadata | FK `template_id`; unique `(template_id, version_number)` |
| `template_measurements` | Ordered field definitions within a template version (method, canonical unit, constraints) | FK `template_version_id`; index `sort_order` |
| `measurements` | Recorded measurements in canonical numeric value + display unit + laterality | FK `clinic_id`, `patient_id`, `case_id`, `visit_id`, `template_version_id` |
| `measurement_revisions` | Append-only history preserving old/new values, author, reason | FK `measurement_id`, `changed_by` |
| `anatomical_landmarks` | Standard and custom 3D model-local coordinates `(x, y, z)` | FK `clinic_id`, `patient_id` (nullable for standard library) |
| `anatomical_annotations` | Case-linked lines, paths, notes, circumferential planes in 3D space | FK `clinic_id`, `case_id`, `landmark_id` |
| `photographs` | Photo metadata, category, consent reference, local path, remote key, SHA-256 checksum | FK `clinic_id`, `patient_id`, `case_id`, `visit_id` |
| `photo_annotations` | Separate editable vector annotation layers (never alters original image) | FK `clinic_id`, `photograph_id`, `author_id` |
| `documents` | Generated PDFs and attached external clinical documents | FK `clinic_id`, `patient_id`, `case_id` |
| `prescriptions` | Clinical prescriptions & device specifications | FK `clinic_id`, `case_id`, `prescriber_id` |

### C. Fabrication & Lifecycle Workflow Tables (7)

| Table | Purpose | Key Foreign Keys & Indexes |
| --- | --- | --- |
| `casting_records` | Casting date, method, materials, patient position, notes | FK `clinic_id`, `case_id`, `visit_id` |
| `scan_records` | 3D scan metadata (`STL`/`OBJ`), scanner info, file path/checksum | FK `clinic_id`, `case_id`, `visit_id` |
| `design_records` | Socket/orthosis design, rectification, components, alignment, revision | FK `clinic_id`, `case_id` |
| `fabrication_records` | Assigned technician, start/end dates, materials, QC checks | FK `clinic_id`, `case_id`, `technician_id` |
| `fitting_records` | Trial fitting observations, pressure areas, comfort, gait, modifications | FK `clinic_id`, `case_id`, `visit_id` |
| `delivery_records` | Delivery confirmation, patient education, wearing/maintenance guide | FK `clinic_id`, `case_id` |
| `follow_ups` | Scheduled and completed follow-up reviews & outcomes | FK `clinic_id`, `case_id`, `patient_id` |

### D. AI, Governance, Audit & Synchronization Tables (9)

| Table | Purpose | Key Foreign Keys & Indexes |
| --- | --- | --- |
| `ai_sessions` | Voice/text clinical interview sessions, mode, language, status | FK `clinic_id`, `patient_id`, `case_id`, `clinician_id` |
| `ai_transcripts` | Ordered transcript utterances (`patient`/`caregiver`/`clinician`/`ai`) | FK `ai_session_id`; index `sequence_no` |
| `ai_extractions` | Structured AI drafts flagged `ai_generated` until clinician review/approval | FK `ai_session_id`, `reviewed_by` |
| `ai_wallets` | Credit wallet per clinic or user (Shared Pool vs BYOK mode) | FK `clinic_id`, `profile_id` |
| `ai_transactions` | Immutable credit ledger (allocations, deductions, adjustments) | FK `wallet_id`, `session_id` |
| `ai_usage` | Provider modality cost accounting (input/output tokens, audio, realtime, transcription) | FK `clinic_id`, `ai_session_id` |
| `audit_logs` | Immutable event trail for clinical creates, edits, status transitions, approvals | FK `clinic_id`, `actor_id`; index `(entity_type, entity_id)`, `created_at` |
| `sync_operations` | Local outbox queue of pending/failed mutations with idempotency keys | Index `sync_state`, `created_at`; unique `idempotency_key` |
| `sync_metadata` | Per-entity cursor checkpoints, last sync timestamps, device sync state | PK `key` |

## Foreign Key Enforcement

- **SQLite:** `PRAGMA foreign_keys = ON;` executed in `AppDatabase.beforeOpen`.
- **PostgreSQL:** Strict foreign key constraints with `ON DELETE RESTRICT` on patient/case clinical records to prevent accidental data loss.
