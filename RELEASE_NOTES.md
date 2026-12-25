# P&O Clinical Studio — `v1.0.0-rc.1` Release Notes

**Open-source (GNU AGPL-3.0), offline-first Prosthetics & Orthotics clinical workstation.**
All **14 phases (Phases 0–13)** from the master build specification are implemented, verified, and packaged in this Android release candidate.

## Download & Integrity
- **APK:** `po-clinical-studio-v1.0.0-rc.1-release.apk`
- **Size:** `70.22 MB` (`73,628,129` bytes)
- **SHA-256:** `b927a7301b94ca5fdb0749ec29ccce1441c44a675df700ce15de13f2f14fc001`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Build Mode:** Default offline local-only build (zero embedded API keys or secrets; install and use every offline clinical module immediately without internet).

## Completed Modules (Phases 0–13)
1. **Core Foundation & Database:** 39 normalized Drift SQLite tables (`111` enforced SQL `REFERENCES` foreign keys) mirrored by PostgreSQL migrations (`backend/supabase/migrations/`), Material 3 light/dark clinical theme, responsive phone/tablet shell, live offline Dashboard, and Settings diagnostics.
2. **Patient Management (`PO-YYYY-NNNNNN`):** Registration (supports incomplete entry), age/BMI calculator, 3 separate granular consents (`data_processing`, `photography`, `ai_processing`), search/filter/sort, 9-tab profile, soft-delete archiving, and audit diffs.
3. **Cases & Device Library (`PO-YYYY-NNNNNN-NN`):** 11 categories and 91 configurable Prosthetics & Orthotics devices with dynamic JSON design attribute schemas, immutable device snapshots, and append-only 12-stage lifecycle history.
4. **Universal Measurement Engine & Templates:** 14 measurement types, 8 measurement methods, lossless `cm ↔ mm ↔ in` / `deg` unit converter, 25 starter `DRAFT` templates, custom template builder with immutable versions, 3-step guided entry, independent Right/Left bilateral comparison, and append-only `measurement_revisions`.
5. **Clinical Assessment & Documentation:** Visits, structured clinical histories, 14 general / 10 orthotic / 12 prosthetic examination fields, and revisioned notes.
6. **Photography & Vector Annotation:** Rear/front camera & gallery import, photography consent warnings, immutable originals with SHA-256 checksums, and 11 normalized `CustomPainter` vector tools (pencil, eraser, arrow, line, circle, rectangle, text label, measurement line, 3-point angle marker, anatomical point, highlight) with undo/redo saved separately from original photos.
7. **Interactive 3D Anatomy Studio:** 8 original CC0 parametric 3D anatomical models (`full_body`, `upper_limb`, `lower_limb`, `foot`, `hand`, `spine`, `pelvis`, `paediatric`) behind pluggable `AnatomyViewerEngine`, camera presets, side isolation, custom model-local `(x, y, z)` landmarks, connected lines, circumferential plane visualization, and template landmark jump links.
8. **Cloud Backend, RLS, Storage & Auth:** Complete clinic-scoped PostgreSQL RLS policies across 8 RBAC roles (`platform_admin`, `clinic_admin`, `prosthetist`, `orthotist`, `technician`, `student`, `supervisor`, `read_only`), 3 private Storage buckets (`clinical-photos`, `scans-3d`, `clinical-docs`), server-only BYOK credentials table, idempotent `sync_apply_operation` RPC, GoTrue auth adapter with `FlutterSecureStorage`, and offline local role preview.
9. **Offline Synchronization Engine:** 9-step push/pull lifecycle, UUID idempotency keys, media retention until remote upload verified, field-level conflict diffing, audited manual resolution, foreground resume auto-sync, and `SyncCenterScreen`.
10. **AI Voice Clinical Interview Assistant:** Secure Deno Supabase Edge Function (`backend/supabase/functions/ai-gateway/index.ts`), Shared Pool + clinic BYOK support, 4 interview modes, English/Hindi/Marathi architecture, configurable `DRAFT` device protocols (`AFO`, `KAFO`, `BK`, `AK`, `CROW`), animated waveform UI, offline interruption preservation without fabricating answers, and mandatory **`AI-GENERATED — PENDING CLINICIAN REVIEW`** approval gate.
11. **Fabrication & Fitting Lifecycle:** Complete 6-tab workspace covering casting, STL/OBJ 3D scan attachments (metadata + SHA-256), auto-versioned designs, fabrication QC checklist, comfort-scored trial fitting approvals, delivery education, and follow-up scheduling.
12. **Offline PDF Report Generation:** Pure offline A4 PDF generator for all **13 required clinical templates** (including Complete Case Report with selectable sections, embedded local photos, tables with units, page numbers, and signature blocks).
13. **Release Hardening:** Zero-secret scan across `lib/` and `android/`, `file_picker 13.6.3` & `flutter_secure_storage 11.2.0` Built-in Kotlin upgrades, and verified Release APK.

## Verification Summary
- **Secret Audit (`lib/` & `android/`):** PASS (`0` hardcoded secrets)
- **Formatting (`dart format --output=none --set-exit-if-changed lib test`):** PASS (`143 files (0 changed)`)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Foreign Keys (`SQL_REFERENCES_COUNT`):** PASS (`111`)
- **Automated Tests (`flutter test --timeout 30s -r expanded`):** PASS (`58 passed, 0 failed`)
- **Release APK Build (`flutter build apk --release`):** PASS (`70.22 MB`)

## Known Limitations
1. **Starter Templates & Interview Protocols:** All 25 starter measurement templates and AI interview protocols are explicitly marked **`DRAFT`**. They must be reviewed and verified by a qualified P&O professional before clinical use as authoritative protocols.
2. **3D Anatomy Assets:** Ships with original CC0 parametric 3D perspective models (zero WebView overhead, 60 FPS offline). Photorealistic licensed `.glb` anatomical meshes via Filament/`thermion_flutter` can plug into `AnatomyViewerEngine` in a future release.
3. **Database Encryption at Rest:** Protected by Android OS app sandboxing + `flutter_secure_storage` for credentials; optional SQLCipher DB encryption is recommended for enterprise/managed deployments.
4. **Release Signing:** This pre-release APK is signed with the standard local debug keystore for easy sideloading/testing. Use your own production upload keystore before Play Store or clinic-wide distribution.
5. **Cloud & AI Endpoints:** This APK runs 100% offline out of the box because no private Supabase URL, anon key, or OpenAI key are embedded.

## Deployment Steps Required From You (To Enable Cloud Sync & AI)
1. **Create a Supabase project** at https://supabase.com (or self-host Supabase).
2. **Apply database migrations** via Supabase CLI:
   ```bash
   supabase login
   supabase link --project-ref <YOUR_PROJECT_REF>
   supabase db push
   psql "$DATABASE_URL" -f backend/supabase/tests/rls_verification.sql
   ```
3. **Deploy the AI Gateway Edge Function** (keeps OpenAI key strictly server-side):
   ```bash
   supabase secrets set OPENAI_API_KEY="sk-..."
   supabase functions deploy ai-gateway --verify-jwt
   ```
4. **Build a cloud-connected APK** (only public anon key goes in the build; RLS protects all clinic data):
   ```bash
   flutter build apk --release \
     --dart-define=APP_ENV=prod \
     --dart-define=SUPABASE_URL="https://<YOUR_PROJECT_REF>.supabase.co" \
     --dart-define=SUPABASE_ANON_KEY="<YOUR_PUBLIC_ANON_KEY>"
   ```
5. **Configure a production Android signing keystore** (`keytool -genkeypair ...` + `android/key.properties`, never committed to git).
6. **Clinical Review:** Have qualified P&O clinicians review, adapt, and approve the `DRAFT` starter measurement templates and AI interview protocols.
