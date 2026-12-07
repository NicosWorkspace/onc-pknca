@echo off
rem onc-pknca: check the PK workbook, prepare the data and start aNCA (R/run_workbook.R).
rem Keep this window open while working in aNCA; closing it stops the app.
setlocal
cd /d "%~dp0.."
title onc-pknca - aNCA (close this window to stop aNCA)

for /f "delims=" %%v in (VERSION) do set "ONC_VERSION=%%v"
call "%~dp0find-r.cmd"
if not defined RSCRIPT (
  echo R 4.6 was not found. Ask the system owner to install R 4.6.x ^(README.md, Quick start^).
  goto :fail
)
call "%~dp0r-env.cmd"
if defined ONC_PATH_PROBLEM (
  echo onc-pknca is in a folder whose name has special characters ^(e.g. umlauts^):
  echo   %CD%
  echo R cannot work from there. Ask the system owner to move onc-pknca to a folder such as
  echo C:\Oncosia\onc-pknca and to run launcher\install-shortcuts.cmd again.
  goto :fail
)

echo onc-pknca %ONC_VERSION%
echo R: %RSCRIPT%
"%RSCRIPT%" R/setup.R
if errorlevel 1 goto :fail
echo Checking the PK workbook and preparing the data ...
echo.
set "ONC_PKNCA_GUI=1"
"%RSCRIPT%" R/run_workbook.R
if errorlevel 1 goto :fail
exit /b 0

:fail
echo.
echo Press any key to close this window.
pause >nul
exit /b 1
