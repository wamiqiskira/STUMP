# P&O Clinical Studio — `v1.2.0-beta.2` Release Notes

**Production-signed, Supabase cloud-connected release fixing Sign in with ChatGPT (SIWC) to follow OpenAI's official open-source dynamic registration protocol — zero OpenAI form submission, zero custom domain, zero manual Client ID entry.**

## Download & Integrity
- **APK:** `po-clinical-studio-v1.2.0-beta.2-signed-cloud-release.apk`
- **Size:** `71.49 MB` (`74,961,461` bytes)
- **APK SHA-256:** `559e65e1892de71b802e0b74aa94b13751b5701273602552a07844af0ce29a41`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Signer Cert SHA-256:** `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86` *(updates in-place over `v1.2.0-beta.1`!)*
- **Cloud Backend:** `https://rpvyuwanaoicvgfwywlo.supabase.co` (`ap-northeast-2`, Postgres `17.12`).

## What's Fixed in `v1.2.0-beta.2`
- **No OpenAI Form Submission or Custom Domain Required:** Removed the placeholder `org.poclinicalstudio.app://oauth/siwc-callback` scheme and manual `oaiapp_...` prompt.
- **Open-Source Dynamic Registration (`dynamic_agent_client`):** First-time sign-in uses `client_id=dynamic_agent_client`, persistent device `ext_agent_host_id` (`urn:uuid:...`), `resource=https://api.openai.com/v1`, and `agent_name_hint=P&O Clinical Studio`. OpenAI returns a per-user issued `oaiapp_...` client ID in the callback, which is persisted locally for returning sign-ins (`agent_name_hint` omitted) and refresh rotation.
- **Automatic Local Loopback Callback (`http://127.0.0.1:<port>/auth/callback`):** Starts an ephemeral `127.0.0.1` HTTP server only during sign-in (with loopback-only Android `network_security_config.xml`), shows a clean confirmation page, captures query params automatically, and shuts down immediately. Includes a `"Paste callback URL instead"` fallback and `"Switch account / reset"` action.
- **Streaming SIWC Responses API:** Auto-discovers available model slugs via `GET /v1/models` (`visibility == "list"`), sends `store: false` and `stream: true` on `POST /v1/responses`, and parses SSE `response.output_text.delta` / `response.completed` / `response.failed` events cleanly.

## Verification Summary
- **Secret Audit:** PASS (`SECRET_HITS=0`)
- **Formatting:** PASS (`159 files`)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Foreign Keys (`SQL_REFERENCES_COUNT`):** PASS (`112`)
- **Automated Tests:** PASS (**`75 passed, 0 failed`**)
- **APK Signature (`apksigner.bat`):** PASS (`upload` keystore verified)
- **Release APK Build:** PASS (`71.49 MB`)
