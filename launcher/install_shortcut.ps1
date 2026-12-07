# Creates the desktop shortcuts
#   "onc-pknca PK workbook"  opens data-raw\study\PK_workbook.xlsx in Excel (created from the template once)
#   "onc-pknca aNCA"         checks the workbook, prepares the data and starts aNCA (R/run_workbook.R)
# Run once per user and checkout: double-click launcher\install-shortcuts.cmd (double-clicking this
# .ps1 file only opens it in an editor), or in a terminal:
#   powershell -ExecutionPolicy Bypass -File launcher\install_shortcut.ps1
# The shortcuts point to this checkout; run the script again after moving the folder.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$icon = Join-Path $PSScriptRoot "onc-pknca.ico"
$version = (Get-Content (Join-Path $root "VERSION") -TotalCount 1).Trim()
$desktop = [Environment]::GetFolderPath("Desktop")
$shell = New-Object -ComObject WScript.Shell

function New-Shortcut($name, $target, $description, $iconLocation, $windowStyle) {
  $path = Join-Path $desktop "$name.lnk"
  $lnk = $shell.CreateShortcut($path)
  $lnk.TargetPath = $target
  $lnk.WorkingDirectory = $root
  $lnk.IconLocation = $iconLocation
  $lnk.Description = $description
  $lnk.WindowStyle = $windowStyle
  $lnk.Save()
  "Created $path"
}

# Excel's own icon for the workbook shortcut if Excel is installed, else the onc-pknca icon.
$excel = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\excel.exe" -ErrorAction SilentlyContinue).'(default)'
$wbIcon = if ($excel -and (Test-Path $excel)) { "$excel,1" } else { "$icon,0" }

New-Shortcut "onc-pknca PK workbook" (Join-Path $PSScriptRoot "open-pk-workbook.cmd") `
  "onc-pknca $version - open the PK workbook" $wbIcon 7
New-Shortcut "onc-pknca aNCA" (Join-Path $PSScriptRoot "onc-pknca-anca.cmd") `
  "onc-pknca $version - check the PK workbook and start aNCA" "$icon,0" 1
