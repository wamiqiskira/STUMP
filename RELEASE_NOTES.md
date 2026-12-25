# P&O Clinical Studio — `v1.3.0-beta.1` Release Notes

**Production-signed, Supabase cloud-connected release adding first-open Sign in with Google (OAuth 2.0 + PKCE `s256` over local `127.0.0.1` loopback), a clean `/welcome` onboarding gate (with email sign-in & offline-first fallback), and reusable loopback OAuth infrastructure alongside open-source SIWC.**

## Download & Integrity
- **APK:** `po-clinical-studio-v1.3.0-beta.1-signed-cloud-release.apk`
- **Size:** `71.58 MB` (`75,059,765` bytes)
- **APK SHA-256:** `8e57d3cff277e063c51f0a1138c07305b42c4287f8ab6ed86e3040edc2ac0260`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Signer Cert SHA-256:** `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86` *(updates in-place over `v1.2.0-beta.2`!)*
- **Cloud Backend:** `https://rpvyuwanaoicvgfwywlo.supabase.co` (`ap-northeast-2`, Postgres `17.12`).

## What's New in `v1.3.0-beta.1`
- **First-Open `/welcome` Sign-In Gate:** Cloud-configured builds greet users with a MindOverMeter-styled onboarding screen featuring:
  - **`Continue with Google`** (one-tap browser sign-in via Supabase Auth OAuth 2.0 + PKCE `s256` over an ephemeral `http://127.0.0.1:<port>/auth/callback` listener, custom offline vector Google "G" badge, and `"Paste callback URL instead"` fallback).
  - **Inline Email Sign-In / Create Account** card.
  - **`Continue offline without account`** fallback (local SQLite remains 100% functional offline; sign in anytime from Settings).
- **Settings → Account & Cloud Access:** Also includes **`Continue with Google`** above the email sign-in card.
- **Shared `OAuthLoopbackServer`:** Unified local loopback callback listener shared between Supabase Google OAuth and OpenAI open-source Sign in with ChatGPT (SIWC).
- **Zero Secrets in Repo or APK:** No Supabase `service_role` / `sb_secret_` keys, Google client secrets, or OpenAI keys are committed or bundled. Only the public `SUPABASE_URL` and `sb_publishable_...` key are supplied via `--dart-define`, protected by RLS across all 41 tables.

## Verification Summary
- **Secret Audit:** PASS (`SECRET_HITS=0`)
- **Formatting:** PASS (`164 files`)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Foreign Keys (`SQL_REFERENCES_COUNT`):** PASS (`112`)
- **Automated Tests:** PASS (**`80 passed, 0 failed`**)
- **APK Signature (`apksigner.bat`):** PASS (`upload` keystore verified)
- **Release APK Build:** PASS (`71.58 MB`)
