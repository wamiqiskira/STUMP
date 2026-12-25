# P&O Clinical Studio — `v1.1.0-beta.2` Release Notes

**Open-source (GNU AGPL-3.0), offline-first Prosthetics & Orthotics clinical workstation.**
Follow-up polish release to `v1.1.0-beta.1` fixing a PDF unit-conversion bug, adding printable **vector clinic sketches with text labels**, **tap-to-focus Ottobock station stems**, **1-tap P&O sketch stamps**, **unsaved-changes protection**, **inline measurement revision history**, and **`Recent` / `A-Z` Home sorting**.

## Download & Integrity
- **APK:** `po-clinical-studio-v1.1.0-beta.2-release.apk`
- **Size:** `71.02 MB` (`74,465,580` bytes)
- **SHA-256:** `c5a5900897f13b06125ac1e3c92dac8c57dbdbc01960ab41b04b6ebc10716c62`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Build Mode:** Default offline-first build (zero embedded API keys or client secrets).

## What's New in `v1.1.0-beta.2`
- **PDF Unit Conversion Bug Fix:** Converted stored canonical `mm` values back to each measurement's recorded display unit (`in` / `cm` / `mm`) before printing PDF tables and charts.
- **Printable Vector Clinic Sketch & Labels:** Saved rough clinic paper sketches now print directly inside offline PDF measurement sheets with background anatomical outlines, strokes, arrows, rings, and ASCII-safe labels.
- **Bilateral Comparison `Difference` Column:** Automatically prints `|Right - Left|` difference when both sides share units.
- **Diagram Tap-to-Focus & Keyboard `Next` Rhythm:** Tap directly on any vertical callout stem on the Ottobock circumferential wireframe to jump into that pill input; use keyboard `Next` to type down all 1-inch levels rapidly with one hand.
- **1-Tap P&O Sketch Stamps:** One-tap stamp chips (`MPT`, `Fib head`, `Distal`, `Pressure`, `Relief`, `Tender`) place labelled pins instantly without a typing dialog.
- **Unsaved-Changes Guard & Inline History:** Warns (`Keep editing` / `Discard` / `Save & leave`) before leaving a dirty unified record sheet; tap any Recorded Measurements chip to inspect its append-only `measurement_revisions` history.
- **Notes-Style Home Sort Toggle:** Switch instantaneously between `Recent` and `A-Z` ordering beside the filter chips.

## Verification Summary
- **Secret Audit (`lib/` & `android/`):** PASS (`0` hardcoded secrets)
- **Code Hygiene:** PASS (`TODO_HITS=0`, `PDF_NON_ASCII_HITS=0`)
- **Formatting:** PASS (`156 files`)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Foreign Keys (`SQL_REFERENCES_COUNT`):** PASS (`111`)
- **Automated Tests:** PASS (**`72 passed, 0 failed`**, including all 5 primary navigation tabs at `390×844` phone viewport with zero overflow)
- **Release APK Build:** PASS (`71.02 MB`)

## External Setup Steps
1. **Sign in with ChatGPT (SIWC) Client ID:** Register your app at OpenAI's Developer Portal to obtain a public `oaiapp_...` Client ID with redirect URI `org.poclinicalstudio.app://oauth/siwc-callback` and rebuild with `--dart-define=SIWC_CLIENT_ID="oaiapp_..."`.
2. **Optional Cloud Sync (Supabase):** Run `supabase db push` (`0001`–`0003` migrations) and rebuild with `--dart-define=SUPABASE_URL=...` & `--dart-define=SUPABASE_ANON_KEY=...`.
3. **Production Android Signing:** Configure your own upload keystore before Play Store or clinic-wide distribution.
4. **Clinician Review:** All 25 starter measurement templates and AI interview protocols remain marked **`DRAFT`** until reviewed and approved by a qualified P&O professional.
