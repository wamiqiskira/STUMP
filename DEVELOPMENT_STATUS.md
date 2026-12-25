# Development Status — P&O Clinical Studio

_Last updated: 2026-12-26 (**`v1.3.0-beta.1` — First-Open Sign in with Google (Supabase PKCE `s256`), Welcome Onboarding Gate & Reusable Loopback OAuth**)_

## Completed Phases & Milestones
- **Phase 0–13 (`v1.0.0-rc.1`, `49ca577`):** Full 39-table Drift SQLite + PostgreSQL DDL/RLS/Storage/RPC backend, Patient Management, Cases & Device Library (11 categories, 91 devices), Measurement Engine & 25 `DRAFT` templates, Clinical Docs, Photography & 11-tool Vector Annotation, 3D Anatomy Studio, Auth, 9-step Sync Engine, AI Voice Assistant, Fabrication & Fitting (6 tabs), Offline PDF Reports (13 templates).
- **SIWC Update (`v1.0.0-rc.2`, `69b64b5`):** Bring Your Own ChatGPT (`Sign in with ChatGPT`) OAuth 2.0 + PKCE (`S256`) token sharing.
- **UX Redesign (`v1.1.0-beta.1`–`beta.3`):** Notes-style Home, Unified Single-Page Record, Ottobock 1-inch circumferential + longitudinal diagrams (all 5 P&O families), 4-sheet rough clinic paper diagram notebook, 3D Wireframe + active 1-inch ruler, printable PDF 1-inch chart + multi-sheet vector sketches, 7 SQLite indexes.
- **Supabase Cloud Live & Production Signing (`v1.1.0-beta.4`–`beta.5`):** 41 RLS tables, 89 public policies, 4 storage policies, 3 private buckets, `on_auth_user_created` bootstrap trigger, gitignored `android/key.properties` signing (`upload` keystore).
- **Theme Revamp, Diagram Fix & Inline Examination (`v1.2.0-beta.1`):** Fixed collapsed `0px` phone longitudinal diagram, bundled offline **Uncut Sans** (SIL OFL) font and revamped light/dark theme to match `mindovermeter.com`, added inline **Examination dropdowns** (`General` 11, `Prosthetic` 8, `Orthotic` 8), sticky **`Examination`** jump chip, **`Add examination`** / **`Add clinical history`** buttons, and expanded inline Clinical History persistence.
- **Open-Source SIWC Dynamic Registration (`v1.2.0-beta.2`):** Removed fake custom scheme; added `http://127.0.0.1:<port>/auth/callback` loopback server, `dynamic_agent_client` + persistent `ext_agent_host_id`, loopback-only Android `network_security_config.xml`, `/v1/models` auto-discovery, and streaming `POST /v1/responses` (`store: false`, `stream: true`).
- **First-Open Sign in with Google & Welcome Gate (`v1.3.0-beta.1`):**
  - Extracted reusable `OAuthLoopbackServer` shared by Supabase Google OAuth and OpenAI open-source SIWC.
  - Added Supabase GoTrue Google OAuth PKCE (`s256`, `POST /auth/v1/token?grant_type=pkce`) with automatic clinic membership lookup and Google `name` metadata fallback.
  - Added MindOverMeter-styled `/welcome` onboarding screen (`Continue with Google`, inline email sign-in/signup, and `Continue offline without account`), plus `Continue with Google` on `Settings → Account & Cloud Access`.
  - Cloud builds route to `/welcome` on first open; offline local-only builds route straight to `/dashboard`.

## Final Verification Results (`v1.3.0-beta.1`)
| Check | Result |
| --- | --- |
| Secret scan (`lib/` & `android/app/src/`, excl. gitignored key configs) | **PASS** — `0` hardcoded secrets/keys |
| `dart format lib test` | **PASS** — `164 files` formatted |
| `flutter analyze` | **PASS** — `No issues found!` |
| `SQL_REFERENCES_COUNT` | **PASS** — `112` |
| `flutter test --timeout 30s -r expanded` | **PASS** — **`80 passed, 0 failed`** |
| `apksigner.bat verify --print-certs` | **PASS** — `upload` keystore (`c917dcd7...f86`) |
| `flutter build apk --release` (signed cloud) | **PASS** — **`71.58 MB`** (`75,059,765` bytes) |
| Signed Cloud APK SHA-256 | `8e57d3cff277e063c51f0a1138c07305b42c4287f8ab6ed86e3040edc2ac0260` |
| Signing Cert SHA-256 (public) | `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86` |
