@echo off
rem onc-pknca: double-click this file to create the desktop shortcuts
rem "onc-pknca PK workbook" and "onc-pknca aNCA" (runs install_shortcut.ps1).
echo Creating the onc-pknca desktop shortcuts ...
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install_shortcut.ps1"
if errorlevel 1 (
  echo.
  echo The shortcuts could not be created - see the message above.
) else (
  echo.
  echo Done. The shortcuts are on your desktop.
)
echo.
echo Press any key to close this window.
pause >nul
