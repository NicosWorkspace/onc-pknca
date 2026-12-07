@echo off
rem onc-pknca: prepare the environment for R. Called by the launchers after "cd" to the project
rem folder: call "%~dp0r-env.cmd"  -  sets ONC_PATH_PROBLEM=1 if the project folder itself has
rem special characters (R cannot be used from there).
rem
rem R 4.6 on Windows fails on user folders with characters outside ASCII (e.g. C:\Users\Schuerrle
rem written with u-umlaut): renv does not load ("file name conversion problem"). In that case R's
rem home, temp, user library and user cache/data/config folders are moved to .r-user\ in the
rem project folder (git-ignored). Windows' own variables (USERPROFILE, LOCALAPPDATA, TEMP) stay
rem unchanged, so the browser started for aNCA uses the normal user profile.
set "ONC_PATH_PROBLEM="
set "ONC_ROOT=%CD%"
powershell -NoProfile -Command "if ($env:ONC_ROOT -match '[^\x20-\x7E]') { exit 2 }; if (($env:USERPROFILE + $env:TEMP + $env:LOCALAPPDATA) -match '[^\x20-\x7E]') { exit 1 }; exit 0" >nul 2>&1
if errorlevel 2 (
  set "ONC_PATH_PROBLEM=1"
  goto :eof
)
if not errorlevel 1 goto :eof
set "ONC_RUSER=%ONC_ROOT%\.r-user"
for %%d in (tmp win-library cache data config) do if not exist "%ONC_RUSER%\%%d" mkdir "%ONC_RUSER%\%%d"
set "HOME=%ONC_RUSER%"
set "R_USER=%ONC_RUSER%"
set "TMPDIR=%ONC_RUSER%\tmp"
set "R_LIBS_USER=%ONC_RUSER%\win-library"
set "R_USER_CACHE_DIR=%ONC_RUSER%\cache"
set "R_USER_DATA_DIR=%ONC_RUSER%\data"
set "R_USER_CONFIG_DIR=%ONC_RUSER%\config"
echo Note: the Windows user folder has special characters; R uses %ONC_RUSER% instead.
