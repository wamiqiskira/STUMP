# P&O Clinical Studio — `v1.2.0-beta.1` Release Notes

**Production-signed, Supabase cloud-connected release featuring the `mindovermeter.com`-inspired theme revamp (offline Uncut Sans OFL font), fixed phone longitudinal diagram rendering, and inline Examination dropdowns + Clinical History quick actions right in the measurements workflow.**

## Download & Integrity
- **APK:** `po-clinical-studio-v1.2.0-beta.1-signed-cloud-release.apk`
- **Size:** `71.35 MB` (`74,813,653` bytes)
- **APK SHA-256:** `6682454820fa1ef96701dac14da3ed39173d7a5916cf587ad0b3fcabdb9de586`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Signer Cert SHA-256:** `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86` *(updates in-place over `v1.1.0-beta.5`!)*
- **Cloud Backend:** `https://rpvyuwanaoicvgfwywlo.supabase.co` (`ap-northeast-2`, Postgres `17.12`).

## What's New in `v1.2.0-beta.1`
- **Fixed Phone Longitudinal Diagram Collapse Bug:** On phones (`< 560dp`), `Below knee longitudinal (sound vs affected)` previously collapsed horizontally to `0px`, stacking both legs, brackets, and labels on one vertical line. Now renders full-width cleanly beside crisp Mint/Forest brackets, verified with a `width >= 260` regression test at `390×844`.
- **UI Theme & Typography Revamp (`mindovermeter.com`):**
  - Bundled official **Uncut Sans** (SIL OFL) weights `400`/`500`/`600`/`700` offline (`assets/fonts/`) — zero CDN requests.
  - Warm cream & deep forest-green light theme (`#F8F9F3`, `#205641`, `#172821`) and deep pine-slate & luminous mint dark theme (`#10201B`, `#182D26`, `#2BD9A8`, `#F4F7ED`) across app surfaces, buttons, chips, segmented controls, and Ottobock diagram highlights.
- **Inline Clinical Examination Dropdowns & Quick Actions:**
  - Two 1-tap buttons right below the Ottobock diagrams: **`Add examination`** and **`Add clinical history`** (plus sticky **`Examination`** jump chip).
  - Collapsible **Clinical examination** card with structured dropdown menus for **General** (11 categories) and domain-specific **Prosthetic** (8) or **Orthotic** (8) categories.
  - Expanded inline **Clinical history** fields (`Chief complaint`, `History of present illness`, `Past medical history`, `Previous prosthesis / orthosis`, `Patient goals`) saved atomically in SQLite with lossless revision updates.

## Verification Summary
- **Secret Audit:** PASS (`SECRET_HITS=0`)
- **Formatting:** PASS (`158 files`)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Foreign Keys (`SQL_REFERENCES_COUNT`):** PASS (`111`)
- **Automated Tests:** PASS (**`74 passed, 0 failed`**)
- **APK Signature (`apksigner.bat`):** PASS (`upload` keystore verified)
- **Release APK Build:** PASS (`71.35 MB`)
