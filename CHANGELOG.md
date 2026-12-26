# Changelog

All notable changes to P&O Clinical Studio are documented in this file.

## [1.4.0-beta.4] — 2026-12-26

### Fixed & Improved (Immediate `0ms` ChatGPT SIWC Code Exchange & Zero-Secret Diagnostics)
- **Eliminated Chrome Custom Tabs Foreground-Wait Delay (`siwc_auth_service.dart`, `ai_interview_screen.dart`):** Single-use `authorization_code` POST now fires **immediately (`0ms`)** when the loopback callback arrives instead of waiting for Android `AppLifecycleState.resumed` (preventing single-use codes from expiring while the user looks at the confirmation tab). Falls back to `waitForForegroundOnPreConnectError` with **exactly one** retry ONLY when a pre-connect socket/DNS failure occurs (`response == null`); never retries HTTP responses, `receiveTimeout`, or `sendTimeout`.
- **Duplicate-Tap Guard (`ai_interview_screen.dart`):** Added `_isConnectingChatGpt` guard to disable **`Continue with ChatGPT`** and **`Reset registration`** while an OAuth flow is active. Best-effort `closeInAppWebView()` cleanup runs after token exchange succeeds.
- **Safe Callback Metadata & Zero-Secret Diagnostics (`oauth_loopback_server.dart`, `siwc_loopback_server.dart`, `siwc_auth_service.dart`):** Captured `scope`, `queryKeys`, and `receivedAt` on loopback callbacks and appended non-secret `Diag:` metadata (`mode`, `cb_client` prefix/len, `cb_keys`, `cb_scope`, `code_len`, `delay_ms`, `fg_retry`, `port`) plus `http` status, `error_reason`, and `x-request-id` to failures. Raw `code`, `code_verifier`, `state`, `nonce`, and tokens are NEVER logged or displayed.
- **Real-Socket Wire Verification (`test/unit/siwc_ai_test.dart`):** Added a real `HttpServer` + `ResilientHttpClient.createDio()` test verifying exact `POST`, `application/x-www-form-urlencoded`, `Accept: application/json`, exact form fields, and zero-secret diagnostic formatting on `400 invalid_grant`, plus a pre-connect foreground-retry test.
- **Verification:** `SECRET_HITS=0`, `OTTOBOCK_LIB_TEST_HITS=0`, `flutter analyze` zero issues, **`90 passed, 0 failed`**, Signed Cloud APK **`72.35 MB`** (`75,865,333` bytes, SHA-256 `1d95860519678f57a5579d9fb608ef6e1a38ab620325fdd6f00ccd0ac8591f09`, cert SHA-256 `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86`).

## [1.4.0-beta.3] — 2026-12-26

### Fixed (Sign in with ChatGPT `invalid_grant` — Aligned with Official `@siwc/local` DevKit)
- **Single-Use Authorization Code Exchange (`siwc_auth_service.dart`):** Removed `runWithConnectionRetry` from `grant_type=authorization_code` POST so a single-use authorization code is never resubmitted on transient errors (refresh-token rotation retains retries). Pre-warms DNS for `auth.openai.com` before exchanging the code.
- **Loopback State Validation & Replay Protection (`oauth_loopback_server.dart`, `siwc_loopback_server.dart`):** Added `setExpectedState(...)` so mismatched/missing `state` receives HTTP `400` (`Invalid sign-in state`) without consuming the listener; added `Cache-Control: no-store`, `Referrer-Policy: no-referrer`, and `history.replaceState(null, "", "/auth/complete")` so Chrome Custom Tabs cannot reload/resubmit a used `?code=...` URL; updated confirmation copy to guide tapping the close (`X`) button.
- **Exact DevKit OAuth Parameters (`siwc_auth_service.dart`):** Changed PKCE verifier and tokens to 32 random bytes (43-char base64url), defaulted `sendHostId: false` (omitting `ext_agent_host_id` unless opted in), persisted issued `client_id` (`oaiapp_...`) **before** exchanging the code (preventing duplicate dynamic registrations), and explicitly encoded form bodies via `Uri(queryParameters: formData).query`.
- **Actionable Error Messages & Reset Button (`siwc_auth_service.dart`, `ai_interview_screen.dart`):** `_extractError` now reports `error`, `error_description`, `x-request-id`, and `invalid_grant` guidance; added a **`Reset registration`** button beside **`Continue with ChatGPT`** when disconnected and styled `_statusMessage` in a high-contrast dark/light banner.
- **Responses API Compatibility (`siwc_ai_gateway_service.dart`):** Omitted `text: { format: { type: 'json_object' } }` on `POST /v1/responses` to match official `@siwc/local` `responses.ts`, and added `stripMarkdownCodeFence(...)` before JSON parsing.
- **Native Android Google Sign-In Retained:** Built with `--dart-define=GOOGLE_WEB_CLIENT_ID` (never committed to Git).
- **Verification:** `SECRET_HITS=0`, `OTTOBOCK_LIB_TEST_HITS=0`, `flutter analyze` zero issues, **`88 passed, 0 failed`**, Signed Cloud APK **`72.35 MB`** (`75,865,333` bytes, SHA-256 `d837febc53f62f19da889020ebe2d41f3c40f568dbb2d472754fe2a52b1ef673`, cert SHA-256 `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86`).

## [1.4.0-beta.2] — 2026-12-26

### Fixed (Native Android Google Sign-In Account Picker & Error Surfacing)
- **Built with Native Google Sign-In (`GOOGLE_WEB_CLIENT_ID` via `--dart-define` only):** Android now opens the native **`P&O Clinical Studio`** Google account sheet directly (`POST /auth/v1/token?grant_type=id_token`) without opening a browser tab or showing `*.supabase.co`. Zero client IDs or secrets are committed to Git.
- **Always Shows Account Picker (`google_oauth_flow.dart`):** Silently clears any cached native Google session (`googleSignIn.signOut()`) before `signIn()` so clinicians can always choose the right account.
- **Direct Supabase Error Surfacing:** Separated the `signInWithGoogleIdToken(...)` call from the Play-Services fallback `try/catch` so server-side auth errors surface cleanly in the UI banner rather than silently dropping back to browser PKCE.
- **Verification:** `SECRET_HITS=0`, `flutter analyze` zero issues, **`87 passed, 0 failed`**, Signed Cloud APK **`72.35 MB`** (`75,865,225` bytes, SHA-256 `60900c62007c8597f129c15e45ceee1020a951fa295508ea887f7b177fdc9263`, cert SHA-256 `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86`).

## [1.4.0-beta.1] — 2026-12-26

### Fixed (Google & ChatGPT OAuth `Failed host lookup` + Dark-Mode Error Contrast)
- **RFC 8484 DNS-over-HTTPS Fallback (`ResilientHttpClient` / `DohResolver`):** Resolves hostnames via `1.1.1.1` / `8.8.8.8` DoH over IP literals whenever Android system DNS fails or is ISP-filtered (`Failed host lookup` on `*.supabase.co` networks), while preserving **100% strict TLS SNI + certificate verification** (original hostname passed to `SecureSocket.secure`). Includes TTL caching and transient connection retry backoff (`400ms`, `900ms`, `1800ms`; never retries 4xx/5xx responses).
- **Foreground Resume & Chrome Custom Tabs Auto-Dismiss (`ensureAppForegroundForOAuth`):** Auto-closes Chrome Custom Tabs after loopback redirect capture and waits until Android returns to `AppLifecycleState.resumed` before firing token exchange POSTs in both Google OAuth and ChatGPT SIWC.
- **Loopback-Only Android Network Security Config:** Added explicit system trust anchors inside `<base-config cleartextTrafficPermitted="false">` alongside the `127.0.0.1`-only loopback exception.
- **High-Contrast Error Banners:** Updated error boxes on `WelcomeAuthScreen` and `AuthScreen` to `#FFA8A8` on `#3B1A1D` (dark) and `#B91C1C` on `#FEF2F2` (light).

### Added (Native Android Google Sign-In Branding Support)
- Added `google_sign_in` (`6.3.0`), `GOOGLE_WEB_CLIENT_ID` `--dart-define`, and `SupabaseAuthRepository.signInWithGoogleIdToken` (`POST /auth/v1/token?grant_type=id_token`). When `GOOGLE_WEB_CLIENT_ID` is supplied at build time, Android/iOS opens the native Google account picker branded **`P&O Clinical Studio`** (zero `*.supabase.co` URL in browser), falling back smoothly to the resilient PKCE flow if unavailable.

### Redesigned (Natural Osteological Bones, Sculpted Tissue & Vendor-Neutral Naming)
- **Shared Medical Illustration Engine (`lib/shared/widgets/anatomical_bone_renderer.dart`):** Multi-stop cylindrical ivory gradients, soft ambient occlusion, periosteal highlight ridges, hyaline articular cartilage glows, and natural cubic-Bezier bones (pelvis with hollow obturator foramina, femoral head/neck/trochanters/condyles, patella, tibia/fibula, humerus/radius/ulna, foot skeleton, waisted vertebrae & sweeping ribs) inside sculpted soft-tissue contours.
- **Upgraded 2D Measurement Diagrams (`AnatomicalCircumferentialPainter`, `AnatomicalLongitudinalPainter`):** Replaced `ottobock_diagram_painter.dart` with `anatomical_diagram_painter.dart` using natural bones and sculpted organic limb/torso contours across all 5 P&O families.
- **Upgraded 3D Anatomy Studio (`ProceduralAnatomyMesh`, `Anatomy3dPainter`, `AnatomyStudioScreen`):** Added anisotropic elliptical muscle-belly cross-sections and articulated 3D bone skeletons (`bonesFor`) across all 8 models, plus a 3-way view selector (**`Tissue + Bones`**, **`Skeleton`**, **`Wireframe`**).
- **Vendor-Neutral Naming:** Removed all third-party company-name references from UI copy, filenames, classes, widget keys, comments, and tests (`0` hits in `lib/` and `test/`).
- **Verification:** `SECRET_HITS=0`, `169 files` formatted, `flutter analyze` zero issues, `SQL_REFERENCES_COUNT=112`, **`87 passed, 0 failed`**, Signed Cloud APK **`72.35 MB`** (`75,865,221` bytes, SHA-256 `fd21d7fa88015786fcf793999c54407faae1ef11032d6f6b269e59641a61709c`, cert SHA-256 `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86`).

## [1.3.0-beta.1] — 2026-12-26

### Added (First-Open Sign in with Google & Welcome Onboarding Gate)
- **Reusable `OAuthLoopbackServer` (`lib/core/services/oauth_loopback_server.dart`):** Shared ephemeral `http://127.0.0.1:<port>/auth/callback` HTTP listener powering both Supabase Google OAuth and OpenAI open-source SIWC (`SiwcLoopbackServer` delegates directly to it).
- **Supabase Google OAuth 2.0 + PKCE (`s256`):** Added `beginGoogleOAuth`, `completeGoogleOAuth`, `SupabaseOAuthPending`, RFC 7636 PKCE helpers, and Google `name` metadata fallback to `AuthRepository` / `SupabaseAuthRepository`. Zero Google client secrets or Supabase secret keys are stored in the repo or APK.
- **First-Open `/welcome` Sign-In & Onboarding Screen (`WelcomeAuthScreen`):** Cloud builds open directly to a MindOverMeter-styled onboarding screen featuring **`Continue with Google`** (with custom offline vector Google "G" badge), inline Email Sign-In / Create Account toggle, and **`Continue offline without account`** (persisted via `offlineGuestModeProvider`). Offline local-only builds continue directly to `/dashboard`.
- **Account Screen Integration (`AuthScreen`):** Added **`Continue with Google`** above email sign-in in **Settings → Account & Cloud Access**.
- **Tests:** Added `test/unit/google_oauth_test.dart` (4 tests) and `test/widget/welcome_auth_flow_test.dart` (390×844 phone gate & offline continue test).
- **Verification:** `SECRET_HITS=0`, `164 files` formatted, `flutter analyze` zero issues, `SQL_REFERENCES_COUNT=112`, **`80 passed, 0 failed`**, Signed Cloud APK **`71.58 MB`** (`75,059,765` bytes, SHA-256 `8e57d3cff277e063c51f0a1138c07305b42c4287f8ab6ed86e3040edc2ac0260`, cert SHA-256 `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86`).

## [1.2.0-beta.2] — 2026-12-26

### Fixed (Open-Source Sign in with ChatGPT / SIWC Dynamic Registration)
- **Removed fake/unowned custom redirect URI:** Removed the placeholder `org.poclinicalstudio.app://oauth/siwc-callback` intent filter and `defaultSiwcRedirectUri` in favor of OpenAI's official open-source dynamic registration flow requiring zero OpenAI form submission, zero custom domain, and zero pre-registered `client_id`.
- **Automatic `127.0.0.1` Loopback OAuth Listener (`SiwcLoopbackServer`):** Binds `http://127.0.0.1:<port>/auth/callback` (strictly `127.0.0.1`, never `localhost`), captures `code`, `state`, `client_id`, and error params automatically, serves a MindOverMeter-styled confirmation page, ignores unrelated paths (`/favicon.ico`), and closes immediately.
- **Loopback-Only Android Network Security Config:** Added `android/app/src/main/res/xml/network_security_config.xml` keeping cleartext disabled globally and allowing it solely for `127.0.0.1`.
- **Spec-Compliant Dynamic Registration (`SiwcAuthService`):** Sends `client_id=dynamic_agent_client`, persistent `ext_agent_host_id` (`urn:uuid:...`), `resource=https://api.openai.com/v1`, and `agent_name_hint=P&O Clinical Studio` on first-time sign-in; rejects token exchange without an issued `client_id`; persists issued `oaiapp_...` for returning sign-ins (omitting `agent_name_hint`) and refresh rotation; adds `Switch account / reset` preserving `ext_agent_host_id`.
- **Spec-Compliant Streaming Responses API (`SiwcChatGptAiGatewayService`):** Auto-discovers available model slugs from `GET /v1/models` (`visibility == "list"`), sends mandatory `store: false` and `stream: true` on `POST /v1/responses`, and parses SSE `response.output_text.delta` / `response.completed` / `response.failed` events cleanly.
- **Simplified Connect UX (`AiInterviewScreen`):** Removed manual Client ID dialog; added one-tap `"Continue with ChatGPT"` with cancellable waiting dialog and optional `"Paste callback URL instead"` fallback.
- **Security Hygiene:** Added `android/key.conf` to `.gitignore`.
- **Verification:** `SECRET_HITS=0`, `159 files` formatted, `flutter analyze` zero issues, `SQL_REFERENCES_COUNT=112`, **`75 passed, 0 failed`**, Signed Cloud APK **`71.49 MB`** (`74,961,461` bytes, SHA-256 `559e65e1892de71b802e0b74aa94b13751b5701273602552a07844af0ce29a41`, cert SHA-256 `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86`).

## [1.2.0-beta.1] — 2026-12-26

### Fixed & Redesigned (Longitudinal Diagram Bug, Inline Examination Dropdowns & MindOverMeter Theme)
- **Fixed Collapsed Longitudinal Diagram on Phones (`InteractiveMeasurementDiagrams`):** On `< 560dp` viewports the mobile `Column` previously left `SizedBox(height: 260)` without a width, collapsing `CustomPaint` to `0px` and stacking both legs, brackets, and labels on a single line. Added `width: double.infinity, height: 276` and `CrossAxisAlignment.stretch`, plus a regression assertion (`width >= 260`) on `390×844` phones.
- **MindOverMeter-Inspired UI Theme & Offline Typography:**
  - Bundled official SIL OFL **Uncut Sans** (`Regular`, `Medium`, `Semibold`, `Bold` + `OFL-LICENSE.txt`) in `assets/fonts/` — 100% offline, zero CDN fetches.
  - Updated `AppColors`, `AppTypography`, `AppTheme`, and `OttobockDiagramPainter` accents to the warm cream/deep forest light palette (`#F8F9F3`, `#205641`, `#172821`) and deep pine-slate/luminous mint dark palette (`#10201B`, `#182D26`, `#2BD9A8`, `#F4F7ED`) with cleaner `16px`/`12px` radii and balanced geometric hierarchy.
- **Inline Examination Dropdowns & Quick Actions (`ClinicalRecordSheetScreen`):**
  - Added `ExaminationDropdownOptions` covering all **General** (11 categories), **Prosthetic** (8 categories), and **Orthotic** (8 categories) dropdown presets.
  - Added collapsible `InlineExaminationCard` directly inside the main measurements workflow, plus sticky jump chip **`Examination`** and 1-tap **`Add examination`** / **`Add clinical history`** buttons right below the Ottobock diagrams.
  - Expanded inline **Clinical history** section (`Chief complaint`, `History of present illness`, `Past medical history`, `Previous prosthesis / orthosis`, `Patient goals`) and persisted both assessments and histories losslessly via `ClinicalDocsDao` (updating existing IDs cleanly with revision bumps).
- **Tests:** Added `width >= 260` phone diagram guard (`phone_responsive_overflow_test.dart`) and end-to-end inline Examination dropdown + Clinical History persistence test (`unified_record_flow_test.dart`).
- **Verification:** `SECRET_HITS=0`, `158 files` formatted, `flutter analyze` zero issues, `SQL_REFERENCES_COUNT=111`, **`74 passed, 0 failed`**, Signed Cloud APK **`71.35 MB`** (`74,813,653` bytes, SHA-256 `6682454820fa1ef96701dac14da3ed39173d7a5916cf587ad0b3fcabdb9de586`, cert SHA-256 `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86`).

## [1.1.0-beta.5] — 2026-12-26

### Signed Production Release (Upload Keystore + Supabase Cloud Connected)
- Built and verified the first **production-signed** Android Release APK using local gitignored `android/key.properties` (`alias: upload`, `CN=WAMIQ NAQVI, OU=MINDOVERMETER, O=SAYVI E-LABS PRIVATE LIMITED, L=MIRA ROAD, ST=THANE, C=IN`).
- Verified APK signature via `apksigner.bat verify --print-certs`: Cert SHA-256 `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86` (valid until May 13, 2054).
- Connected to live Supabase backend (`rpvyuwanaoicvgfwywlo`) via build-time `--dart-define` only (`0` secrets in source code).
- **Verification:** `SECRET_HITS=0`, `flutter analyze` zero issues, signed APK **`71.08 MB`** (`74,531,116` bytes, SHA-256 `91a985a4065116805276edd24c3ebd687f40dde458100e23f94f574498ba56c4`).

## [1.1.0-beta.4] — 2026-12-25

### Deployed & Hardened (Supabase Cloud Backend Live + Auth Clinic Bootstrap)
- Applied all schema, RLS, Storage, BYOK credential, and idempotent sync RPC migrations (`0001`–`0004`) to Supabase project `rpvyuwanaoicvgfwywlo` (`ap-northeast-2`, Postgres `17.12`).
  - Live counts verified: **41 tables** (all **41 RLS-enabled**, `0` disabled), **89 public policies**, **4 storage policies** (including `UPDATE` for upsert), **3 private buckets** (`clinical-photos`, `scans-3d`, `clinical-docs`), and **`on_auth_user_created`** trigger.
- Added [0004_security_hardening_and_auth_bootstrap.sql](backend/supabase/migrations/0004_security_hardening_and_auth_bootstrap.sql) locking down `SECURITY DEFINER` execute grants (`REVOKE ... FROM PUBLIC, anon`), optimizing `auth.uid()` to `(SELECT auth.uid())`, adding `UPDATE` Storage policy, adding auth user -> profile/clinic/membership bootstrap trigger, and adding 8 multi-tenant foreign-key/RLS indexes.
- Updated `SupabaseAuthRepository` to fetch the user's real clinic UUID & role from `/rest/v1/clinic_members` on sign-in/sign-up when `app_metadata.clinic_id` is absent.
- Built cloud-connected APK (`po-clinical-studio-v1.1.0-beta.4-cloud-release.apk`) passing only the public Supabase URL & modern `sb_publishable_...` key via `--dart-define` (zero keys committed to source code!).
- **Verification:** `SECRET_HITS=0`, `156 files` formatted, `flutter analyze` zero issues, `SQL_REFERENCES_COUNT=111`, **`73 passed, 0 failed`**, Cloud Release APK **`71.08 MB`** (SHA-256 `247c43cfe45fa6e3ac985f3635a99d6eb5dff432fe65476ef4b5d3a243fabbe4`).

## [1.1.0-beta.3] — 2026-12-25

### Added (Multi-Sheet Rough Clinic Diagram Notebook & 3D Active Ruler Highlight)
- **4-Sheet Rough Clinic Diagram Notebook (`ClinicalSketchDoc`, `ClinicalSketchpadWidget`):** Separate drawable paper pages inside every clinical record matching real clinic sketching — **`Circumference`**, **`Longitudinal`**, **`Sound side`**, and **`Free / socket`** — each preserving its own background outline template, strokes, undo/redo stacks, and live tab mark count badges, while staying 100% backward-compatible with legacy single-sheet JSON.
- **PDF Multi-Sheet Vector Export (`PdfReportService`):** Prints every non-empty sketch sheet with its title, background outline, vector strokes, length arrows, circumference rings, and ASCII-safe text labels.
- **3D Anatomy Active 1-Inch Ruler Highlight (`Anatomy3dPainter`):** Highlights the active `circumferencePlaneY` inch marker on the vertical `0"`–`12"` ruler in amber with a horizontal guide line.
- **Repaint Isolation (`ClinicalRecordSheetScreen`):** Wrapped `ClinicalSketchpadWidget` in `RepaintBoundary` and logged total mark count across all notebook sheets (`doc.totalMarkCount`).
- **Tests:** Added multi-sheet round-trip + legacy compatibility unit test (`anatomical_diagram_test.dart`), multi-sheet PDF vector export test (`pdf_report_service_test.dart`), and strict multi-sheet tab-switching + SQLite persistence widget test (`unified_record_flow_test.dart`).
- **Verification:** `0` secrets, `0` TODOs, `0` non-ASCII chars in PDF service, `156 files` formatted, `flutter analyze` zero issues, `SQL_REFERENCES_COUNT=111`, **`73 passed, 0 failed`**, Release APK **`71.08 MB`** (SHA-256 `ed58ceeffb9ae487f1542a593b6d610814276e4322a473c1e2722101d9236c88`).

## [1.1.0-beta.2] — 2026-12-25

### Fixed & Added (PDF Accuracy, Vector Clinic Sketch Export & One-Handed Clinic UX)
- **PDF Unit Conversion Bug Fix (`ReportsScreen`):** Converted `m.numericValue` from canonical `mm` to `m.displayUnit` (`in`/`cm`/`mm`) via `UnitConverter.convert` + `formatValue` before rendering PDF tables and charts (previously raw `mm` values could print beside `in`/`cm` headers!).
- **ASCII-Safe PDF Text:** Replaced Unicode em-dashes and bullets in `reports_screen.dart` with ASCII `-`/`|` (`PDF_NON_ASCII_HITS=0` in `pdf_report_service.dart`).
- **Printable Vector Clinic Sketch (`PdfReportService`):** Renders saved `clinical_sketch` documents (background limb/spine/foot outline + pen strokes + length arrows + circumference rings + `pw.Positioned` ASCII-safe text labels) right inside the printed PDF measurement sheet.
- **Bilateral Comparison Delta Column:** Added `Difference` (`|Right - Left|`) column to PDF `bilateralComparison` tables when both sides share units.
- **Ottobock Diagram Tap-to-Focus & Keyboard `Next` Flow (`InteractiveMeasurementDiagrams`):** Tapping directly on any vertical callout stem on the wireframe canvas focuses that station's pill input; pills use `TextInputAction.next` for smooth one-handed entry across `0"`–`6"`+ levels.
- **1-Tap P&O Sketch Stamps (`ClinicalSketchpadWidget`):** Added quick stamp chips (`MPT`, `Fib head`, `Distal`, `Pressure`, `Relief`, `Tender`) that place labelled pins with one tap without opening a typing dialog.
- **Unsaved-Changes Guard & Inline Revision History (`ClinicalRecordSheetScreen`):** Added `PopScope` + Back confirmation (`Keep editing` / `Discard` / `Save & leave`) when diagram values are dirty, and converted Recorded Measurements chips to `ActionChip`s opening the append-only `measurement_revisions` bottom sheet.
- **Notes-Style Home Sort Toggle (`DashboardScreen`):** Added `Recent` / `A-Z` toggle chip beside filter chips for quick alphabetical lookup across large patient lists.
- **Tests:** Added `test/widget/all_screens_phone_overflow_test.dart` (verifies all 5 tabs at `390×844` with zero overflow), PDF vector sketch + 1-inch profile chart test in `test/unit/pdf_report_service_test.dart`, and unsaved-guard + quick stamp test in `test/widget/unified_record_flow_test.dart`.
- **Verification:** `0` secrets, `0` TODOs, `0` non-ASCII chars in PDF service, `156 files` formatted, `flutter analyze` zero issues, `SQL_REFERENCES_COUNT=111`, **`72 passed, 0 failed`**, Release APK **`71.02 MB`** (SHA-256 `c5a5900897f13b06125ac1e3c92dac8c57dbdbc01960ab41b04b6ebc10716c62`).

## [1.1.0-beta.1] — 2026-12-25

### Added (Ottobock-Style Diagrams, Unified Single-Page Sheet & Notes-Style Home)
- **Apple Notes–Style Home Screen (`DashboardScreen`):** All past patient case records appear immediately on the Home Screen in responsive cards (1/2/3 columns) with instant search, 1-row filter chips (`All records`, `Prosthetics`, `Orthotics`, `Active`, `In fabrication`, `Awaiting fitting`, `Completed`), compact live stat pills, prominent **`New record`** button + FAB, and a phone-safe sync footer bar.
- **Unified Single-Page Clinical Record Sheet (`ClinicalRecordSheetScreen`):** New `/dashboard/records/new` and `/dashboard/records/:caseId` routes unite Patient registration + Device selection + Consents + Optional DOB/Height/Weight + Ottobock 1-inch Diagrams + Clinic Paper Sketchpad + Quick Notes + History & BYO ChatGPT (SIWC) + Photo strip + Fabrication/PDF links on **one long scrolling page** with sticky section jump chips and atomic offline saving.
  - Preserves all pre-existing untouched `Patient` & `Case` fields (`email`, `address`, `heightCm`, `weightKg`, `medicalHistory`, `designJson`, `referralInfo`, `priority`, `notes`, etc.) when updating existing records.
  - Displays a live **Recorded measurements summary strip** right below the diagrams.
- **Ottobock-Style Interactive Diagrams (`OttobockCircumferentialPainter`, `OttobockLongitudinalPainter`, `InteractiveMeasurementDiagrams`):**
  - Covers all **5 anatomical families**: Below Knee (BK), Above Knee (AK), Upper Limb (BE/AE), Lower Limb Orthotic (AFO/KAFO), and Spinal/Trunk (TLSO/LSO) — each with tailored ivory skeletal illustrations inside a curved translucent wireframe mesh.
  - **1-inch circumferential station levels** (default 7 levels, adjustable 4–12, switchable `1 in` / `2 cm` / `2.5 cm`, `in` / `cm` / `mm` lossless storage in `mm`), with **pixel-aligned rounded pill inputs directly beneath vertical callout stems** (horizontal scroll strip on phones so alignment never breaks).
  - **Bilateral Sound vs Affected longitudinal standing view** with crisp I-beam vertical dimension brackets, AP/ML calliper diameters, and **live auto-calculated deltas** (`Outer height Δ`, `Segment Δ`, proximal-to-distal taper / flare).
- **Clinic Paper Sketchpad (`ClinicalSketchpadWidget`):** Freehand rough-diagram paper canvas with 7 outline backgrounds, pen / length arrow / circumference ring / label pin / eraser, undo/redo/clear, `didUpdateWidget` doc syncing, and offline persistence into `anatomical_annotations` (`clinical_sketch`).
- **Upgraded 3D Anatomy Painter:** Contoured translucent wireframe shell, ivory bone cores, mesh ribs, and **vertical 1-inch ruler ticks (`0"`–`12"`)**.
- **Printable PDF 1-Inch Profile Chart (`PdfReportService`):** Sorts `Circ @` rows numerically first in `measurementSheet` and renders a clean vector horizontal station profile bar chart when 2+ stations are present.
- **Navigation wiring:** Added `Unified diagram sheet` button on `CaseDetailScreen`, `Diagram sheet` action on `MeasurementSessionScreen`, and quick-open icon button on `PatientProfileScreen` `_CasesTab`.

### Optimized & Verified
- Added **7 idempotent SQLite performance indexes** inside `AppDatabase.beforeOpen` (`idx_patients_name`, `idx_patients_number`, `idx_cases_patient_updated`, `idx_cases_status`, `idx_measurements_case_lat`, `idx_audit_entity_time`, `idx_sync_ops_state_time`).
- Reused `Paint` allocations inside painter hot loops and wrapped `CustomPaint` canvases in `RepaintBoundary`.
- Fixed narrow phone (`390×844`) layout overflows across `_NoteRecordCard`, `_SyncFooterCard`, `InteractiveMeasurementDiagrams`, and `ClinicalRecordSheetScreen`.
- Added unit & widget tests: `anatomical_diagram_test.dart` (4 tests incl. left/right `screenXFraction` symmetry), `performance_indexes_test.dart`, `phone_responsive_overflow_test.dart`, and `unified_record_flow_test.dart` (incl. full data-preservation regression test).
- Verification: `0` secrets found, `155 files` formatted, `flutter analyze` zero issues, `SQL_REFERENCES_COUNT=111`, **`69 passed, 0 failed`**, Release APK **`70.83 MB`** (SHA-256 `599d26381b04670bb4a64e34c4184d9330784b34502acd89f14de45a46791749`).

## [1.0.0-rc.2] — 2026-12-25

### Changed (Bring Your Own ChatGPT — Sign in with ChatGPT / SIWC Token Sharing)
- Replaced the native/platform-hosted OpenAI API key serving model with **Bring Your Own ChatGPT** via OpenAI **Sign in with ChatGPT (SIWC)** OAuth 2.0 Authorization Code + PKCE (`S256`) using `chatgpt.tokens.use.direct` token sharing.
- Added `url_launcher` (`^6.3.3`) for system-browser sign-in (Chrome Custom Tabs / iOS system browser — never embedded WebView) and Android App Link callback intent filter (`org.poclinicalstudio.app://oauth/siwc-callback`).
- Added `SiwcAuthService` (`lib/features/ai_assistant/data/siwc_auth_service.dart`) targeting official `https://auth.openai.com` OIDC endpoints with RFC 7636 `S256` PKCE, CSRF `state` & `nonce` validation, rotating 30-day refresh tokens, and encrypted `FlutterSecureStorage` persistence.
- Added `SiwcChatGptAiGatewayService` (`lib/features/ai_assistant/data/siwc_ai_gateway_service.dart`) calling OpenAI's Responses API (`POST https://api.openai.com/v1/responses`) with strict clinical safety instructions, zero platform OpenAI keys, and safe `offline_pending` fallback.
- Extended `EnvironmentConfig` (`SIWC_CLIENT_ID`, `SIWC_REDIRECT_URI`, `SIWC_MODEL`), updated `AiInterviewScreen` with `"Continue with ChatGPT"` SIWC card, updated `SettingsScreen` AI provider status, marked `backend/supabase/functions/ai-gateway/index.ts` as optional self-hosted proxy, and updated `AI_INTEGRATION.md`, `SECURITY.md`, `README.md`, `DEVELOPMENT_STATUS.md`, and `RELEASE_NOTES.md`.
- Added `test/unit/siwc_ai_test.dart` (3 tests: RFC 7636 PKCE vector, CSRF mismatch, code exchange + refresh rotation + `/v1/responses` + disconnect) and updated `test/widget/ai_interview_flow_test.dart`.
- Final verification: `0` secrets found, `146 files` formatted, `flutter analyze` zero issues, `SQL_REFERENCES_COUNT=111`, **`61 passed, 0 failed`**, Release APK **`70.31 MB`** (SHA-256 `5889d286cf97b4a7af2d19b517710780aebac5063f667dda21253dffa911fa29`).

## [1.0.0-rc.1] — 2026-12-25

### Release Candidate (Phase 13 — Hardening, Security Audit & Final APK)
- Verified zero hardcoded API keys, service-role keys, or credentials across `lib/` and `android/`.
- Upgraded `file_picker` (`^13.6.3`) and `flutter_secure_storage` (`^11.2.0`) for Flutter `3.50.4` Built-in Kotlin compatibility (removing discontinued `flutter_secure_storage_macos` and `js` packages).
- Added JDK 17 workaround in `android/build.gradle.kts` skipping third-party `lintVitalAnalyzeRelease` tasks affected by AGP `CommentDetector`'s `List.removeLast()` bug.
- Updated `SECURITY.md`, `README.md`, `DEVELOPMENT_STATUS.md`, and added `RELEASE_NOTES.md` with full deployment checklist for Supabase, OpenAI Edge Function gateway, and production Android signing.
- Built and verified final release APK: `po-clinical-studio-v1.0.0-rc.1-release.apk` (**70.22 MB**, SHA-256 `b927a7301b94ca5fdb0749ec29ccce1441c44a675df700ce15de13f2f14fc001`).
- Final verification: `143 files (0 changed)` formatted, `flutter analyze` zero issues, `SQL_REFERENCES_COUNT=111`, **`58 passed, 0 failed`**.

## [0.12.0-alpha] — 2026-12-25

### Added (Phase 12 — Offline PDF Report Generation)
- Added `DocumentsDao` (`lib/database/daos/documents_dao.dart`) registered in `AppDatabase` (`documents`, `audit_logs`, `sync_operations`).
- Implemented pure offline `PdfReportService` (`lib/features/reports/data/pdf_report_service.dart`) generating valid printable A4 PDFs (`%PDF-`) for all **13 required templates**: Patient registration, Clinical history, Orthotic assessment, Prosthetic assessment, Measurement sheet, Bilateral comparison, Anatomical landmark documentation, Photo report (with embedded local image bytes), Casting report, Fabrication instructions, Trial fitting, Delivery report, and Complete case report (selectable sections).
- Every PDF includes clinic branding header, patient/job metadata, explicit units, formatted tables, page numbering (`Page X of Y`), signature blocks, and ASCII-safe glyph rendering across offline Helvetica fonts.
- Built `ReportsScreen` (`/cases/:caseId/reports`) persisting generated PDFs locally with SHA-256 checksums and export/share via `Printing.sharePdf`; wired `"Reports / PDF"` button on `CaseDetailScreen`.
- Added `test/unit/pdf_report_service_test.dart` (2 tests verifying all 13 `%PDF-` templates + `DocumentsDao`) and `test/widget/reports_flow_test.dart` (1 end-to-end widget test).

## [0.11.0-alpha] — 2026-12-25

### Added (Phase 11 — Fabrication & Fitting Lifecycle)
- Added `file_picker` (`11.0.3`), `pdf` (`3.14.0`), and `printing` (`6.0.0`) dependencies cleanly.
- Added `FabricationDao` (`lib/database/daos/fabrication_dao.dart`) registered in `AppDatabase` covering all **7 workflow tables**: `casting_records`, `scan_records` (STL/OBJ metadata + SHA-256), `design_records` (auto-incrementing `designVersion`), `fabrication_records` (quality checklist), `fitting_records` (comfort 1–10 + clinician approval), `delivery_records`, and `follow_ups` — preserving every historical stage record append-only.
- Built 6-tab `FabricationWorkspaceScreen` (`/cases/:caseId/fabrication`), wired `"Fabrication & fitting"` button on `CaseDetailScreen`, and updated `PatientProfileScreen` tab copy.
- Added `test/unit/fabrication_repository_test.dart` (1 comprehensive lifecycle test) and `test/widget/fabrication_flow_test.dart` (1 end-to-end widget test).

## [0.10.0-alpha] — 2026-12-25

### Added (Phase 10 — AI Voice Clinical Interview Assistant)
- Implemented Supabase Edge Function AI gateway (`backend/supabase/functions/ai-gateway/index.ts`) keeping permanent OpenAI API keys strictly server-side (Shared Pool or clinic BYOK), enforcing JWT auth, clinic membership, credit wallet checks, strict clinical safety system prompt, and separate modality cost accounting (`ai_usage` + `ai_transactions`).
- Added `AiDao` (`lib/database/daos/ai_dao.dart`) registered in `AppDatabase` covering `ai_sessions`, `ai_transcripts`, `ai_extractions`, `ai_wallets`, `ai_transactions`, `ai_usage`, and clinician-gated promotion into `clinical_histories`.
- Built `lib/features/ai_assistant/` with 4 interview modes (`patient`, `caregiver`, `clinician_dictation`, `combined`), English/Hindi/Marathi language architecture, configurable `DRAFT` device-specific protocols (`AFO`, `KAFO`, `BK`, `AK`, `CROW`, general prosthetic/orthotic), `SupabaseAiGatewayService`, and safe `OfflinePendingAiService` (never fabricates dummy clinical data).
- Built `AiInterviewScreen` (`/cases/:caseId/ai-interview`) with separate `ai_processing` consent warning, animated waveform indicator, Pause/Resume/Stop/Cancel controls, live editable transcript, credit balance chip, and mandatory **`AI-GENERATED — PENDING CLINICIAN REVIEW`** approval gate that never modifies measurements.
- Added synthetic-only `test/unit/ai_assistant_test.dart` (3 tests) and `test/widget/ai_interview_flow_test.dart` (1 end-to-end widget test).

## [0.9.0-alpha] — 2026-12-25

### Added (Phase 9 — Offline Synchronization Engine)
- Upgraded `SyncRepository` with typed `PushOperationResult` (`applied`, `duplicate`, `conflict`, `failed`), `PullBatch`, and checksummed media uploads, plus concrete `SupabaseSyncRepository` using Dio against `/rest/v1/rpc/sync_apply_operation` and private Storage buckets.
- Upgraded `SyncQueue` with reactive `watchAllOperations()`, `markSynced`, `markFailed` (retry tracking), `markConflict` (preserving both versions), audited `resolveConflictKeepLocal`/`resolveConflictAcceptRemote`, `retryFailedOperations()`, `sync_metadata` cursor helpers, and media upload retention until verified.
- Upgraded `ConflictResolver` with `computeFieldDiffs(...)` preventing silent overwrites of clinical data.
- Upgraded `SyncEngine` to execute the full 9-step Part 17.5 lifecycle and added automatic foreground resume sync (`AppLifecycleListener`) in `PoClinicalStudioApp`.
- Built `SyncCenterScreen` (`/settings/sync`) with queue state filters, retry failed, manual sync, and interactive side-by-side Conflict Resolution dialog; linked from `DashboardScreen` and `SettingsScreen`.
- Added `test/unit/sync_engine_integration_test.dart` (3 tests) and `test/widget/sync_center_flow_test.dart` (1 end-to-end widget test).

## [0.8.0-alpha] — 2026-12-25

### Added (Phase 8 — Cloud Backend, RLS, Storage & Authentication)
- Added `backend/supabase/migrations/0002_rls_and_storage.sql`: clinic-scoped Row Level Security helper functions and RBAC policies across all **39 normalized tables** and **8 roles** (including student approval restrictions on clinical histories/prescriptions/fittings, technician fabrication access, read-only enforcement, append-only `audit_logs` and `measurement_revisions`), plus 3 private Storage buckets (`clinical-photos`, `scans-3d`, `clinical-docs`).
- Added `backend/supabase/migrations/0003_ai_byok_and_sync_rpc.sql`: server-only `clinic_ai_credentials` (0 client RLS policies) for clinic BYOK OpenAI keys and idempotent `sync_apply_operation(...)` PostgreSQL RPC with optimistic revision conflict detection.
- Added `backend/supabase/tests/rls_verification.sql` and complete deployment instructions in `backend/supabase/README.md`.
- Added `AuthException` (`lib/core/errors/app_exception.dart`) and modular `lib/features/authentication/` (`AuthSession`, `AuthRepository`, `SupabaseAuthRepository` using GoTrue REST + `FlutterSecureStorage`, `LocalOfflineAuthRepository` fallback, `authSessionProvider`, and `AuthScreen` at `/settings/account`).
- Wired `"Account & Cloud Access"` card in `SettingsScreen`.
- Added `test/unit/auth_repository_test.dart` (2 tests) and `test/widget/auth_flow_test.dart` (1 end-to-end widget test).

## [0.7.0-alpha] — 2026-12-25

### Added (Phase 7 — Interactive 3D Anatomy Studio)
- Implemented `AnatomyViewerEngine` abstraction and `Procedural3dAnatomyEngine` (`lib/features/anatomy/domain/anatomy_models.dart`, `data/procedural_anatomy_mesh.dart`, `presentation/anatomy_3d_painter.dart`) delivering 100% original CC0 parametric 3D perspective rendering across all **8 required anatomical models** (`full_body`, `upper_limb`, `lower_limb`, `foot`, `hand`, `spine`, `pelvis`, `paediatric`) offline with zero WebView overhead.
- Documented the Phase 7 3D rendering selection and future Filament/`thermion_flutter` upgrade path in `ARCHITECTURE.md` Section 5.
- Seeded standardized CC0 anatomical landmarks (`anatomical_landmarks_seed.dart`) linked directly to starter measurement template `landmarkCode`s (`MPT`, `FIB_HEAD`, `ISCH_TUB`, `FEM_COND_ML`, `CALF_MAX`, `DIST_RES_LIMB`, `MED_MAL`, `ANKLE_JT`, `ACROMION`, `LAT_EPIC`, `PROX_THIGH`, etc.).
- Added `AnatomyDao` (`lib/database/daos/anatomy_dao.dart`) registered in `AppDatabase`, `AnatomyRepository`, and Riverpod providers supporting custom model-local `(x, y, z)` landmarks (create/rename/soft-delete), connected 3D line/path annotations, and circumferential measurement plane visualization with explicit manual-measurement authority disclaimer.
- Built `AnatomyStudioScreen` (`/cases/:caseId/anatomy?landmark=...&model=...`) with camera presets (`Anterior`, `Posterior`, `Medial`, `Lateral`, `Reset`), side isolation, zoom/pan/rotate gestures, landmark toggle, and circumferential plane slider.
- Wired `"3D Anatomy"` button on `CaseDetailScreen` and `"View <CODE> in 3D"` landmark jump chips on `MeasurementSessionScreen`.
- Added `test/unit/anatomy_repository_test.dart` (3 tests) and `test/widget/anatomy_flow_test.dart` (1 end-to-end widget test).

## [0.6.0-alpha] — 2026-12-25

### Added (Phase 6 — Photography & Vector Annotation)
- Added `image_picker` and `crypto` dependencies plus optional Android `CAMERA` permission (`AndroidManifest.xml`).
- Added `MediaDao` (`lib/database/daos/media_dao.dart`) registered in `AppDatabase`, `LocalPhotoStorageService` (immutable original files + SHA-256 checksums), `MediaRepository`, and Riverpod providers.
- Implemented normalized `[0, 1]` vector annotation models (`PhotoCategory`, all 11 `AnnotationTool`s: pencil, eraser, arrow, line, circle, rectangle, text label, measurement line, 3-point angle marker, anatomical point, highlight) with immutable undo/redo history and separate JSON persistence in `photo_annotations`.
- Built `PhotoAnnotationPainter` (`CustomPainter`), `PhotoGalleryScreen` (`/cases/:caseId/photos`) with photography consent warning banner, rear/front camera & gallery import, category filters, and archive confirmation, and `PhotoAnnotationScreen` (`/cases/:caseId/photos/:photoId/annotate`).
- Wired `CaseDetailScreen` ("Photos" button) and Dashboard ("Capture photograph" quick action).
- Added `test/unit/media_repository_test.dart` (3 tests) and `test/widget/media_flow_test.dart` (1 end-to-end widget test).

## [0.5.0-alpha] — 2026-12-25

### Added (Phase 5 — Clinical Assessment & Documentation)
- Added domain models (`lib/features/clinical_assessment/domain/clinical_doc_models.dart`) covering all 14 general examination fields, 10 orthotic assessment fields, 12 prosthetic assessment fields, 9 clinical history fields, plus visit and revisioned note input types.
- Added `ClinicalDocsDao` (`lib/database/daos/clinical_docs_dao.dart`) registered in `AppDatabase`, plus `ClinicalDocsRepository` and Riverpod providers with atomic offline persistence, audit logging, and sync queue entries.
- Built `ClinicalWorkspaceScreen` (`/cases/:caseId/clinical`) with 4 tabs: `History`, `Examination` (with docked `Draft`/`Reviewed` + `Save assessment` bar), `Notes` (dedicated `_NoteDialog` and revision history bottom sheet), and `Visits` (dedicated `_VisitDialog`).
- Wired `CaseDetailScreen` ("Clinical docs" button) and Dashboard ("Record clinical history" quick action).
- Added `test/unit/clinical_docs_repository_test.dart` (3 tests) and `test/widget/clinical_docs_flow_test.dart` (1 end-to-end widget test).

## [0.4.0-alpha] — 2026-12-25

### Added (Phase 4 — Measurement Engine & Versioned Templates)
- Added all 14 `MeasurementType`, 8 `MeasurementMethod`, and `TemplateReviewStatus` enums to `lib/core/constants/clinical_constants.dart`.
- Added lossless `UnitConverter` (`lib/core/utilities/unit_converter.dart`) supporting `cm ↔ mm ↔ in`, `deg`, and qualitative text without silent clinical rounding.
- Seeded all **25 starter measurement templates** (`lib/features/templates/data/starter_templates_seed.dart` — 7 prosthetic, 18 orthotic), every one explicitly labelled **`DRAFT`** as configurable example structures pending qualified P&O clinician review.
- Added `MeasurementsDao` (`lib/database/daos/measurements_dao.dart`), `MeasurementRepository` / `DriftMeasurementRepository`, and Riverpod providers supporting immutable template versioning, canonical unit storage, independent Right/Left bilateral entries (never auto-copied), and append-only `measurement_revisions`.
- Built `TemplatesScreen` (searchable/filterable library with `DRAFT` governance banner), `TemplateBuilderScreen` (create custom `DRAFT` templates, add/reorder/remove fields, publish immutable revisions, archive), and `MeasurementSessionScreen` (3-step guided setup → single-field entry with live canonical readout & soft range warnings → summary, bilateral comparison table, and revision history bottom sheet).
- Wired routes (`/templates/new`, `/templates/:templateId`, `/cases/:caseId/measurements`), `CaseDetailScreen` Measurements button, and Dashboard quick action.
- Added `test/unit/unit_converter_test.dart` (3 tests), `test/unit/measurements_repository_test.dart` (3 tests), and `test/widget/measurement_flow_test.dart` (1 end-to-end widget test).

## [0.3.0-alpha] — 2026-12-25

### Added (Phase 3 — Cases & Device Classification Library)
- Added `AnatomicalRegion` and `CasePriority` enums to `lib/core/constants/clinical_constants.dart`.
- Seeded the complete Part 7 configurable P&O device catalog (`lib/features/cases/data/device_library_seed.dart`) idempotently: **11 categories** and **91 devices** (10 upper-limb & 9 lower-limb prosthetics; 16 foot/ankle, 9 knee, 6 KAFO, 6 HKAFO/Hip, 13 spinal, 4 shoulder, 4 elbow, 12 wrist/hand, and 2 cranial orthotics), each with structured JSON design attribute schemas.
- Added `CasesDao` (`lib/database/daos/cases_dao.dart`), `CaseRepository` / `DriftCaseRepository`, and Riverpod providers supporting non-reusable `PO-YYYY-NNNNNN-NN` job numbers, immutable device snapshots (`deviceNameSnapshot`), dynamic design JSON attributes, append-only 12-stage status history (`audit_logs`), custom category/device management, and search/filter/sort.
- Built `CasesScreen`, `CaseFormScreen` (dynamic design attribute selectors + docked Save/Cancel bar), `CaseDetailScreen` (12-stage lifecycle progress + status transition dialog + append-only history), and `DeviceLibraryScreen` (browse, add custom category/device, toggle active status).
- Wired deep routes (`/cases/new`, `/cases/devices`, `/cases/:caseId`, `/cases/:caseId/edit`), Patient Profile `_CasesTab` links, and Dashboard links.
- Added `test/unit/cases_repository_test.dart` (4 tests) and `test/widget/case_flow_test.dart` (1 end-to-end widget test).

## [0.2.0-alpha] — 2026-12-25

### Added (Phase 2 — Patient Management)
- Pure `AgeCalculator` helper (`lib/core/utilities/age_calculator.dart`) for completed years, infant months, `< 1 mo` newborn labels, leap-year safety, and BMI calculation.
- Clinical enums (`ConsentType`, `PatientSex`, `DominantHand`) in `lib/core/constants/clinical_constants.dart`.
- Offline-first `PatientsDao` (`lib/database/daos/patients_dao.dart`) with default local workspace seeding (FK-safe prior to Phase 8 auth), sequential `PO-YYYY-NNNNNN` generation (including archived records so IDs are never reused), atomic transactions for patient + 3 granular consents + `audit_logs` + `sync_operations`, optimistic revision bumps with field-level diff audit logs, soft-delete archiving, and reactive search/filter/sort queries (matching name, patient ID, phone, alt phone, and linked case `jobNumber`).
- Backend-agnostic `PatientRepository` interface and `DriftPatientRepository` (`lib/features/patients/data/patient_repository.dart`) plus Riverpod providers (`patient_providers.dart`).
- Complete Patients UI:
  - `PatientsScreen`: live count badge, search bar, 5 filter chips (`All`, `Active cases`, `Incomplete`, `Allergies`, `No data consent`), 4 sort modes, responsive phone/tablet grid, and empty states.
  - `PatientFormScreen`: create & edit workflows supporting incomplete registration (only full name required), live `PO-YYYY-NNNNNN` preview (immutable on edit), DOB picker with live age badge, 4 clinical sections, 3 separate consent switches (`data_processing`, `photography`, `ai_processing`), and docked `Cancel` / `Save` action bar.
  - `PatientProfileScreen`: summary header with allergy alert strip, consent badges, edit & archive confirmation, and scrollable `TabBar` across all 9 required sections (`Overview`, `Clinical Cases`, `Measurements`, `Clinical History`, `Photographs`, `Documents`, `Fabrication`, `Follow-up`, `Activity Log`).
- Deep routes under `/patients` (`/patients/new`, `/patients/:patientId`, `/patients/:patientId/edit`) and direct Dashboard quick-action/search/recent-patient links.
- Unit tests (`age_calculator_test.dart`, `patients_repository_test.dart`) and end-to-end widget flow test (`patient_flow_test.dart`).

### Fixed
- Added `OrderingTerm.desc(t.rowId)` tie-breaker to `PatientsDao.watchPatientAuditLogs` so same-second create/update events display newest-first.
- Added one-shot `getPatientById()` and `getPatientConsents()` queries to avoid stream subscription overhead when loading the edit form.
- Cleared previous floating `SnackBar` before saving/navigating in `PatientFormScreen`.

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
