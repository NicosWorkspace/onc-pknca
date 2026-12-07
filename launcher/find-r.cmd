@echo off
rem onc-pknca: find Rscript.exe of R 4.6 and return it in RSCRIPT (empty if not found).
rem Called by the launchers: call "%~dp0find-r.cmd"
rem Order: R 4.6.1 (the version in renv.lock), then the newest other R 4.6.x, in the all-users
rem (Program Files) and per-user (AppData\Local\Programs) install folders; then the R registered
rem by the R installer, if it is 4.6.x; then Rscript on PATH.
set "RSCRIPT="
set "R_MINOR=4.6"
for %%b in ("%ProgramFiles%\R" "%LOCALAPPDATA%\Programs\R") do (
  if not defined RSCRIPT if exist "%%~b\R-%R_MINOR%.1\bin\Rscript.exe" set "RSCRIPT=%%~b\R-%R_MINOR%.1\bin\Rscript.exe"
)
for %%b in ("%ProgramFiles%\R" "%LOCALAPPDATA%\Programs\R") do (
  if not defined RSCRIPT if exist "%%~b" for /f "delims=" %%d in ('dir /b /ad /o-n "%%~b\R-%R_MINOR%.*" 2^>nul') do (
    if not defined RSCRIPT if exist "%%~b\%%d\bin\Rscript.exe" set "RSCRIPT=%%~b\%%d\bin\Rscript.exe"
  )
)
for %%k in (HKLM HKCU) do (
  if not defined RSCRIPT for /f "tokens=2,*" %%a in ('reg query "%%k\SOFTWARE\R-core\R" /v InstallPath 2^>nul ^| findstr /i "InstallPath"') do (
    echo %%b| findstr /i /c:"R-%R_MINOR%." >nul && if exist "%%b\bin\Rscript.exe" set "RSCRIPT=%%b\bin\Rscript.exe"
  )
)
if not defined RSCRIPT for /f "delims=" %%r in ('where Rscript 2^>nul') do if not defined RSCRIPT set "RSCRIPT=%%r"
set "R_MINOR="
