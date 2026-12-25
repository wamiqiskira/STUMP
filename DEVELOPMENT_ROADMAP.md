# Development Roadmap — P&O Clinical Studio

Implementation proceeds strictly phase by phase. Each phase requires passing tests and verified persistence before advancing.

| Phase | Name | Key Deliverables | Acceptance Criterion |
| :---: | --- | --- | --- |
| **0** | Environment & Architecture | Headless CLI toolchain, docs suite, AGPL-3.0 license, Drift 39-table DB, backend DDL skeleton, first Debug APK | App installs & launches on Android |
| **1** | UI Foundation | Light/dark clinical themes, responsive phone/tablet shell, reusable states, offline & sync indicators, live offline Dashboard | All 5 sections navigate cleanly with consistent design system |
| **2** | Patient Management | Registration, `PO-YYYY-NNNNNN` ID gen, search/filter/sort, multi-tab profile, edit with audit trail | Patient registered, closed, reopened & searched offline |
| **3** | Cases & Device Library | `PO-YYYY-NNNNNN-NN` job gen, Prosthetics/Orthotics hierarchy, laterality, multiple cases, 12-status workflow history | One patient holds multiple independent cases |
| **4** | Measurement Engine | 14 measurement types, versioned template engine, guided entry, bilateral view, unit conversion, revision history | ≥1 prosthetic + ≥1 orthotic template completed offline |
| **5** | Clinical Documentation | History forms, general/orthotic/prosthetic examinations, visits, revisioned notes | Complete assessment saved & retrieved offline |
| **6** | Photography & Annotation | Camera/gallery, categories, vector annotation tools, separate original & annotation layers | Photos & editable annotations persist across restart |
| **7** | 3D Anatomy Studio | Interactive 3D viewer (`thermion_flutter` target / `model_viewer_plus` fallback), regions, model-local landmarks, template linking | Landmark saved & restored accurately after restart |
| **8** | Cloud Backend | Supabase Auth, PostgreSQL migration deployment, Storage buckets, RLS policies, repository adapters | Authorized users access permitted clinic records only |
| **9** | Offline Synchronization | Outbox push/pull, idempotency, background sync, conflict preservation UI, media upload queue | Offline case syncs cleanly with zero duplicates or data loss |
| **10** | AI Voice Assistant | Supabase AI Gateway, OpenAI proxy/ephemeral token, voice UI, English/Hindi interview, review flow, credits & BYOK | Synthetic interview produces editable draft without inventing data |
| **11** | Fabrication & Fitting | Casting, STL/OBJ scan records, design, fabrication, trial fitting, delivery & follow-up | Full case progresses through entire fabrication lifecycle |
| **12** | PDF Reports | Offline local PDF generator (13 report types), clinic branding, section picker, signatures | Reports generated & exported completely offline |
| **13** | Release Preparation | Security audit, performance tuning, full test suite, release APK, versioning, release notes | Clean install, offline work, online sync & release checks pass |
