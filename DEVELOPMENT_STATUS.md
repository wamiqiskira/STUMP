# Development Status — P&O Clinical Studio

_Last updated: 2026-12-26 (**`v1.4.0-beta.4` — Immediate `0ms` ChatGPT SIWC Code Exchange & Zero-Secret Diagnostics**)_

## Completed Phases & Milestones
- **Phase 0–13 (`v1.0.0-rc.1`, `49ca577`):** Full 39-table Drift SQLite + PostgreSQL DDL/RLS/Storage/RPC backend, Patient Management, Cases & Device Library (11 categories, 91 devices), Measurement Engine & 25 `DRAFT` templates, Clinical Docs, Photography & 11-tool Vector Annotation, 3D Anatomy Studio, Auth, 9-step Sync Engine, AI Voice Assistant, Fabrication & Fitting (6 tabs), Offline PDF Reports (13 templates).
- **SIWC Update (`v1.0.0-rc.2`, `69b64b5`):** Bring Your Own ChatGPT (`Sign in with ChatGPT`) OAuth 2.0 + PKCE (`S256`) token sharing.
- **UX Redesign (`v1.1.0-beta.1`–`beta.3`):** Notes-style Home, Unified Single-Page Record, anatomical 1-inch circumferential + longitudinal diagrams (all 5 P&O families), 4-sheet rough clinic paper diagram notebook, 3D Wireframe + active 1-inch ruler, printable PDF 1-inch chart + multi-sheet vector sketches, 7 SQLite indexes.
- **Supabase Cloud Live & Production Signing (`v1.1.0-beta.4`–`beta.5`):** 41 RLS tables, 89 public policies, 4 storage policies, 3 private buckets, `on_auth_user_created` bootstrap trigger, gitignored `android/key.properties` signing (`upload` keystore).
- **Theme Revamp, Diagram Fix & Inline Examination (`v1.2.0-beta.1`):** Fixed collapsed `0px` phone longitudinal diagram, bundled offline **Uncut Sans** (SIL OFL) font and revamped light/dark theme, added inline **Examination dropdowns** (`General` 11, `Prosthetic` 8, `Orthotic` 8), sticky **`Examination`** jump chip, **`Add examination`** / **`Add clinical history`** buttons, and expanded inline Clinical History persistence.
- **Open-Source SIWC Dynamic Registration (`v1.2.0-beta.2`):** Removed placeholder custom scheme; added `http://127.0.0.1:<port>/auth/callback` loopback server, `dynamic_agent_client` + persistent `ext_agent_host_id`, loopback-only Android `network_security_config.xml`, `/v1/models` auto-discovery, and streaming `POST /v1/responses` (`store: false`, `stream: true`).
- **First-Open Sign in with Google & Welcome Gate (`v1.3.0-beta.1`):** Extracted reusable `OAuthLoopbackServer`, added Supabase Google OAuth PKCE (`s256`), MindOverMeter-styled `/welcome` onboarding gate (with email sign-in & offline continue), and `Continue with Google` on `Settings → Account & Cloud Access`.
- **Resilient OAuth, Native Google Branding, Natural Bones & Vendor-Neutral Naming (`v1.4.0-beta.1`):**
  - Added RFC 8484 DoH fallback (`DohResolver` / `ResilientHttpClient`) + transient connection retry backoff + strict TLS SNI verification across Supabase Auth, Sync, and ChatGPT SIWC.
  - Added `ensureAppForegroundForOAuth` (Chrome Custom Tabs auto-dismiss + foreground resume wait) and high-contrast dark-mode error banners.
  - Added `google_sign_in` (`6.3.0`), `GOOGLE_WEB_CLIENT_ID` support, and `signInWithGoogleIdToken` (`grant_type=id_token`).
  - Built shared `anatomical_bone_renderer.dart` and upgraded all 5 2D diagram families + all 8 3D Anatomy Studio models with anisotropic contours, sculpted osteological bones, cartilage accents, and 3-way view selector (`Tissue + Bones` / `Skeleton` / `Wireframe`).
  - Removed all third-party company-name references across `lib/` and `test/` (`0` hits).

- **Native Android Google Sign-In Active (`v1.4.0-beta.2`):**
  - Rebuilt with build-time `--dart-define=GOOGLE_WEB_CLIENT_ID=...` (never committed to git) so Android opens the native **`P&O Clinical Studio`** account sheet directly via Supabase `grant_type=id_token`.
  - Clears cached Google session before `signIn()` so the picker always displays; surfaces Supabase auth errors directly instead of silently falling back to browser PKCE.
- **ChatGPT SIWC `invalid_grant` Fix & `@siwc/local` DevKit Alignment (`v1.4.0-beta.3`):**
  - Removed connection retries from single-use `authorization_code` POST and added DNS pre-warming for `auth.openai.com`.
  - Added loopback `state` validation (`400` without closing listener), `Cache-Control: no-store`, `Referrer-Policy: no-referrer`, and `history.replaceState(null, "", "/auth/complete")`.
  - Aligned PKCE verifier length (`32` bytes), defaulted `sendHostId: false`, saved issued `client_id` before token exchange, explicitly form-encoded bodies, omitted `text.format` on `/v1/responses` with fence stripping, added `Reset registration`, and upgraded error banners.
- **Immediate `0ms` ChatGPT SIWC Exchange & Zero-Secret Diagnostics (`v1.4.0-beta.4`):**
  - Fires the single-use `authorization_code` POST immediately upon loopback callback receipt (no Custom Tabs foreground wait blocking fresh codes); retries once after waiting for foreground ONLY on pre-connect socket/DNS failures (`response == null`).
  - Added duplicate-tap guard (`_isConnectingChatGpt`), loopback metadata (`scope`, `queryKeys`, `receivedAt`), safe zero-secret `Diag:` error summaries, and real-`HttpServer` + `ResilientHttpClient` wire-byte tests.

## Final Verification Results (`v1.4.0-beta.4`)
| Check | Result |
| --- | --- |
| Secret scan (`lib/` & `android/app/src/`, zero client IDs/secrets) | **PASS** — `0` hardcoded secrets/keys |
| `flutter analyze` | **PASS** — `No issues found!` |
| `flutter test --timeout 30s -r expanded` | **PASS** — **`90 passed, 0 failed`** |
| `apksigner.bat verify --print-certs` | **PASS** — `upload` keystore (`c917dcd7...f86`) |
| `flutter build apk --release` (signed cloud + native Google) | **PASS** — **`72.35 MB`** (`75,865,333` bytes) |
| Signed Cloud APK SHA-256 | `1d95860519678f57a5579d9fb608ef6e1a38ab620325fdd6f00ccd0ac8591f09` |
| Signing Cert SHA-256 (public) | `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86` |
