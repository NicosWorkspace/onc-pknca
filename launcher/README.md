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

Prerequisite: R 4.6.x is installed and onc-pknca is in a folder without special characters
(e.g. `C:\Oncosia\onc-pknca`). The first start of **onc-pknca aNCA** installs the R packages
(5–20 minutes, needs internet); later starts only check them.

In Explorer, open the folder `launcher` of this checkout and **double-click
`install-shortcuts.cmd`**. A window shows the created shortcuts; press a key to close it.
(Double-clicking `install_shortcut.ps1` does not work: Windows opens `.ps1` files in an editor.)
From a terminal in the project folder, the same is:

```powershell
powershell -ExecutionPolicy Bypass -File launcher\install_shortcut.ps1
```

The shortcuts point to this folder; run the installer again after moving or re-cloning it.

## Files

| File | Purpose |
|---|---|
| `onc-pknca-anca.cmd` | finds R (`find-r.cmd`), prepares R's folders (`r-env.cmd`), checks and if needed installs the packages (`R/setup.R`), sets `ONC_PKNCA_GUI=1`, runs `R/run_workbook.R` |
| `r-env.cmd` | if the Windows user folder has special characters (e.g. an umlaut): R's home, temp, user library and cache in `.r-user\` of the project folder; stops with a message if the project folder itself has special characters |
| `find-r.cmd` | finds Rscript.exe of R 4.6: 4.6.1 first, else the newest 4.6.x (all-users or per-user install), else the R registered by the installer if 4.6.x, else `Rscript` on PATH |
| `open-pk-workbook.cmd` | creates the workbook from the template if missing and opens it |
| `install-shortcuts.cmd` | double-click installer: runs `install_shortcut.ps1` and shows the result |
| `install_shortcut.ps1` | creates both desktop shortcuts |
| `onc-pknca.ico`, `make_icon.ps1` | icon and the script that generated it |
