# CSV/CSA of SYS-004 onc-pknca: workpackage tracker

Computerized system validation and software assurance of onc-pknca under
**SOP 21 CFR Part 11** and **SOP Dosimetric Validation**. This page tracks where each
workpackage stands and where its documents live. The controlled documents and records are in the
QMS repository (`oncosia-qms`); this repository holds the code, the test data generators and the
validation working documents.

QMS branch: `sys004-onc-pknca-csv` · onc-pknca branch: `feat/pknca-anca-test`

## System

| Item | Definition |
|---|---|
| System | SYS-004 onc-pknca: PK analysis of radiopharmaceutical gamma counter data (whole blood, plasma, urine after a single IV administration) |
| Components | onc-pknca code · PKNCA 0.12.x · aNCA 0.1.x · R 4.6.x and the dependencies in `renv.lock` |
| Ways of working (both in scope) | A scripted: `R/preprocess.R` → `R/run_nca.R` · B GUI: `R/preprocess.R` → `R/start_anca.R` → aNCA |
| System version | Release tag `v<VERSION>`, see [../VERSIONING.md](../VERSIONING.md); first validated release 1.0.0 |

## Workpackages

Status: Open · In progress · Draft (in review) · Done

| WP | Content | Deliverable / location | Status |
|---|---|---|---|
| WP0 | SOP Dosimetric Validation: scope and method for PK analysis tools (reference datasets instead of phantoms) | QMS `sop_dosimetric_validation`, references in `sop_21_CFR_part_11` | Draft |
| WP1 | Scope and classification: intended use, Part 11 scope, records | QMS F-CS-01 and F-CS-02 rows, Risk Management Plan §1.2.1.5 | Draft |
| WP2 | Requirements (URS / functional spec with IDs) | `docs/validation/` | Open |
| WP3 | Risk assessment (FMEA, both ways of working) | QMS Risk Table FMEA (SYS-004 section), F-CS-03 | Open |
| WP4 | Component assessments: PKNCA, aNCA, R and dependencies | Validation file | Open |
| WP5 | Validation plan (approved before execution) | `docs/validation/` → QMS | Open |
| WP6 | Installation verification on the validation workstation (`v1.0.0-rc.1`) | Validation file | Open |
| WP7 | Dosimetric validation: analytical simulation, manual cross-validation, legacy comparison against Excel/NUKFIT | Validation record per SOP Dosimetric Validation §6.1 | Open |
| WP8 | GUI validation: equivalence with the script, end-to-end tests, reproducibility, two operators | Validation file | Open |
| WP9 | Part 11 / data-integrity tests | Validation file | Open |
| WP10 | Software quality: unit tests, coverage, traceability matrix | Validation file | Open |
| WP11 | Procedural controls: WI PK analysis, analysis record, peer review, training | QMS | Open |
| WP12 | Release: validation summary, FRM-CSV-CSA record, F-CS-04, Asset Register, tag `v1.0.0` | QMS `records/21_cfr_part_11_it_security_records/` | Open |

Order: WP0 and WP1 → WP2 → WP3 → WP5 (WP4 and the code preparation alongside) → tag
`v1.0.0-rc.1` → WP6 → WP7–WP10 → deviations closed → WP11 → WP12.

## Open decisions

| # | Decision | Status |
|---|---|---|
| D1 | SOP Dosimetric Validation: PK analysis tools validated on reference datasets instead of phantoms | Wording drafted (WP0), approval by QMO (owner) and CSO (reviewer) |
| D2 | SYS-004 free in F-CS-01 and the Software Catalogue | Checked 02-Nov-2026: not used on `main`; SYS-005 is reserved by the CAR030 draft (PR #211) |
| D3 | aNCA version: credit the Roche report (0.1.0.9004) for CRAN 0.1.0, or upgrade before the release candidate | Open |
| D4 | README claim "same version as the Atorus OpenVal release" for PKNCA | Open, not confirmed |
| D5 | Historical study for the legacy comparison (who runs it, which study) | Open |
| D6 | Usage estimates for the Risk Management Plan (users, usages per year) | Proposed in WP1, to be confirmed |
