@echo off
setlocal
cd /d "%~dp0"
set "PROJECT=%~dp0."
set "GODOT="
if defined GODOT_EXE if exist "%GODOT_EXE%" set "GODOT=%GODOT_EXE%"
if not defined GODOT if exist "%~dp0Godot_v4.8-stable_win64.exe" set "GODOT=%~dp0Godot_v4.8-stable_win64.exe"
if not defined GODOT if exist "F:\godot\Godot_v4.8-stable_win64.exe" set "GODOT=F:\godot\Godot_v4.8-stable_win64.exe"
if not defined GODOT for /f "delims=" %%I in ('where godot.exe 2^>nul') do if not defined GODOT set "GODOT=%%I"
if not defined GODOT (
  echo Godot 4.8 not found. Set GODOT_EXE to the Godot executable path.
  pause
  exit /b 1
)
set "REV="
set "IMPORTED_REV="
for /f "delims=" %%I in ('git rev-parse HEAD 2^>nul') do set "REV=%%I"
if exist ".godot\play-imported-head.txt" set /p IMPORTED_REV=<".godot\play-imported-head.txt"
if defined REV if "%REV%"=="%IMPORTED_REV%" if exist ".godot\global_script_class_cache.cfg" if exist ".godot\imported" goto launch
echo Preparing game assets...
"%GODOT%" --headless --editor --import --path "%PROJECT%"
if errorlevel 1 (
  echo Asset preparation failed.
  pause
  exit /b 1
)
if defined REV >".godot\play-imported-head.txt" echo %REV%
:launch
start "" "%GODOT%" --path "%PROJECT%" %*
exit /b 0
