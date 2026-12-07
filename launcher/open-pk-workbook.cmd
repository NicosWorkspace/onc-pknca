@echo off
rem onc-pknca: open the PK workbook (data-raw\study\PK_workbook.xlsx) in Excel.
rem The first time, it is created from the template templates\pk_lab_workbook.xlsx.
setlocal
cd /d "%~dp0.."
set "WB=data-raw\study\PK_workbook.xlsx"
if not exist "data-raw\study" mkdir "data-raw\study"
if not exist "%WB%" (
  copy /y "templates\pk_lab_workbook.xlsx" "%WB%" >nul
  if errorlevel 1 (
    echo The template could not be copied. Ask the system owner.
    pause
    exit /b 1
  )
)
start "" "%WB%"
