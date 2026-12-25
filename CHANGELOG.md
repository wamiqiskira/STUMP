# Changelog

All notable changes to P&O Clinical Studio are documented in this file.

## [0.1.0-alpha] — 2026-12-25

### Added (Phase 0 — Environment & Architecture)
- Headless Windows CLI build setup (`E:\dev`: Flutter stable, OpenJDK 17, Android cmdline-tools — no Android Studio required).
- GNU AGPL-3.0 `LICENSE` and open-source community templates (`.github/ISSUE_TEMPLATE/`, PR template, CI workflow).
- Engineering documentation suite: `README.md`, `ARCHITECTURE.md` (including 3D rendering evaluation), `DATABASE_SCHEMA.md`, `SYNC_ENGINE.md`, `AI_INTEGRATION.md`, `CLINICAL_TEMPLATES.md`, `SECURITY.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `DEVELOPMENT_ROADMAP.md`, `DEVELOPMENT_STATUS.md`.
- Complete normalized **39-table** schema implemented in both Drift SQLite (`lib/database/`) and Supabase PostgreSQL migration DDL (`backend/supabase/migrations/0001_initial_schema.sql`).
- Outbox `SyncQueue` foundation with UUID operation IDs and idempotency keys (`lib/sync/`).
- Runtime environment configuration via `--dart-define` with zero hardcoded secrets (`lib/app/environment.dart`).
- Android build configuration (`org.poclinicalstudio.app`, `minSdk = 24`, `targetSdk = 35`).

### Added (Phase 1 — UI Foundation & Offline Dashboard)
- Light and dark clinical Material 3 design system (`lib/shared/themes/`).
- Responsive navigation shell (`ResponsiveScaffold`): bottom `NavigationBar` on phones, `NavigationRail` on tablets, extended clinical sidebar on wide tablets.
- `GoRouter` `StatefulShellRoute.indexedStack` across 5 primary sections: Dashboard, Patients, Cases, Templates, Settings.
- Reusable clinical UI components: `ClinicalCard`, `ClinicalLoadingState`, `ClinicalErrorState`, `ClinicalEmptyState`, `OfflineStatusBanner`, `SyncStatusBadge`.
- Offline-ready Dashboard wired to live Drift SQLite streams (`DashboardDao`): 7 pipeline metrics, live patient/case search, 5 quick actions, recent patients, recent audit activity, and synchronization status panel.
- Working Settings screen with Light/Dark/System theme switcher, offline DB health diagnostics, sync status, and environment/license details.
- Unit tests (`id_generator_test.dart`, `database_test.dart`, `sync_queue_test.dart`) and widget tests (`app_shell_test.dart`).
