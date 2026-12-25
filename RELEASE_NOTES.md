# P&O Clinical Studio — `v1.1.0-beta.5` Release Notes (Production-Signed Cloud APK)

**Open-source (GNU AGPL-3.0), offline-first Prosthetics & Orthotics clinical workstation — production-signed and connected to your live Supabase cloud backend.**

## Download & Integrity
- **APK:** `po-clinical-studio-v1.1.0-beta.5-signed-cloud-release.apk`
- **Size:** `71.08 MB` (`74,531,116` bytes)
- **APK SHA-256:** `91a985a4065116805276edd24c3ebd687f40dde458100e23f94f574498ba56c4`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Signer DN:** `CN=WAMIQ NAQVI, OU=MINDOVERMETER, O=SAYVI E-LABS PRIVATE LIMITED, L=MIRA ROAD, ST=THANE, C=IN`
- **Signer Cert SHA-256:** `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86`
- **Cloud Backend:** `https://rpvyuwanaoicvgfwywlo.supabase.co` (`ap-northeast-2`, Postgres `17.12`, modern publishable key injected strictly via `--dart-define` — zero secrets in source code).

> [!IMPORTANT]
> Because `v1.1.0-beta.5` is the first release signed with your production **`upload`** keystore (earlier betas used the debug key), Android requires **uninstalling any previous debug-signed beta** once before installing `v1.1.0-beta.5`. All future releases signed with this keystore will update in-place cleanly.

## What's New in `v1.1.0-beta.5`
- **Production Release Signing:** Signed with `E:\dev\keys\po-clinical-upload.jks` (`alias: upload`, valid until May 13, 2054) via gitignored `android/key.properties` and verified via `apksigner.bat`.
- **Full Feature Set Included:** Supabase cloud sync (41 RLS tables, 3 private Storage buckets, automatic clinic bootstrap trigger), Ottobock-style 1-inch circumferential & Sound vs Affected longitudinal diagrams (all 5 P&O families), 4-sheet rough clinic paper diagram notebook (`Circumference`, `Longitudinal`, `Sound side`, `Free / socket`), unified single-page clinical record sheet, Notes-style Home, upgraded 3D wireframe anatomy with active 1-inch ruler highlight, printable PDF 1-inch profile chart + multi-sheet vector sketches, and Bring Your Own ChatGPT (SIWC).

## Verification Summary
- **Secret Audit (`lib/` & `android/`, excl. gitignored `key.properties`):** PASS (`0` hardcoded secrets/keys)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **APK Signature (`apksigner.bat`):** PASS (`upload` keystore verified)
- **Release APK Build:** PASS (`71.08 MB`)

## Optional Next Steps
1. **Back up `E:\dev\keys\po-clinical-upload.jks`** and its password securely offline.
2. **OpenAI SIWC Client ID:** Register at OpenAI Developer Portal (`org.poclinicalstudio.app://oauth/siwc-callback`) and paste the public `oaiapp_...` Client ID inside the AI Interview screen.
3. **Clinician Review:** Review & approve the 25 starter **`DRAFT`** measurement templates and AI interview protocols.
