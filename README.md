# P&O Clinical Studio

Open-source, offline-first clinical workstation for **Prosthetics & Orthotics (P&O)** professionals, students, clinical educators, and rehabilitation centres.

> [!NOTE]
> **Current Status:** `v1.4.0-beta.1` — **Resilient DoH + foreground-resumed OAuth (fixes `Failed host lookup` on Google & ChatGPT login), Native Android Google Sign-In (`grant_type=id_token`) branding support, natural osteological bone & sculpted tissue upgrades for all 2D diagrams and 3D Anatomy Studio models (8 models × 3 display modes), vendor-neutral naming (`0` company names in app/UI), production-signed, Supabase cloud-connected (`rpvyuwanaoicvgfwywlo`).** See [DEVELOPMENT_STATUS.md](DEVELOPMENT_STATUS.md) and [RELEASE_NOTES.md](RELEASE_NOTES.md).

## What P&O Clinical Studio Is

P&O Clinical Studio is a dedicated mobile and tablet clinical workstation — not a generic hospital EMR or web app. It is built Android-first with Flutter and designed for full iOS compatibility, local SQLite persistence before any network call, and future cloud synchronization via Supabase.

Planned lifecycle capabilities (implemented sequentially across Phases 0–13):

1. Patient registration (`PO-YYYY-NNNNNN`) with consent tracking.
2. Clinical case / job management (`PO-YYYY-NNNNNN-NN`).
3. Configurable Prosthetics & Orthotics device classification library.
4. Universal template-driven measurement engine with bilateral comparisons & revision history.
5. Structured clinical assessments, visits, and date-stamped notes.
6. Photography and vector-based editable photo annotations.
7. Interactive 3D Anatomy Studio with model-local anatomical landmarks.
8. Cloud backend (Supabase PostgreSQL, Auth, Storage, RLS, Edge Functions).
9. Offline-first outbox synchronization & revision conflict resolution.
10. AI Clinical Interview Assistant (Bring Your Own ChatGPT via **Sign in with ChatGPT / SIWC** OAuth 2.0 + PKCE token sharing — zero native OpenAI keys in APK).
11. Casting, 3D scan attachments (STL/OBJ), design, fabrication, trial fitting, delivery & follow-up.
12. Offline local PDF report generation.

## Architecture Overview

```text
lib/
  app/            # Bootstrap, GoRouter shell, runtime environment config
  core/           # Constants, errors, ID generators, connectivity, secure storage, reusable widgets
  database/       # Drift SQLite schema (39 normalized tables), DAOs, migrations
  sync/           # Outbox sync queue, conflict resolver, repository & engine interfaces
  features/       # Feature-first modules (dashboard, patients, cases, templates, settings, ...)
  shared/         # Clinical theme tokens, typography, shared models & widgets
backend/
  supabase/       # PostgreSQL migrations, Edge Functions, RLS policies, backend tests
```

Key documentation:
- [ARCHITECTURE.md](ARCHITECTURE.md) — System design, state/navigation, 3D rendering evaluation
- [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) — Normalized 39-table relational schema
- [SYNC_ENGINE.md](SYNC_ENGINE.md) — Offline-first outbox, idempotency, conflict preservation
- [AI_INTEGRATION.md](AI_INTEGRATION.md) — Secure backend OpenAI gateway, credits, safety rules
- [CLINICAL_TEMPLATES.md](CLINICAL_TEMPLATES.md) — Versioned templates & clinical review lifecycle
- [SECURITY.md](SECURITY.md) — Threat model, RBAC/RLS matrix, DPDP Act privacy controls
- [DEVELOPMENT_ROADMAP.md](DEVELOPMENT_ROADMAP.md) — Phases 0–13 deliverables & acceptance criteria
- [CONTRIBUTING.md](CONTRIBUTING.md) — Contribution workflow & clinical template guidelines
- [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) — Community standards
- [CHANGELOG.md](CHANGELOG.md) — Release history

## Headless Windows Setup (No Android Studio Required)

This repository is engineered to build Android APKs cleanly using **command-line tools only** (no Android Studio GUI required).

### Recommended Directory Layout (`E:\dev`)

| Component | Path |
| --- | --- |
| Flutter SDK (stable) | `E:\dev\flutter` |
| Eclipse Temurin OpenJDK 17 | `E:\dev\jdk17` |
| Android SDK & cmdline-tools | `E:\dev\android-sdk` |
| Dart Pub Cache | `E:\dev\pub-cache` |
| Gradle Home | `E:\dev\gradle-home` |

### Environment Variables

Set these in PowerShell (or dot-source `scripts/env.ps1`):

```powershell
$env:JAVA_HOME        = "E:\dev\jdk17"
$env:ANDROID_HOME     = "E:\dev\android-sdk"
$env:ANDROID_SDK_ROOT = "E:\dev\android-sdk"
$env:FLUTTER_ROOT     = "E:\dev\flutter"
$env:PUB_CACHE        = "E:\dev\pub-cache"
$env:GRADLE_USER_HOME = "E:\dev\gradle-home"
$env:PATH             = "E:\dev\jdk17\bin;E:\dev\flutter\bin;E:\dev\android-sdk\cmdline-tools\latest\bin;E:\dev\android-sdk\platform-tools;$env:PATH"
```

Configure Flutter once:

```powershell
flutter config --no-analytics --jdk-dir "E:\dev\jdk17" --android-sdk "E:\dev\android-sdk"
flutter doctor -v
```

### Gradle Local Java Override

Keep machine-specific paths out of git. In `E:\dev\gradle-home\gradle.properties`:

```properties
org.gradle.java.home=E:/dev/jdk17
org.gradle.jvmargs=-Xmx3G -XX:MaxMetaspaceSize=768m
```

## Development Commands

```powershell
# Install dependencies
flutter pub get

# Generate Drift database code
dart run build_runner build --delete-conflicting-outputs

# Format check, static analysis, and tests
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test

# Build Debug APK (offline-only dev mode by default)
flutter build apk --debug

# Build with explicit environment flags (no secrets hardcoded)
flutter build apk --debug --dart-define=APP_ENV=dev
flutter build apk --release --dart-define=APP_ENV=prod --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR-ANON-KEY
```

Output APK location: `build/app/outputs/flutter-apk/app-debug.apk`.

## Licensing

- **Application source code:** GNU Affero General Public License v3.0 ([LICENSE](LICENSE)) — protects the open-source clinical core, including modified network-hosted deployments.
- **Community clinical templates & documentation:** Recommended `CC-BY-4.0` (with explicit attribution, author, version, and clinical review status).
- **Anatomical 3D assets:** Only properly licensed open assets (`CC0` / `CC-BY-4.0` or explicitly granted licenses) may be bundled. No copyrighted anatomical assets are committed without permission.

## Non-Negotiable Clinical Principles

- Local SQLite persistence before any network operation.
- Zero hardcoded API keys or secrets inside the APK.
- All unreviewed clinical templates remain labelled `DRAFT` until verified by a qualified P&O professional.
- AI outputs never autonomously approve clinical documentation, alter measurements, or invent missing clinical data.
