# P&O Clinical Studio — `v1.4.0-beta.4` Release Notes

**Production-signed, Supabase cloud-connected release switching ChatGPT SIWC to an immediate `0ms` single-use code exchange (eliminating the Chrome Custom Tabs foreground-wait delay), adding duplicate-tap protection, and surfacing zero-secret diagnostics if OpenAI rejects the grant — while retaining native Android `P&O Clinical Studio` Google Sign-In.**

## Download & Integrity
- **APK:** `po-clinical-studio-v1.4.0-beta.4-signed-cloud-release.apk`
- **Size:** `72.35 MB` (`75,865,333` bytes)
- **APK SHA-256:** `1d95860519678f57a5579d9fb608ef6e1a38ab620325fdd6f00ccd0ac8591f09`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Signer Cert SHA-256:** `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86` *(updates in-place over `v1.4.0-beta.3`!)*

## What Changed in `v1.4.0-beta.4`
- **Immediate `0ms` Code Exchange:** Removed the unconditional Chrome Custom Tabs foreground wait before exchanging the single-use `authorization_code` — the POST now fires the instant the `127.0.0.1` callback arrives. Only a pre-connect socket/DNS failure (`response == null`) waits for foreground and retries **once**.
- **Duplicate-Tap Guard:** Disables **`Continue with ChatGPT`** and **`Reset registration`** while a sign-in flow is running so rapid taps cannot collide.
- **Zero-Secret Failure Diagnostics:** On any token error, the banner now includes HTTP status, `error_reason`, `x-request-id`, and a safe `Diag:` summary (`mode`, `cb_client` prefix/length, `cb_keys`, `cb_scope`, `code_len`, `delay_ms`, `fg_retry`, `port`) — never showing codes, verifiers, state, nonces, or tokens.
- **Real-Socket Wire Verification:** Added a real `HttpServer` + `ResilientHttpClient.createDio()` unit test confirming exact `POST` headers and `application/x-www-form-urlencoded` body fields on the wire.

## Verification Summary
- **Secret Audit:** PASS (`SECRET_HITS=0`, `OTTOBOCK_LIB_TEST_HITS=0`, zero client IDs in tracked files)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Automated Tests:** PASS (**`90 passed, 0 failed`**)
- **APK Signature (`apksigner.bat`):** PASS (`upload` keystore verified)
- **Release APK Build:** PASS (`72.35 MB`)
