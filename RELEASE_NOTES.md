# P&O Clinical Studio — `v1.1.0-beta.4` Release Notes (Cloud-Connected)

**Open-source (GNU AGPL-3.0), offline-first Prosthetics & Orthotics clinical workstation — now connected to your live Supabase cloud backend!**

## Download & Integrity
- **APK:** `po-clinical-studio-v1.1.0-beta.4-cloud-release.apk`
- **Size:** `71.08 MB` (`74,531,116` bytes)
- **SHA-256:** `247c43cfe45fa6e3ac985f3635a99d6eb5dff432fe65476ef4b5d3a243fabbe4`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Cloud Backend:** `https://rpvyuwanaoicvgfwywlo.supabase.co` (`ap-northeast-2`, Postgres `17.12`, modern publishable key injected strictly via `--dart-define` — zero secrets or service-role keys in source code or APK).

## What's New in `v1.1.0-beta.4`
- **Supabase Cloud Database Live & Hardened (`rpvyuwanaoicvgfwywlo`):**
  - **41 tables** created with **41/41 Row Level Security (RLS) enabled** (`0` disabled).
  - **89 public RLS policies** enforcing strict clinic-scoped RBAC across all 8 roles.
  - **3 private Storage buckets** (`clinical-photos`, `scans-3d`, `clinical-docs`) with `SELECT`, `INSERT`, `UPDATE`, and `DELETE` policies.
  - **`on_auth_user_created` bootstrap trigger** automatically creates a `profiles` row, personal `clinics` workspace, and `clinic_members` (`clinic_admin`) row when a clinician signs up.
  - Added [0004_security_hardening_and_auth_bootstrap.sql](backend/supabase/migrations/0004_security_hardening_and_auth_bootstrap.sql) locking down `SECURITY DEFINER` execute grants (`REVOKE ... FROM PUBLIC, anon`), optimizing `(SELECT auth.uid())`, and adding 8 multi-tenant foreign-key/RLS indexes.
- **Automatic Real Clinic UUID Lookup:** `SupabaseAuthRepository` fetches the user's real clinic UUID & role from `/rest/v1/clinic_members` immediately after sign-in/sign-up so cloud sync passes valid tenant IDs to `sync_apply_operation`.
- **Includes Everything from `v1.1.0-beta.1–3`:** Ottobock-style 1-inch circumferential & Sound vs Affected longitudinal diagrams (all 5 P&O families), 4-sheet rough clinic paper diagram notebook (`Circumference`, `Longitudinal`, `Sound side`, `Free / socket`), unified single-page clinical record sheet, Notes-style Home, upgraded 3D wireframe anatomy with active 1-inch ruler highlight, printable PDF 1-inch profile chart + multi-sheet vector sketches, and Bring Your Own ChatGPT (SIWC).

## Verification Summary
- **Secret Audit (`lib/` & `android/`):** PASS (`0` hardcoded secrets/keys)
- **Formatting:** PASS (`156 files`)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Foreign Keys (`SQL_REFERENCES_COUNT`):** PASS (`111`)
- **Automated Tests:** PASS (**`73 passed, 0 failed`**)
- **Supabase Security Advisor:** `0` errors (1 intentional `INFO` on server-only `clinic_ai_credentials`, 6 intentional `authenticated`-only `SECURITY DEFINER` RPC/helper notices locked with `SET search_path = public` and `auth.uid()` guards)
- **Cloud Release APK Build:** PASS (`71.08 MB`)

## Optional Next Steps
1. **OpenAI SIWC Client ID:** Register at OpenAI Developer Portal (`org.poclinicalstudio.app://oauth/siwc-callback`) and paste the public `oaiapp_...` Client ID inside the AI Interview screen (or rebuild with `--dart-define=SIWC_CLIENT_ID="oaiapp_..."`).
2. **Production Android Signing:** Configure your own upload keystore before Play Store or clinic-wide distribution.
3. **Clinician Review:** Review & approve all 25 starter **`DRAFT`** measurement templates and AI interview protocols.
