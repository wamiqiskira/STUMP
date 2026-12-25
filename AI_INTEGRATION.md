# AI Integration Specification — P&O Clinical Studio

## 1. Primary Architecture: Bring Your Own ChatGPT — Sign in with ChatGPT (SIWC)

P&O Clinical Studio does **not** serve clinical history through a platform-owned native OpenAI API key. Instead, clinicians authenticate with their own ChatGPT Plus/Pro account via **OpenAI Sign in with ChatGPT (SIWC)** OAuth 2.0 + PKCE (`S256`) for token sharing ([Quickstart](https://developers.openai.com/siwc/quickstart)):

```text
Flutter App (Chrome Custom Tabs / iOS System Browser — NO embedded WebView)
   │  OAuth 2.0 Authorization Code + PKCE (S256)
   ▼
https://auth.openai.com/api/accounts/authorize
   │  (Scopes: openid profile email offline_access resource.invoke chatgpt.tokens.use.direct)
   ▼
https://auth.openai.com/api/accounts/oauth/token  (code_verifier exchange)
   │  Access token (1h) + rotating Refresh token (30d)
   │  Stored encrypted in OS Keystore / Keychain (FlutterSecureStorage)
   ▼
POST https://api.openai.com/v1/responses  (Bearer <clinician_siwc_access_token>)
   │  Strict clinical safety instructions -> JSON draft (`ai_generated`)
   ▼
Mandatory Clinician Review & Approval Gate -> promotes to `clinical_histories`
```

### Official OpenID Connect Endpoints
- **Discovery:** `https://auth.openai.com/.well-known/openid-configuration`
- **Issuer:** `https://auth.openai.com`
- **Authorization:** `https://auth.openai.com/api/accounts/authorize`
- **Token:** `https://auth.openai.com/api/accounts/oauth/token`
- **JWKS:** `https://auth.openai.com/.well-known/jwks.json`

### Zero Secrets in the APK
- No OpenAI API key or OAuth `client_secret` is ever embedded in the app.
- Only the **public** registered OpenAI SIWC Client ID (`oaiapp_...`) and redirect URI (`org.poclinicalstudio.app://oauth/siwc-callback`) are configured via `--dart-define` (or entered in the SIWC prompt).
- Token sharing never grants P&O Clinical Studio access to a user's personal ChatGPT chat history.

## 2. Optional Self-Hosted Backend Proxy
An optional Supabase Edge Function (`backend/supabase/functions/ai-gateway/index.ts`) remains available strictly for clinics that choose to self-host a centralized OpenAI API key proxy instead of SIWC token sharing. It is **not** used by default.

## 3. Supported Modes, Languages & Offline Resilience
- **Modes:** Patient interview, caregiver interview, clinician dictation, combined interview.
- **Languages:** English (`en`), Hindi (`hi`), and extensible architecture for Marathi (`mr`).
- **Offline fallback:** When disconnected or before ChatGPT sign-in, transcripts remain safely stored locally as `isPendingUpload = true` and `providerMode = 'offline_pending'`. **Zero dummy or fabricated clinical responses are ever generated.**

## 4. Mandatory Clinical Safety Rules
The AI assistant **MUST NEVER**:
- Invent symptoms, dates, clinical findings, or diagnoses.
- Fill missing medical fields with assumptions (unknown fields remain explicitly empty/missing).
- Modify recorded numerical measurements.
- Autonomously approve clinical documentation or prescribe a device.
- Replace qualified clinician judgment.

Every generated extraction is stored in `ai_extractions` with `label = 'ai_generated'` and requires explicit clinician review & approval before promoting into `clinical_histories`.

## 5. Privacy & Data Minimization
- Separate `ai_processing` consent is tracked in `patient_consents` independent of general registration consent.
- Transmit minimum necessary clinical context (exclude direct contact identifiers).
- Automated tests use synthetic patient profiles only.
