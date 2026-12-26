# P&O Clinical Studio — `v1.4.0-beta.1` Release Notes

**Production-signed, Supabase cloud-connected release fixing `Failed host lookup` on both Google Sign-In and ChatGPT SIWC, adding Native Android Google Sign-In support (`grant_type=id_token`), upgrading all 2D diagrams and 3D Anatomy Studio models with natural osteological bones & sculpted tissue contours, and removing all third-party company names from the app.**

## Download & Integrity
- **APK:** `po-clinical-studio-v1.4.0-beta.1-signed-cloud-release.apk`
- **Size:** `72.35 MB` (`75,865,221` bytes)
- **APK SHA-256:** `fd21d7fa88015786fcf793999c54407faae1ef11032d6f6b269e59641a61709c`
- **Application ID:** `org.poclinicalstudio.app` (`minSdk = 24`, Android 7.0+)
- **Signer Cert SHA-256:** `c917dcd7579f59e73a7ea03b327ce67d8325d2f08b7d4652c7dc80a42f748f86` *(updates in-place over `v1.3.0-beta.1`!)*
- **Cloud Backend:** `https://rpvyuwanaoicvgfwywlo.supabase.co` (`ap-northeast-2`, Postgres `17.12`).

## What's Fixed & Upgraded in `v1.4.0-beta.1`
- **Fixes `Failed host lookup` on Both Google & ChatGPT Login:**
  - Added **RFC 8484 DNS-over-HTTPS fallback** (`1.1.1.1` / `8.8.8.8` over IP literals) for Android system DNS failures / ISP filtering (`*.supabase.co`), preserving **strict TLS SNI + certificate verification**.
  - Added transient connection retry backoff (`400ms`, `900ms`, `1800ms`) across Supabase Auth, Sync, and ChatGPT SIWC.
  - Added **Chrome Custom Tabs auto-dismiss + foreground resume wait** (`ensureAppForegroundForOAuth`) before token exchange POSTs.
  - Improved dark-mode error banner contrast (`#FFA8A8` on `#3B1A1D`).
- **Native Google Sign-In Branding Support (`grant_type=id_token`):** Added `google_sign_in` (`6.3.0`) and `GOOGLE_WEB_CLIENT_ID` build-time support so Android displays the native **`P&O Clinical Studio`** account sheet instead of `rpvyuwanaoicvgfwywlo.supabase.co` once configured.
- **Natural Anatomical Diagrams & 3D Osteological Bones:**
  - New shared procedural medical-illustration engine (`anatomical_bone_renderer.dart`) with warm ivory cylindrical gradients, ambient occlusion, periosteal highlight ridges, articular cartilage glows, and detailed cubic-Bezier anatomy (pelvis with obturator foramina, femoral head/neck/trochanters/condyles, patella, tibia/fibula, humerus/radius/ulna, foot arch, waisted vertebrae & sweeping ribs).
  - Upgraded all **5 2D measurement diagram families** (circumferential & bilateral longitudinal) with sculpted organic limb/torso contours.
  - Upgraded all **8 3D Anatomy Studio models** with anisotropic elliptical muscle-belly cross-sections, articulated 3D skeletons, and a 3-way view toggle (**`Tissue + Bones`**, **`Skeleton`**, **`Wireframe`**).
- **Vendor-Neutral Naming:** Removed all references to third-party company branding from frontend descriptions, filenames, classes, widget keys, comments, and tests (`0` hits in `lib/` & `test/`).

## Verification Summary
- **Secret Audit:** PASS (`SECRET_HITS=0`, zero `badCertificateCallback`)
- **Vendor-Neutral Check:** PASS (`0` hits in `lib/` & `test/`)
- **Formatting:** PASS (`169 files`)
- **Static Analysis (`flutter analyze`):** PASS (`No issues found!`)
- **Foreign Keys (`SQL_REFERENCES_COUNT`):** PASS (`112`)
- **Automated Tests:** PASS (**`87 passed, 0 failed`**)
- **APK Signature (`apksigner.bat`):** PASS (`upload` keystore verified)
- **Release APK Build:** PASS (`72.35 MB`)
