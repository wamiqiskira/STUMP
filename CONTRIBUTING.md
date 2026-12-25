# Contributing to P&O Clinical Studio

Thank you for helping build an open, clinically responsible Prosthetics & Orthotics workstation.

## How to Contribute

- **Code & Bug Fixes:** Flutter/Dart features, Drift database improvements, sync engine hardening, tests.
- **Clinical Templates:** Device measurement protocols, landmark sets, and documentation structures (see [CLINICAL_TEMPLATES.md](CLINICAL_TEMPLATES.md)).
- **Translations & Illustrations:** Multi-language UI strings (English, Hindi, Marathi, etc.) and properly licensed SVG measurement guides.
- **3D Assets:** Openly licensed (`CC0` / `CC-BY-4.0`) anatomical assets only. Do not submit copyrighted models without written permission.

## Development Workflow

1. Fork the repository and create a branch from `main`.
2. Follow the modular feature-first layout described in [ARCHITECTURE.md](ARCHITECTURE.md).
3. Keep business logic out of `main.dart` and UI widgets.
4. Add unit/widget tests for every behavioral change using synthetic data only.
5. Verify locally before opening a PR:
   ```powershell
   dart format --output=none --set-exit-if-changed lib test
   flutter analyze
   flutter test
   ```
6. Update `DEVELOPMENT_STATUS.md` and `CHANGELOG.md` when completing phase milestones.

## Non-Negotiable Review Rules

- Never hardcode secrets, API keys, or real patient data.
- Never silently overwrite clinical measurements or disable foreign keys.
- Never mark a clinical template as `clinically_reviewed` unless signed off by a qualified P&O professional.
- Ensure every PR preserves offline-first functionality and Android/iOS compatibility.
