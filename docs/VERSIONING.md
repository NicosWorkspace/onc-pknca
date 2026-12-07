# Versioning and releases

onc-pknca uses `MAJOR.MINOR.PATCH`. The levels match the change levels of SOP 21 CFR Part 11
§6.5.6.4, so a version number tells which action a change requires once onc-pknca is a validated
computerized system (SYS-004). The system consists of the onc-pknca code and its locked
components (R, PKNCA, aNCA and their dependencies in `renv.lock`).

## Change levels

| Level | onc-pknca change | Minimum action (SOP §6.5.6.4) |
|---|---|---|
| **Major** (1.x → 2.0) | Change of method or intended use: new calculation model, new input type or matrix, new nuclide workflow, fundamental change of the GUI workflow; major version change of a component | Impact assessment; update of F-CS-01 and the risk assessment; full repetition of the CSV/CSA and the dosimetric validation |
| **Minor** (1.0 → 1.1) | Change of a GxP-relevant function (decay correction, counts conversion, dose, BLQ rules, NCA settings, urine, B:P ratio, exports), new parameter, new default in `config/config.yml`; minor version change of a component (e.g. PKNCA 0.12 → 0.13, aNCA 0.1 → 0.2, R 4.6 → 4.7) | Impact assessment based on `NEWS.md`; regression on the reference datasets (scripted and GUI); update of F-CS-01 |
| **Patch** (1.0.0 → 1.0.1) | Documentation, tests, templates, logging, refactoring with identical outputs; patch version change of a component | Impact assessment; unit tests and a check that outputs are byte-identical; regression as for minor if a GxP-relevant function is affected |

Any change of `renv.lock` is a component change and is classified by the table. If several
components change, the highest level applies.

## Files

* `VERSION`: the version, single source of truth.
* `NEWS.md`: release notes; each release states its change level and whether GxP-relevant
  functions are affected.
* Git tag `v<version>` (annotated) on the release commit.

## Release process

1. Bump `VERSION` and add the `NEWS.md` entry in the same pull request as the change.
2. Review and merge to `main` (pull request, no direct pushes).
3. Under validation: tag a release candidate `v1.1.0-rc.1` (with `VERSION` = `1.1.0-rc.1`) and run
   the regression or validation on exactly that commit.
4. After approval of the change impact assessment (F-CS-05) and, where required, the validation:
   set `VERSION` to the final version, tag `v1.1.0` and push the tag.
5. Update the installed version in the Hardware and Software Asset Register.

0.x releases are the test setup and are not validated. The first validated release is 1.0.0.

## Release status in the run records

`run_info_*.txt` (scripted runs) and `run_info_anca_*.txt` (aNCA GUI sessions started with
`R/start_anca.R`) state the version, the release status and who ran the analysis:

| Status | Meaning |
|---|---|
| `RELEASE v1.0.0 (check against ... F-CS-01)` | Clean working tree, commit tagged `v<VERSION>`; usable for GxP work if within the validated version range |
| `RELEASE CANDIDATE v1.1.0-rc.1` | For validation runs only |
| `RELEASE v0.x (0.x test setup, not validated)` | Test setup |
| `NOT A RELEASE (...)` | Untagged commit, uncommitted changes, no git or no `VERSION`; not for GxP work |
