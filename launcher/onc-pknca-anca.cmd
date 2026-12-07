@echo off
rem onc-pknca: check the PK workbook, prepare the data and start aNCA (R/run_workbook.R).
rem Keep this window open while working in aNCA; closing it stops the app.
setlocal
cd /d "%~dp0.."
title onc-pknca - aNCA (close this window to stop aNCA)

set "RSCRIPT="
for /f "delims=" %%v in (VERSION) do set "ONC_VERSION=%%v"
if exist "C:\Program Files\R\R-4.6.1\bin\Rscript.exe" set "RSCRIPT=C:\Program Files\R\R-4.6.1\bin\Rscript.exe"
if not defined RSCRIPT for /f "delims=" %%r in ('where Rscript 2^>nul') do if not defined RSCRIPT set "RSCRIPT=%%r"
if not defined RSCRIPT (
  echo R was not found. Ask the system owner to install R 4.6.1 ^(README.md, Quick start^).
  pause
  exit /b 1
)

echo onc-pknca %ONC_VERSION%
echo Checking the PK workbook and preparing the data ...
echo.
set "ONC_PKNCA_GUI=1"
"%RSCRIPT%" R/run_workbook.R
if errorlevel 1 (
  echo.
  echo Press any key to close this window.
  pause >nul
)
