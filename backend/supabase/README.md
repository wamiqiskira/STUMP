# Supabase Backend — P&O Clinical Studio

This directory contains the self-hostable / cloud Supabase backend kept strictly separated from the Flutter UI.

## Layout
- `migrations/0001_initial_schema.sql` — All 39 normalized PostgreSQL tables mirroring Drift SQLite.
- `migrations/0002_rls_and_storage.sql` — Clinic-scoped Row Level Security (8 RBAC roles) and 3 private Storage buckets (`clinical-photos`, `scans-3d`, `clinical-docs`).
- `migrations/0003_ai_byok_and_sync_rpc.sql` — Server-only `clinic_ai_credentials` table and idempotent `sync_apply_operation(...)` RPC.
- `functions/ai-gateway/index.ts` — Secure Deno Edge Function proxying OpenAI transcription, interviews, structured extraction, credit accounting, and BYOK lookups.
- `tests/rls_verification.sql` — Automated SQL assertions verifying RLS enablement, private buckets, BYOK isolation, and append-only audit logs.

## Deployment Steps (Requires Your Supabase & OpenAI Accounts)
1. Install Supabase CLI and authenticate: `supabase login`
2. Link your project: `supabase link --project-ref <YOUR_PROJECT_REF>`
3. Push database migrations: `supabase db push`
4. Verify RLS assertions against staging DB: `psql "$DATABASE_URL" -f backend/supabase/tests/rls_verification.sql`
5. Set Edge Function secrets (never commit keys or pass them to Flutter!):
   ```bash
   supabase secrets set OPENAI_API_KEY="sk-..."
   ```
6. Deploy the AI gateway Edge Function:
   ```bash
   supabase functions deploy ai-gateway --verify-jwt
   ```
7. Build the Flutter APK pointing to your project (public anon key only — RLS protects all data):
   ```bash
   flutter build apk --release \
     --dart-define=APP_ENV=prod \
     --dart-define=SUPABASE_URL="https://<YOUR_PROJECT_REF>.supabase.co" \
     --dart-define=SUPABASE_ANON_KEY="<YOUR_PUBLIC_ANON_KEY>"
   ```
