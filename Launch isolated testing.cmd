@echo off
setlocal
set "result=1"
if not defined LOCALAPPDATA goto error
if exist "%~dp0Pixel Art Studio.exe" (
  "%~dp0Pixel Art Studio.exe" --path "%~dp0." --log-file "%TEMP%\Pixel-Art-Studio-testing-%RANDOM%.log" -- --owner-test
) else (
  "%~dp0.tools\Godot_v4.5.2-stable_win64.exe" --path "%~dp0." --log-file "%TEMP%\Pixel-Art-Studio-testing-%RANDOM%.log" -- --owner-test
)
set "result=%errorlevel%"
if not "%result%"=="0" goto error
exit /b 0

:error
echo The test studio could not start or did not close normally.
echo Check that the full ZIP is extracted and your local folders are writable.
pause
exit /b %result%
