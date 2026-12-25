# Supabase Backend — P&O Clinical Studio

Isolated cloud backend directory for Supabase PostgreSQL, Authentication, Storage, Edge Functions, and Row Level Security (RLS) policies.

> **Status:** Schema DDL scaffolded in Phase 0. Supabase Auth, Storage buckets, RLS policies, and API integration deploy in **Phase 8**. AI Gateway Edge Function deploys in **Phase 10**.

## Layout

- `migrations/0001_initial_schema.sql` — Normalized 39-table PostgreSQL schema mirroring Drift SQLite.
- `policies/` — Clinic-scoped RBAC Row Level Security (RLS) policies (Phase 8).
- `functions/` — Supabase Edge Functions including secure OpenAI AI Gateway (Phase 10).
- `tests/` — Database & RLS isolation tests (Phase 8).
