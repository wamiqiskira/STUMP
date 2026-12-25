# Clinical Templates Specification — P&O Clinical Studio

## 1. Philosophy

Clinical measurement protocols are **versioned data objects**, never hardcoded Flutter forms. Every template records provenance, licensing, revision history, and explicit clinical review status.

> [!IMPORTANT]
> Starter templates seeded in the application are configurable example structures marked **`DRAFT`**. No template may be labelled **`CLINICALLY_REVIEWED`** until reviewed and signed off by a qualified Prosthetics & Orthotics professional.

## 2. Template Lifecycle States

| Status | Meaning |
| --- | --- |
| `draft` | Unreviewed example or community submission. Usable for testing/configuration with clear DRAFT badge. |
| `in_review` | Submitted for qualified P&O peer review. |
| `clinically_reviewed` | Verified and approved by a designated clinical reviewer (records reviewer identity, credentials, date). |
| `archived` | Superseded or retired. Historical patient records retain their original `template_version_id`. |

## 3. Data Structure

A template spans three normalized tables:

1. `measurement_templates` — Stable template identity, category, device link, region, review status, license, author, source.
2. `template_versions` — Immutable snapshot per version (`version_number`, changelog, JSONB metadata).
3. `template_measurements` — Ordered field entries:
   - `sort_order`
   - `label` & `code`
   - `measurement_type` (circumference, linear_length, joint_to_joint, landmark_to_landmark, ap_diameter, ml_diameter, width, depth, angle, rom, manual_numeric, qualitative, photo_annotation, landmark_3d)
   - `measurement_method` (tape, sliding_calliper, spreading_calliper, goniometer, anthropometer, manual, digital_image, 3d_landmark)
   - `canonical_unit` & `allowed_units`
   - `is_required`
   - `patient_position`
   - `landmark_code` (integrates with 3D Anatomy Studio in Phase 7)
   - `instructions` & `illustration_asset`
   - `validation_rules_json` (soft warnings, min/max sanity bounds)

## 4. Planned Starter Template Library (25 Templates)

- **Prosthetics (7):** BK, AK, BE, AE, Shoulder disarticulation, Hip disarticulation, Partial foot.
- **Lower-Limb Orthotics (10):** FO, UCBL, SMO, Solid AFO, Articulated AFO, PLS AFO, GRAFO, KAFO, HKAFO, KO.
- **Spinal Orthotics (3):** TLSO, LSO, Cervical orthosis.
- **Upper-Limb Orthotics (4):** WHO, Wrist cock-up splint, Thumb spica, Resting hand splint.
- **Cranial (1):** Cranial orthosis.

All starter templates are introduced in Phase 4 with explicit `DRAFT` status until clinically verified.

## 5. Community Template Contribution Rules

Community-contributed templates must include:
- Author name / handle and optional institutional affiliation.
- Version number (semantic versioning).
- Source citation / reference text.
- Explicit open license (`CC-BY-4.0` or `CC0` recommended).
- Review status (`draft` on import until verified).
- Change log entry.

Imported template JSON is validated strictly against the schema before local or cloud registration.
