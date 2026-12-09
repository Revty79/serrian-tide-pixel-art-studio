@echo off
setlocal
set "studio=%~dp0"
set "engine=%studio%.tools\Godot_v4.5.2-stable_win64.exe"
if exist "%engine%" (
    start "" "%engine%" --path "%studio%." -- --artwork-home "%studio%build\development-profile"
    exit /b
)
where godot.exe >nul 2>nul
if not errorlevel 1 (
    start "" godot.exe --path "%studio%." -- --artwork-home "%studio%build\development-profile"
    exit /b
)
echo Godot 4 is required. See README.md for the exact setup and launch steps.
pause
