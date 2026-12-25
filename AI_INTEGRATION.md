# AI Integration Specification — P&O Clinical Studio

## 1. Primary Architecture: Open-Source Sign in with ChatGPT (SIWC) Dynamic Registration

P&O Clinical Studio does **not** serve clinical history through a platform-owned native OpenAI API key, does **not** require a developer portal form submission, and does **not** require owning a custom domain for redirects.

Instead, it implements OpenAI's official **open-source / locally hosted Sign in with ChatGPT (SIWC)** OAuth 2.0 + PKCE (`S256`) dynamic registration flow ([Quickstart](https://developers.openai.com/siwc/quickstart)):

```text
Flutter App (ephemeral local loopback listener: http://127.0.0.1:<port>/auth/callback)
   │  First-time sign-in:
   │    client_id=dynamic_agent_client
   │    ext_agent_host_id=urn:uuid:<persisted-per-install>
   │    agent_name_hint=P&O Clinical Studio
   │    resource=https://api.openai.com/v1
   │    code_challenge_method=S256
   │  Returning sign-in:
   │    client_id=<issued oaiapp_...> (agent_name_hint omitted)
   ▼
https://auth.openai.com/api/accounts/authorize  (System browser / Chrome Custom Tabs)
   │  Scopes: openid profile email offline_access resource.invoke chatgpt.tokens.use.direct
   ▼
http://127.0.0.1:<port>/auth/callback?code=...&state=...&client_id=oaiapp_...
   │  (Loopback server captures params automatically & closes immediately)
   ▼
https://auth.openai.com/api/accounts/oauth/token  (code_verifier + issued client_id + resource)
   │  Access token (1h) + rotating Refresh token (30d)
   │  Stored encrypted in OS Keystore / Keychain (FlutterSecureStorage)
   ▼
GET  https://api.openai.com/v1/models      (auto-discovers visibility=="list" slug)
POST https://api.openai.com/v1/responses   (Bearer token, store: false, stream: true)
   │  SSE stream (`response.output_text.delta` / `response.completed`) -> `ai_generated` draft
   ▼
Mandatory Clinician Review & Approval Gate -> promotes to `clinical_histories`
```

### Official OpenID Connect Endpoints
- **Discovery:** `https://auth.openai.com/.well-known/openid-configuration`
- **Issuer:** `https://auth.openai.com`
- **Authorization:** `https://auth.openai.com/api/accounts/authorize`
- **Token:** `https://auth.openai.com/api/accounts/oauth/token`
- **JWKS:** `https://auth.openai.com/.well-known/jwks.json`
- **Resource indicator:** `https://api.openai.com/v1`

### Zero Secrets, Zero Form Submission, Zero Custom Domain
- No OpenAI API key, OAuth `client_secret`, or pre-registered `client_id` is embedded in the APK.
- First-time sign-in binds `http://127.0.0.1:<port>/auth/callback` (strictly `127.0.0.1`, never `localhost`).
- Android `network_security_config.xml` keeps cleartext traffic disabled globally and permits it **only** for `127.0.0.1` so the local loopback redirect works safely.
- A persistent installation `ext_agent_host_id` (`urn:uuid:...`) is generated once in `FlutterSecureStorage` and preserved across restarts, disconnects, and account switches.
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
