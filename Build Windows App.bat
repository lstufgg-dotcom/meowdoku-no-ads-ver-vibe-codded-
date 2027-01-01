@echo off
setlocal
cd /d "%~dp0"

set "FLUTTER="
where flutter >nul 2>nul
if not errorlevel 1 set "FLUTTER=flutter"

if not defined FLUTTER if exist "%LOCALAPPDATA%\Programs\flutter_sdk\flutter\bin\flutter.bat" set "FLUTTER=%LOCALAPPDATA%\Programs\flutter_sdk\flutter\bin\flutter.bat"

if not defined FLUTTER (
  echo Flutter was not found. Install Flutter or add it to PATH, then try again.
  goto failed
)

call "%FLUTTER%" pub get
if errorlevel 1 goto requirements

call "%FLUTTER%" build windows --release
if errorlevel 1 goto requirements

echo.
echo Build complete. Launch:
echo build\windows\x64\runner\Release\cat_regions.exe
echo Keep the entire Release folder together when sharing the app.
pause
exit /b 0

:requirements
echo.
echo Check that Visual Studio's Desktop development with C++ workload is installed.
echo If Flutter reports that symlink support is required, enable Windows Developer Mode.

:failed
echo.
pause
exit /b 1
