# P&O Clinical Studio — `v1.0.0-rc.2` Release Notes

**Open-source (GNU AGPL-3.0), offline-first Prosthetics & Orthotics clinical workstation.**
Includes all **14 phases (Phases 0–13)** plus **Bring Your Own ChatGPT — Sign in with ChatGPT (SIWC)** OAuth 2.0 + PKCE token sharing (no native/platform OpenAI API key serving clinical history).

## Download & Integrity
- **APK:** `po-clinical-studio-v1.0.0-rc.2-release.apk`
- **Size:** `70.31 MB` (`73,727,536` bytes)
- **SHA-256:** `5889d286cf97b4a7af2d19b517710780aebac5063f667dda21253dffa911fa29`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Build Mode:** Default offline-first build (zero embedded API keys or client secrets).

## What Changed in `v1.0.0-rc.2`
- **Bring Your Own ChatGPT (SIWC) Token Sharing:** Clinicians tap **"Continue with ChatGPT"** inside the AI Clinical Interview screen to authorize via Chrome Custom Tabs / system browser using OpenAI's official OIDC + PKCE (`S256`) flow ([Quickstart](https://developers.openai.com/siwc/quickstart)).
  - Endpoints: `https://auth.openai.com/api/accounts/authorize` & `https://auth.openai.com/api/accounts/oauth/token`
  - Scopes: `openid profile email offline_access resource.invoke chatgpt.tokens.use.direct`
  - Inference: `POST https://api.openai.com/v1/responses` using the clinician's own access token (rotating 30-day refresh tokens encrypted in `FlutterSecureStorage`).
  - Privacy: P&O Clinical Studio never accesses personal ChatGPT chat histories, embeds zero native OpenAI keys, and enforces the mandatory **`AI-GENERATED — PENDING CLINICIAN REVIEW`** approval gate.
  - Offline safety: Without ChatGPT sign-in or internet, transcripts stay safely saved locally as `offline_pending` with zero fabricated answers.
- Optional self-hosted backend Edge Function (`backend/supabase/functions/ai-gateway/index.ts`) remains documented strictly as an opt-in alternative for clinics preferring a centralized proxy.

## Verification Summary
- **Secret Audit (`lib/` & `android/`):** PASS (`0` hardcoded secrets)
- **Formatting:** PASS (`146 files`)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Foreign Keys (`SQL_REFERENCES_COUNT`):** PASS (`111`)
- **Automated Tests:** PASS (**`61 passed, 0 failed`**, including RFC 7636 PKCE vector, CSRF state check, rotating refresh token, `/v1/responses` extraction, and offline fallback)
- **Release APK Build:** PASS (`70.31 MB`)

## External Setup Steps
1. **Sign in with ChatGPT (SIWC) Client ID:** Register your app at OpenAI's Developer Portal to obtain a public `oaiapp_...` Client ID with redirect URI `org.poclinicalstudio.app://oauth/siwc-callback` (and enable `chatgpt.tokens.use.direct` token sharing if eligible). Enter the Client ID in-app or compile with:
   ```bash
   flutter build apk --release --dart-define=SIWC_CLIENT_ID="oaiapp_..."
   ```
2. **Optional Cloud Sync (Supabase):** Create a Supabase project, run `supabase db push` (`0001`–`0003` migrations), verify with `backend/supabase/tests/rls_verification.sql`, and rebuild with `--dart-define=SUPABASE_URL=...` & `--dart-define=SUPABASE_ANON_KEY=...`.
3. **Production Android Signing:** Configure your own upload keystore before Play Store or clinic-wide distribution.
4. **Clinician Review:** All 25 starter measurement templates and AI interview protocols remain marked **`DRAFT`** until reviewed and approved by a qualified P&O professional.
