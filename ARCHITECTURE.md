# Architecture Specification — P&O Clinical Studio

## 1. Guiding Principles

1. **Android-first, iOS-ready:** Single Flutter codebase using cross-platform plugins and clean platform abstractions.
2. **Offline-first:** Every clinical write commits to local SQLite (via Drift) **before** attempting any network operation. The app remains fully functional without internet connectivity.
3. **Backend-agnostic boundaries:** Supabase-specific SDK calls live behind repository/service interfaces inside `lib/shared/repositories/` and `lib/sync/`. UI widgets never import backend SDKs directly.
4. **Template-driven clinical engine:** Devices, measurement protocols, and interview scripts are versioned data objects rather than hardcoded per-device Flutter forms.
5. **Traceability & non-destructive edits:** Clinical records use soft deletion (`deleted_at`), optimistic concurrency (`revision`), append-only status/measurement histories, and `audit_logs`.
6. **Zero secrets in client binaries:** Runtime configuration uses `--dart-define`. Permanent AI provider keys exist solely on the backend.

## 2. Repository & Module Structure

```text
e:\STUMP\
  lib/
    main.dart                       # Thin entry point calling bootstrap()
    app/
      app.dart                      # MaterialApp.router root, theme binding
      bootstrap.dart                # Binding init, error hooks, DB startup
      environment.dart              # APP_ENV, SUPABASE_URL, SUPABASE_ANON_KEY (--dart-define)
      router.dart                   # GoRouter StatefulShellRoute (5 primary tabs)
    core/
      constants/                    # App metadata, clinical enums (CaseStatus, UserRole, Laterality)
      errors/                       # Typed AppException hierarchy
      extensions/                   # Context/formatting helpers
      services/                     # ID generator, connectivity stream, secure storage
      utilities/                    # Pure utilities (unit conversions in Phase 4)
      widgets/                      # Reusable clinical UI components & responsive scaffold
    database/
      database.dart                 # @DriftDatabase (39 tables), foreign keys PRAGMA, schemaVersion
      database_provider.dart        # Riverpod Provider<AppDatabase>
      tables/                       # Normalized Drift table definitions by domain
      daos/                         # Reactive SQLite DAOs (DashboardDao, ...)
      migrations/                   # Versioned schema migration strategies
    sync/
      sync_queue.dart               # Outbox writer & reactive pending counter
      sync_repository.dart          # Remote transport interface (offline stub in Phase 0-1)
      conflict_resolver.dart        # Revision-based conflict detection & preservation
      sync_engine.dart              # Sync lifecycle orchestrator
    features/
      authentication/               # Phase 8
      dashboard/                    # Phase 1 (active)
      patients/                     # Phase 1 shell -> Phase 2 full CRUD
      cases/                        # Phase 1 shell -> Phase 3 full lifecycle
      prosthetics/                  # Phase 3+
      orthotics/                    # Phase 3+
      measurements/                 # Phase 4
      templates/                    # Phase 1 shell -> Phase 4 versioned templates
      anatomy/                      # Phase 7 (3D Anatomy Studio)
      clinical_assessment/          # Phase 5
      history_taking/               # Phase 5
      ai_assistant/                 # Phase 10
      photography/                  # Phase 6
      annotations/                  # Phase 6
      fabrication/                  # Phase 11
      fitting/                      # Phase 11
      reports/                      # Phase 12
      settings/                     # Phase 1 (active)
    shared/
      models/                       # Shared immutable domain DTOs
      repositories/                 # Repository interfaces
      themes/                       # Light & dark clinical themes, color & typography tokens
      widgets/                      # Shared domain widgets
  backend/
    supabase/
      migrations/                   # PostgreSQL DDL matching Drift schema
      functions/                    # Edge Functions (AI gateway, sync helpers)
      policies/                     # RLS policies (Phase 8)
      tests/                        # SQL / RLS verification tests (Phase 8)
  test/
    unit/                           # DB, ID generation, sync queue, domain logic
    widget/                         # Responsive shell, dashboard, theme switching
```

## 3. Core Technology Choices

| Layer | Technology | Rationale |
| --- | --- | --- |
| UI Framework | Flutter (stable) / Dart | Single Android/iOS codebase, high-FPS CustomPainter annotations, strong offline tooling |
| State Management | `flutter_riverpod` | Compile-safe DI, easy provider overrides for unit/widget tests, clean reactive streams |
| Navigation | `go_router` | `StatefulShellRoute.indexedStack` preserves tab state; deep-link ready |
| Local Database | `drift` + `sqlite3_flutter_libs` | Type-safe SQLite ORM, reactive `Stream` queries, real FK constraints & migrations |
| Networking | `dio` | Interceptors, timeouts, cancel tokens, resumable upload support |
| Connectivity | `connectivity_plus` | Reactive online/offline awareness driving status UI & sync triggers |
| Secure Storage | `flutter_secure_storage` | Android Keystore / iOS Keychain for session tokens & credentials |
| Identifiers | `uuid` | Offline-safe UUIDv4 primary keys preventing ID collisions across devices |
| Formatting | `intl` | Locale-aware dates/numbers ready for multi-language expansion |

## 4. Responsive Navigation Architecture

`ResponsiveScaffold` adapts across breakpoints without duplicating feature screens:

- **Phone (`< 600dp`):** Bottom `NavigationBar` with 5 primary destinations (Dashboard, Patients, Cases, Templates, Settings).
- **Compact Tablet (`600dp – 1023dp`):** Vertical `NavigationRail` maximizing horizontal workspace.
- **Expanded Tablet (`>= 1024dp`):** Extended `NavigationRail` / clinical sidebar displaying P&O Clinical Studio identity, connectivity indicator, and sync badge.

## 5. 3D Rendering Library Evaluation (Part 2.4)

Three Flutter-compatible 3D rendering candidates were evaluated for Phase 7 (**3D Anatomy Studio**):

| Criterion | `thermion_flutter` (Filament) | `model_viewer_plus` (WebView) | `flutter_3d_controller` (WebView/native bridge) |
| --- | --- | --- | --- |
| Rendering engine | Native C++ Google Filament (PBR) | Chromium/WKWebView `<model-viewer>` | `<model-viewer>` / embedded web wrapper |
| Android & iOS support | Android (Vulkan/OpenGL ES) & iOS (Metal) | Android & iOS | Android & iOS |
| True offline support | Excellent (direct bundled `.glb`/`.ktx`) | Requires bundled assets + local loopback server | Requires bundled assets + local bridge |
| Model-local landmark precision | **Excellent** (direct raycasting, 3D world entities, camera matrix projection) | Good (HTML `data-position` / `data-normal` hotspot slots) | Limited (overlaying custom Flutter markers requires manual projection) |
| Circumferential plane rendering | **Excellent** (procedural ring/plane mesh at anatomical height) | Difficult (no direct procedural geometry API) | Limited |
| Memory footprint (low-RAM Android) | Low-moderate (no WebView process overhead) | Higher (WebView renderer process) | Higher (WebView renderer process) |
| Integration complexity | Higher (IBL/skybox assets, native packaging) | Low (quick declarative setup) | Low-moderate |

### Selected Architecture Decision

- **Abstraction:** Define an engine-agnostic `AnatomyViewerEngine` interface in `lib/features/anatomy/` exposing camera presets (anterior/posterior/medial/lateral/reset), regional isolation, landmark CRUD in model-local coordinates `(x, y, z)`, raycast hit picking, and circumferential measurement plane visualization.
- **Primary Implementation (Phase 7 shipped):** `Procedural3dAnatomyEngine` (`lib/features/anatomy/domain/anatomy_models.dart`, `data/procedural_anatomy_mesh.dart`, `presentation/anatomy_3d_painter.dart`) — 100% original CC0 parametric 3D perspective engine across all 8 anatomical models (`full_body`, `upper_limb`, `lower_limb`, `foot`, `hand`, `spine`, `pelvis`, `paediatric`). Chosen for the first open-source release because it delivers true interactive rotation/zoom/presets, model-local `(x, y, z)` landmarks, connected measurement paths, circumferential plane visualization, zero WebView overhead, zero copyright/licensing risk, and smooth 60 FPS offline execution on low-RAM Android devices without unverified native `thermion_flutter` binaries on Flutter `3.50.4`.
- **Pluggable Future Upgrade Path:** Because all UI and persistence target `AnatomyViewerEngine`, native Filament (`thermion_flutter`) with licensed `.glb` meshes or `model_viewer_plus` can be swapped in later without changing database schema, template links, or annotation coordinates.

## 6. Environment Configuration

Runtime flags passed via `--dart-define`:

- `APP_ENV`: `dev` (default), `staging`, or `prod`.
- `SUPABASE_URL`: Optional backend URL (empty = offline-only mode).
- `SUPABASE_ANON_KEY`: Optional public anon key (RLS enforced server-side).

No OpenAI secret keys, service-role keys, or clinic credentials are ever bundled into Flutter code or APK resources.
