@echo off
setlocal
cd /d "%~dp0.."
set "engine=.tools\Godot_v4.5.1-stable_win64_console.exe"
if not exist "%engine%" set "engine=godot"
set "names=farm scene migration crop quality weather homes order fair_scene legacy estate network power pay claims autonomy estate_scene"
set "mode=sim"
set "options=--headless"
if /i "%~1"=="graphics" (
 set "names=scene fair_scene estate_scene performance"
 set "mode=render"
 set "options=--audio-driver Dummy"
)
set "APPDATA=%CD%\.tools\tests-%mode%-%USERNAME%"
set "LOCALAPPDATA=%APPDATA%"
if not exist "%APPDATA%" mkdir "%APPDATA%"
for %%T in (%names%) do (
 echo Test %%T
 "%engine%" --path . %options% --log-file "%APPDATA%\%%T.log" --script tests/%%T_test.gd
 if errorlevel 1 exit /b 1
 findstr /c:"SCRIPT ERROR:" "%APPDATA%\%%T.log" >nul
 if not errorlevel 1 exit /b 1
)
echo Tests complete
exit /b 0
