# P&O Clinical Studio — `v1.1.0-beta.1` Release Notes

**Open-source (GNU AGPL-3.0), offline-first Prosthetics & Orthotics clinical workstation.**
Major UX redesign introducing **Ottobock-style 1-inch circumferential & Sound vs Affected longitudinal diagrams**, a **unified single-page clinical record sheet**, an **Apple Notes–style Home Screen**, a **freehand clinic paper sketchpad**, **printable PDF 1-inch profile charts**, and **SQLite/UI performance optimizations** — while keeping **Bring Your Own ChatGPT (SIWC)** OAuth 2.0 + PKCE token sharing and all Phases 0–13 offline capabilities.

## Download & Integrity
- **APK:** `po-clinical-studio-v1.1.0-beta.1-release.apk`
- **Size:** `70.83 MB` (`74,268,732` bytes)
- **SHA-256:** `599d26381b04670bb4a64e34c4184d9330784b34502acd89f14de45a46791749`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Build Mode:** Default offline-first build (zero embedded API keys or client secrets).

## What's New in `v1.1.0-beta.1`
- **Apple Notes–Style Home Screen:** All past patient case records appear immediately on launch in responsive 1/2/3-column cards with instant search, 1-row filter chips (`All records`, `Prosthetics`, `Orthotics`, `Active`, `In fabrication`, `Awaiting fitting`, `Completed`), compact live stat pills, and prominent **`New record`** action.
- **Unified Single-Page Clinical Record Sheet:** Patient + Device + Consents + Optional DOB/Height/Weight + Ottobock 1-inch Diagrams + Clinic Sketchpad + Quick Notes + ChatGPT History + Photo strip + Fabrication/PDF links all live on **one scrollable page** with sticky jump chips and atomic offline saving. Pre-existing untouched patient and case fields are preserved losslessly when editing.
- **Ottobock-Style Interactive Measurement Diagrams (All 5 P&O Families):**
  - **Below Knee (BK)**, **Above Knee (AK)**, **Upper Limb (BE/AE)**, **Lower Limb Orthotic (AFO/KAFO)**, and **Spinal/Trunk (TLSO/LSO)** — each featuring anatomical ivory bone silhouettes inside a curved translucent wireframe mesh.
  - **Every 1-inch circumferential levels** (default 7, adjustable 4–12; switchable `1 in` / `2 cm` / `2.5 cm`; `in` / `cm` / `mm` lossless storage in `mm`) with **pixel-aligned rounded pill inputs directly beneath vertical callout stems** (smooth horizontal strip on phones).
  - **Bilateral Sound vs Affected longitudinal standing view** with crisp I-beam vertical brackets, AP/ML calliper diameters, and **live auto-calculated deltas** (`Outer height Δ`, `Segment Δ`, proximal-to-distal taper / flare).
- **Clinic Paper Sketchpad:** Freehand rough-diagram canvas with 7 anatomical outlines, pen, length arrow, circumference ring, label pin, eraser, undo/redo/clear, and offline persistence.
- **Upgraded 3D Anatomy Painter:** Contoured translucent wireframe shell, ivory bone cores, mesh ribs, and **vertical 1-inch ruler ticks (`0"`–`12"`)**.
- **Printable PDF 1-Inch Profile Chart:** Offline PDF `measurementSheet` now sorts `Circ @` levels in numerical order and prints a vector horizontal station profile bar chart.
- **Performance & Mobile Reliability:** Added 7 idempotent SQLite indexes, `RepaintBoundary` caching, reused `Paint` allocations, and fixed narrow phone (`390×844`) overflows.

## Verification Summary
- **Secret Audit (`lib/` & `android/`):** PASS (`0` hardcoded secrets)
- **Formatting:** PASS (`155 files`)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Foreign Keys (`SQL_REFERENCES_COUNT`):** PASS (`111`)
- **Automated Tests:** PASS (**`69 passed, 0 failed`**, including unified record flow, data preservation regression, 7 SQLite indexes, left/right diagram mirroring symmetry, and `390×844` phone overflow verification)
- **Release APK Build:** PASS (`70.83 MB`)

## External Setup Steps
1. **Sign in with ChatGPT (SIWC) Client ID:** Register your app at OpenAI's Developer Portal to obtain a public `oaiapp_...` Client ID with redirect URI `org.poclinicalstudio.app://oauth/siwc-callback` and rebuild with `--dart-define=SIWC_CLIENT_ID="oaiapp_..."`.
2. **Optional Cloud Sync (Supabase):** Run `supabase db push` (`0001`–`0003` migrations) and rebuild with `--dart-define=SUPABASE_URL=...` & `--dart-define=SUPABASE_ANON_KEY=...`.
3. **Production Android Signing:** Configure your own upload keystore before Play Store or clinic-wide distribution.
4. **Clinician Review:** All 25 starter measurement templates and AI interview protocols remain marked **`DRAFT`** until reviewed and approved by a qualified P&O professional.
