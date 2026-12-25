# P&O Clinical Studio — `v1.1.0-beta.3` Release Notes

**Open-source (GNU AGPL-3.0), offline-first Prosthetics & Orthotics clinical workstation.**
Adds a **4-sheet rough clinic diagram notebook** (`Circumference`, `Longitudinal`, `Sound side`, `Free / socket`), **multi-sheet vector PDF printing**, and **active 1-inch ruler highlighting in 3D Anatomy**, building on the Ottobock-style 1-inch diagrams, unified single-page clinical record sheet, Notes-style Home, and BYO ChatGPT (SIWC) support.

## Download & Integrity
- **APK:** `po-clinical-studio-v1.1.0-beta.3-release.apk`
- **Size:** `71.08 MB` (`74,531,116` bytes)
- **SHA-256:** `ed58ceeffb9ae487f1542a593b6d610814276e4322a473c1e2722101d9236c88`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Build Mode:** Default offline-first build (zero embedded API keys or client secrets).

## What's New in `v1.1.0-beta.3`
- **4-Sheet Rough Clinic Diagram Notebook:** Flip between dedicated paper sheets just like a clinic pad — **`Circumference`**, **`Longitudinal`**, **`Sound side`**, and **`Free / socket`** — each with its own outline template, strokes, undo/redo stacks, and mark count badges. Backward-compatible with existing single-sheet records.
- **Multi-Sheet Vector PDF Export:** Prints every non-empty clinic diagram sheet inside the offline PDF measurement report with outline guides, strokes, arrows, rings, and ASCII-safe labels.
- **3D Anatomy Active 1-Inch Ruler Highlight:** Highlights the active circumferential plane level on the vertical `0"`–`12"` ruler in amber with a horizontal alignment guide.
- **Repaint Optimization:** Wrapped the multi-sheet sketchpad in `RepaintBoundary` inside the unified record sheet to keep pill typing silky smooth on low-end devices.

## Verification Summary
- **Secret Audit (`lib/` & `android/`):** PASS (`0` hardcoded secrets)
- **Code Hygiene:** PASS (`TODO_HITS=0`, `PDF_NON_ASCII_HITS=0`)
- **Formatting:** PASS (`156 files`)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Foreign Keys (`SQL_REFERENCES_COUNT`):** PASS (`111`)
- **Automated Tests:** PASS (**`73 passed, 0 failed`**, including strict multi-sheet tab-switching + SQLite persistence, multi-sheet PDF export, unsaved guard, 1-tap stamps, data preservation, 7 SQLite indexes, and `390×844` zero-overflow checks across all 5 tabs)
- **Release APK Build:** PASS (`71.08 MB`)

## External Setup Steps
1. **Sign in with ChatGPT (SIWC) Client ID:** Register your app at OpenAI's Developer Portal to obtain a public `oaiapp_...` Client ID with redirect URI `org.poclinicalstudio.app://oauth/siwc-callback` and rebuild with `--dart-define=SIWC_CLIENT_ID="oaiapp_..."`.
2. **Optional Cloud Sync (Supabase):** Run `supabase db push` (`0001`–`0003` migrations) and rebuild with `--dart-define=SUPABASE_URL=...` & `--dart-define=SUPABASE_ANON_KEY=...`.
3. **Production Android Signing:** Configure your own upload keystore before Play Store or clinic-wide distribution.
4. **Clinician Review:** All 25 starter measurement templates and AI interview protocols remain marked **`DRAFT`** until reviewed and approved by a qualified P&O professional.
