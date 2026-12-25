# AI Integration Specification — P&O Clinical Studio

## 1. Architecture: Secure Backend AI Gateway

The mobile APK **never** contains a permanent OpenAI API key.

```text
Flutter App (Voice / Text)
   │  (Authenticated Supabase JWT)
   ▼
Supabase Edge Function — AI Gateway
   ├── Verifies auth & clinic RBAC
   ├── Verifies credit wallet / BYOK credential
   ├── Applies rate limiting & session expiry
   ├── Issues short-lived ephemeral token (realtime) or proxies request
   ├── Records modality usage & calculates exact cost
   ▼
OpenAI API (Transcription / Realtime / Structured Extraction)
```

## 2. Dual Access Models

1. **Shared AI Pool:** Platform-managed OpenAI key; authenticated users spend application credits from `ai_wallets` (configurable monthly allocations, e.g., Student: 100, Professional: 500, Clinic: 2,000).
2. **Bring Your Own Key (BYOK):** Clinics securely connect their own OpenAI key stored encrypted on the backend server. Keys are never returned to client devices.

## 3. Credit vs Provider Cost Accounting

Application credits are decoupled from raw OpenAI tokens. `ai_usage` records billable usage per modality:
- Input tokens
- Output tokens
- Audio processing duration
- Realtime session duration
- Speech transcription duration

## 4. Supported Modes & Languages

- **Modes:** Patient interview, caregiver interview, clinician dictation, combined interview.
- **Languages:** English and Hindi initially, with extensible localization architecture supporting Marathi and additional regional languages.
- **Offline resilience:** If connectivity drops mid-interview, transcript segments, session state, and consented local audio are preserved on-device and marked pending until connectivity returns.

## 5. Mandatory Clinical Safety Rules

The AI assistant **MUST NEVER**:
- Invent symptoms, dates, clinical findings, or diagnoses.
- Fill missing medical fields with assumptions (unknown fields remain explicitly null/missing).
- Modify recorded numerical measurements.
- Autonomously approve clinical documentation or prescribe a device.
- Replace qualified clinician judgment.

Every generated extraction is stored in `ai_extractions` with an explicit `ai_generated` label and requires clinician review & approval before promoting into `clinical_histories`.

## 6. Privacy & Data Minimization

- Separate `ai_processing` consent is tracked in `patient_consents` independent of general registration consent.
- Transmit minimum necessary clinical context (avoid sending unnecessary identifying fields such as mobile numbers or addresses to external AI providers).
- Zero automated training on patient records.
- Automated tests use synthetic patient profiles only.
