@echo off
setlocal DisableDelayedExpansion
title PowerShell File Organizer

set "SCRIPT=%~dp0Organizza-Download.ps1"
if not exist "%SCRIPT%" (
    echo ERRORE: Organizza-Download.ps1 non trovato.
    echo Conserva questo file BAT nella stessa cartella dello script.
    pause
    exit /b 1
)

if not "%~2"=="" (
    echo ERRORE: trascina una sola cartella per volta.
    pause
    exit /b 1
)

set "TARGET=%USERPROFILE%\Downloads"
if not "%~1"=="" set "TARGET=%~f1"

if not exist "%TARGET%\." (
    echo ERRORE: la cartella selezionata non esiste.
    echo "%TARGET%"
    pause
    exit /b 1
)

for %%I in ("%~dp0.") do set "LAUNCHER_DIR=%%~fI"
for %%I in ("%TARGET%\.") do set "TARGET=%%~fI"
if /I "%TARGET%"=="%LAUNCHER_DIR%" (
    echo ERRORE: la cartella dello script coincide con quella da organizzare.
    echo Sposta launcher, script e template in una cartella separata.
    pause
    exit /b 1
)

set "PS_EXE="
if exist "%ProgramFiles%\PowerShell\7\pwsh.exe" set "PS_EXE=%ProgramFiles%\PowerShell\7\pwsh.exe"
if defined PS_EXE goto run
where pwsh.exe >nul 2>nul
if not errorlevel 1 set "PS_EXE=pwsh.exe"
if defined PS_EXE goto run
set "PS_EXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS_EXE%" (
    echo ERRORE: PowerShell non trovato.
    pause
    exit /b 1
)

:run
echo Cartella da organizzare: "%TARGET%"
echo PowerShell: "%PS_EXE%"
echo.
"%PS_EXE%" -NoProfile -File "%SCRIPT%" -DownloadPath "%TARGET%"
set "RESULT=%ERRORLEVEL%"
echo.
if not "%RESULT%"=="0" echo Lo script ha restituito un errore: %RESULT%
pause
exit /b %RESULT%
