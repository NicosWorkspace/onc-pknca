# onc-pknca release notes

Each release states its change level (Major / Minor / Patch, see
[docs/VERSIONING.md](docs/VERSIONING.md)) and whether GxP-relevant functions are affected
(SOP 21 CFR Part 11 §6.5.6.5). These notes are the release notes the change impact assessment
(F-CS-05) is based on.

## 0.2.0

Change level: Minor (new function: radionuclide list).
GxP-relevant functions affected: physical half-life used in the decay correction, the net injected
activity and the derived biological/effective t½ (source of the value). For Lu-177 the value is
unchanged (6.647 d) and the outputs are identical to 0.1.3. Under the 1.x rules, check this change
against "new nuclide workflow" (Major) in docs/VERSIONING.md.

* Radionuclide list `config/nuclides.csv`: physical half-lives of 23 nuclides used in
  theranostics (F-18, Sc-44, Sc-47, Cu-64, Cu-67, Ga-67, Ga-68, Y-90, Zr-89, Tc-99m, In-111,
  I-123, I-124, I-131, Tb-152, Tb-155, Tb-161, Lu-177, Pb-212, Bi-213, Ra-223, Ac-225, Th-227)
  from ICRP Publication 107 (2008), Table A.1, each with its page. Spot checks in
  `tests/testthat/test-nuclides.R`.
* PK workbook (layout version 2): the radionuclide (Subject!B6) is chosen from a list; t½phys and
  its source are shown next to it. One installation can be used for studies with different
  nuclides. Workbooks of layout version 1 (radionuclide typed as text) are still read.
* The half-life is always taken from `config/nuclides.csv` (workbook runs: the nuclide chosen in the
  workbook; scripted runs: `nuclide: name` in `config/config.yml`). A nuclide not in the list can
  still be given with `half_life` and `half_life_unit` in the configuration.
* `run_info_*.txt` state the source of the half-life and the MD5 of `config/nuclides.csv`.

Components: unchanged.

## 0.1.3

Change level: Patch (template texts, a crash fix for empty summaries; workbook layout version and
calculation outputs unchanged).
GxP-relevant functions affected: none.

* PK workbook, date and time cells: Excel recognises `06.02.2024 11:30` as a date only if Windows
  uses German regional settings; elsewhere (e.g. English) it stays text and the cell's check
  rejected it with a hint showing exactly that format. The hint (shown when a date cell is
  selected), the error message and the note on top of each sheet now say to type dates as
  year-month-day, e.g. `2024-02-06 11:30`, which Excel recognises in every regional format. The
  display stays `06.02.2024 11:30`. The workbook check in R names the same format.
* Workbooks created with an earlier version keep their old hints; typing year-month-day works in
  them too. A new workbook from the template has the new hints.
* Preprocessing stopped with "second argument must be a list" if no subject had both blood and
  plasma (e.g. a first test with one blood sample): the empty blood-to-plasma summary could not be
  written. Empty summaries are now written as tables with headers only (`summarise_by()`,
  `write_output()`). Results with data are unchanged.

Components: unchanged.

## 0.1.2

Change level: Patch (launcher, installation and messages; calculation outputs identical to 0.1.1).
GxP-relevant functions affected: none.

* Windows user folders with special characters (e.g. an umlaut in `C:\Users\<name>`): R 4.6 could
  not load renv there ("file name conversion problem"), so no package was available. In that case
  the aNCA launcher (`launcher/r-env.cmd`) now moves R's home, temp, user library and user cache
  folders to `.r-user\` in the onc-pknca folder (git-ignored). If the onc-pknca folder itself has
  special characters, the launcher says so instead of failing later.
* First start on a new PC: the aNCA launcher checks the installed packages against `renv.lock`
  (`R/setup.R`) and installs missing ones automatically. They come from the Posit Package Manager
  snapshot of CRAN on the date of `renv.lock` (2026-10-27), which has ready-made Windows packages
  of exactly the locked versions. Before, `renv::restore()` from CRAN tried to compile about 60
  packages from source, which fails without Rtools.
* A missing R package no longer ends with "Correct the PK workbook": the message says that the PC
  is not set up completely and that the workbook is not the problem.

Components: unchanged (locked: R 4.6.1, PKNCA 0.12.1, aNCA 0.1.0, renv 1.3.1); only the download
location used to install them changed.

## 0.1.1

Change level: Patch (launcher and documentation only; calculation outputs identical to 0.1.0).
GxP-relevant functions affected: none.

* `launcher/install-shortcuts.cmd`: double-click installer for the desktop shortcuts. Windows
  opens `.ps1` files in an editor on double-click, so `install_shortcut.ps1` could not be started
  that way.
* The aNCA launcher finds R 4.6.x (`launcher/find-r.cmd`): R 4.6.1 first, else the newest other
  4.6.x, in the all-users and per-user install folders, else the R registered by the installer,
  else `Rscript` on PATH. Before, only R 4.6.1 in `C:\Program Files\R` or `Rscript` on PATH was
  found, so e.g. R 4.6.2 was reported as "R was not found". The R version used is shown in the
  launcher window and, as before, recorded in every `run_info_*.txt`.

Components: unchanged (locked: R 4.6.1, PKNCA 0.12.1, aNCA 0.1.0, renv 1.3.1).

## 0.1.0

Change level: Minor (first versioned release of the test setup).
GxP-relevant functions affected: not applicable, 0.x is a test setup and not validated.

* PKNCA + aNCA test setup for radiopharmaceutical PK of gamma counter data (whole blood, plasma,
  urine after a single IV administration): preprocessing to ADNCA, scripted NCA, urine Ae/fe/CLr,
  blood-to-plasma ratio, headless aNCA compatibility check, unit tests with a hand-calculated
  reference subject.
* Input format for decay-corrected concentrations (kBq/mL vs. h) besides raw gamma counts.
* Rmax/TRmax for urine; documentation of inputs, parameters and formulas.
* AUC0-24 (partial AUC to `nca: partial_auc_end_h`, default 24 h) for blood and plasma, with the
  same C0 imputation as AUC0-t; not reported if the last sample is before the end time.
* Effective t½ next to the biological t½ (or the reverse without decay correction), derived from
  λz and the physical half-life.
* Whole blood-to-plasma AUC ratio per subject (AUC0-t, AUC0-24, AUC0-inf): `output/bp_auc_ratio.csv`.
* Versioning: `VERSION` file, these release notes, release tags `v<version>`.
* `run_info_*.txt` records the onc-pknca version, the release status and who ran the analysis.
* `R/start_anca.R` starts the aNCA GUI with `data/adnca.csv` preloaded and writes a session record
  with its MD5.
* Lab PK workbook `templates/pk_lab_workbook.xlsx` (up to 12 subjects; sheets Subject, Schedule,
  blood, plasma, urine; data entry only) with reader `R/lab_workbook.R` (plain-language checks)
  and the one-click workflow `R/run_workbook.R`: workbook -> checks -> `data/adnca.csv` -> aNCA.
  Net injected activity from syringe and residual readings; concentrations entered at sampling
  time and decay-corrected by the pipeline.
* Windows desktop shortcuts "onc-pknca PK workbook" and "onc-pknca aNCA" (`launcher/`).
* `ONC_PKNCA_CONFIG` selects the configuration file (study configuration generated from the
  workbook; `config/config.yml` stays unchanged); run records list the configuration file used.
* `R/preprocess.R` no longer stops when `data/adnca.xlsx` is open in Excel.

Components: R 4.6.1, PKNCA 0.12.1, aNCA 0.1.0, renv 1.3.1.
