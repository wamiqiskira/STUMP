# P&O Clinical Studio — `v1.4.0-beta.2` Release Notes

**Production-signed, Supabase cloud-connected release activating the native Android `P&O Clinical Studio` Google Sign-In account sheet (eliminating the `*.supabase.co` browser URL) with clean picker resets and direct Supabase error surfacing.**

## Download & Integrity
- **APK:** `po-clinical-studio-v1.4.0-beta.2-signed-cloud-release.apk`
- **Size:** `72.35 MB` (`75,865,225` bytes)
- **APK SHA-256:** `60900c62007c8597f129c15e45ceee1020a951fa295508ea887f7b177fdc9263`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Signer Cert SHA-256:** `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86` *(updates in-place over `v1.4.0-beta.1`!)*

## What's Fixed in `v1.4.0-beta.2`
- **Native Android Google Sign-In Active:** Compiled with your published Google OAuth Web Client ID via build-time `--dart-define` (zero client IDs or secrets committed to source code). Launches the native bottom-sheet picker branded **`P&O Clinical Studio`** and exchanges the ID token directly with Supabase (`grant_type=id_token`).
- **Always Shows Account Picker:** Silently clears any cached Google session before presenting `signIn()` so clinicians can always choose an account.
- **Direct Error Surfacing:** Auth errors from Supabase `signInWithGoogleIdToken` now surface directly in the high-contrast error banner instead of silently falling back to browser PKCE.

## Verification Summary
- **Secret Audit:** PASS (`SECRET_HITS=0`, zero client IDs in tracked files)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Automated Tests:** PASS (**`87 passed, 0 failed`**)
- **APK Signature (`apksigner.bat`):** PASS (`upload` keystore verified)
- **Release APK Build:** PASS (`72.35 MB`)
