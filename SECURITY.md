# Security & Privacy Architecture — P&O Clinical Studio

## 1. Threat Model Summary

| Threat | Mitigation |
| --- | --- |
| Exposure of AI API keys in APK | Default AI uses **Bring Your Own ChatGPT (SIWC)** OAuth 2.0 + PKCE (`chatgpt.tokens.use.direct`) — zero platform OpenAI keys or client secrets in Dart/APK. Optional self-hosted proxy (`ai-gateway`) keeps clinic API keys strictly server-side. |
| Cross-clinic patient data leakage | Mandatory `clinic_id` scoping + server-side PostgreSQL Row Level Security (RLS). |
| Privilege escalation via client UI tampering | Granular RBAC enforced inside PostgreSQL RLS policies & Edge Functions (never UI-only). |
| Silent loss or overwrite of clinical measurements | Local SQLite outbox + optimistic concurrency (`revision`) + append-only `measurement_revisions` & `audit_logs`. |
| Credential theft on lost/stolen device | `flutter_secure_storage` (Android Keystore / iOS Keychain), session expiry & remote revocation (implemented in Phase 8). |
| Man-in-the-middle interception | TLS 1.2+ enforced for all API, storage, and AI gateway requests. |
| Unauthorized local DB extraction | OS app-sandbox protection + optional SQLCipher enterprise hardening for managed clinic deployments. |

## 2. Role-Based Access Control (RBAC) Matrix

Enforced server-side across all 8 roles:

| Capability | platform_admin | clinic_admin | prosthetist | orthotist | technician | student | supervisor | read_only |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Manage clinics & system settings | Yes | Clinic only | — | — | — | — | — | — |
| Manage clinic members & roles | Yes | Yes | — | — | — | — | — | — |
| View audit logs | Yes | Yes | Own cases | Own cases | — | — | Assigned | — |
| Register/edit patients | Yes | Yes | Yes | Yes | — | Assigned | Yes | View |
| Assess & measure patients | Yes | — | Yes | Yes | View approved | Draft / submit | Yes | View |
| Approve restricted clinical records | Yes | — | Yes | Yes | — | **No** | Yes | — |
| Update fabrication stage/notes | Yes | — | Yes | Yes | Assigned | — | Yes | View |
| Publish/manage templates | Yes | Yes | Submit | Submit | — | Submit | Review | View |

## 3. Privacy & DPDP Act (India) Design Alignment

Designed with privacy-by-design principles supporting applicable Indian data protection requirements (Digital Personal Data Protection Act and rules in force at deployment):

- **Separate granular consents** (`patient_consents`):
  1. `data_processing` — core clinical recordkeeping.
  2. `photography` — clinical photography & annotations.
  3. `ai_processing` — AI voice/text transcription & extraction (explicitly separate).
- **Data minimization:** Transmit only clinically required fields to AI services; exclude direct contact details where unnecessary.
- **Right to export & erasure:** Architecture supports structured patient export and governed deletion workflows subject to clinical retention rules.
- **No unconsented model training:** Patient data must never be used to train external AI models without explicit documented authorization.

## 4. Cryptography & Secrets Policy

- Use vetted platform/library cryptography only (no custom crypto).
- Never commit `.env` files, service-role keys, signing keystores, or patient data.
- Automated tests use synthetic data exclusively.
- Security vulnerability reporting: open a private security advisory on GitHub rather than a public issue containing exploit details.
