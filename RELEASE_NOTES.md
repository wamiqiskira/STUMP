# P&O Clinical Studio — `v1.4.0-beta.3` Release Notes

**Production-signed, Supabase cloud-connected release fixing Sign in with ChatGPT (`invalid_grant`) by aligning the loopback listener, PKCE OAuth exchange, and Responses API payload with OpenAI's official `@siwc/local` DevKit — while retaining native Android `P&O Clinical Studio` Google Sign-In.**

## Download & Integrity
- **APK:** `po-clinical-studio-v1.4.0-beta.3-signed-cloud-release.apk`
- **Size:** `72.35 MB` (`75,865,333` bytes)
- **APK SHA-256:** `d837febc53f62f19da889020ebe2d41f3c40f568dbb2d472754fe2a52b1ef673`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Signer Cert SHA-256:** `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86` *(updates in-place over `v1.4.0-beta.2`!)*

## What's Fixed in `v1.4.0-beta.3`
- **No Double-Submit of One-Time OAuth Codes:** Removed automatic retry wrapping from `grant_type=authorization_code` POST (refresh-token rotation keeps retries) and added DNS pre-warming for `auth.openai.com` immediately before exchanging the code.
- **Loopback `state` Validation & Replay Protection:** Mismatched/missing `state` now returns HTTP `400` without consuming the listener. Confirmation pages emit `Cache-Control: no-store`, `Referrer-Policy: no-referrer`, and `history.replaceState(null, "", "/auth/complete")` so Chrome Custom Tabs cannot reload or resubmit a used `?code=...` URL.
- **Exact OpenAI `@siwc/local` DevKit Parity:** Uses 32-byte (43-char base64url) PKCE verifiers, defaults `sendHostId: false` (omitting `ext_agent_host_id` unless opted in), persists the issued `client_id` (`oaiapp_...`) before the token POST, explicitly form-encodes request bodies, and omits `text.format` on `POST /v1/responses` (with markdown fence stripping on decode).
- **One-Tap `Reset registration` & Clearer Error Diagnostics:** Added a **`Reset registration`** button beside **`Continue with ChatGPT`** when disconnected to clear stale saved registrations, plus detailed `error` + `error_description` + `x-request-id` reporting in a high-contrast dark/light status banner.

> **Upgrade tip:** If your phone previously hit `invalid_grant` with a stale saved registration, tap **`Reset registration`** once on the AI Clinical Interview screen before tapping **`Continue with ChatGPT`**.

## Verification Summary
- **Secret Audit:** PASS (`SECRET_HITS=0`, `OTTOBOCK_LIB_TEST_HITS=0`, zero client IDs in tracked files)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Automated Tests:** PASS (**`88 passed, 0 failed`**)
- **APK Signature (`apksigner.bat`):** PASS (`upload` keystore verified)
- **Release APK Build:** PASS (`72.35 MB`)
