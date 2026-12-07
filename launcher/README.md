# Desktop shortcuts (Windows)

| Shortcut | What it does |
|---|---|
| **onc-pknca PK workbook** | Opens `data-raw\study\PK_workbook.xlsx` in Excel. The first time, the workbook is created from `templates\pk_lab_workbook.xlsx`. |
| **onc-pknca aNCA** | Runs `R/run_workbook.R`: checks the PK workbook, converts it, runs `R/preprocess.R` (→ `data/adnca.csv` and tables in `output/`), then `R/start_anca.R` (session record `output/run_info_anca_<UTC time>.txt`) and opens aNCA in the default browser with `data/adnca.csv` preloaded. |

The window "onc-pknca - aNCA" belongs to the running aNCA: **closing it stops aNCA**. If the
workbook has a problem, the window shows what to correct (sheet, subject, row) and waits for a
key press.

Only what is **saved** in the workbook is used. `data-raw\study\` is git-ignored: the workbook
never ends up in the repository. To start a new study, archive the workbook (Excel: Save a copy)
and clear the entries, or delete `data-raw\study\PK_workbook.xlsx`; the next double-click on
**onc-pknca PK workbook** creates an empty one.

## Install (once per user and checkout)

Prerequisite: the Quick start in the main README is done (R 4.6.1, `renv::restore()`).

```powershell
powershell -ExecutionPolicy Bypass -File launcher\install_shortcut.ps1
```

The shortcuts point to this folder; run the script again after moving or re-cloning it.

## Files

| File | Purpose |
|---|---|
| `onc-pknca-anca.cmd` | finds R 4.6.1 (else `Rscript` on PATH), sets `ONC_PKNCA_GUI=1`, runs `R/run_workbook.R` |
| `open-pk-workbook.cmd` | creates the workbook from the template if missing and opens it |
| `install_shortcut.ps1` | creates both desktop shortcuts |
| `onc-pknca.ico`, `make_icon.ps1` | icon and the script that generated it |
