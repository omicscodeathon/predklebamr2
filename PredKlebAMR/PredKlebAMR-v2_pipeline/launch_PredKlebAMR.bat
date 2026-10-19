@echo off
TITLE PredKlebAMR Edge Node Launcher
COLOR 0A

:: Resolve current folder directory
cd /d "%~dp0"

echo =======================================================
echo    PREDKLEBAMR EDGE NODE - AUTOMATED LAUNCHER
echo =======================================================
echo.
echo Searching for R installation on your Windows system...

:: 1. Check if Rscript is directly accessible in System PATH
where Rscript >nul 2>&1
if %ERRORLEVEL% EQU 0 (
    set "RSCRIPT_BIN=Rscript"
    goto RUN_APP
)

:: 2. Search in Standard Program Files Directory (64-bit)
for /d %%D in ("C:\Program Files\R\R-*") do (
    if exist "%%D\bin\x64\Rscript.exe" (
        set "RSCRIPT_BIN=%%D\bin\x64\Rscript.exe"
    ) else if exist "%%D\bin\Rscript.exe" (
        set "RSCRIPT_BIN=%%D\bin\Rscript.exe"
    )
)

if defined RSCRIPT_BIN goto RUN_APP

:: 3. Search in User AppData Directory (Non-admin installations)
for /d %%D in ("%LOCALAPPDATA%\Programs\R\R-*") do (
    if exist "%%D\bin\x64\Rscript.exe" (
        set "RSCRIPT_BIN=%%D\bin\x64\Rscript.exe"
    ) else if exist "%%D\bin\Rscript.exe" (
        set "RSCRIPT_BIN=%%D\bin\Rscript.exe"
    )
)

if defined RSCRIPT_BIN goto RUN_APP

:: 4. If Rscript is still not found, notify user
COLOR 0C
echo.
echo [ERROR] R installation was not found on this system!
echo Please download and install R for Windows from:
echo https://cran.r-project.org/bin/windows/base/
echo.
pause
exit /b 1

:RUN_APP
echo Found R executable at: "%RSCRIPT_BIN%"
echo Starting local web dashboard...
echo Please do not close this window while using the application.
echo.

"%RSCRIPT_BIN%" -e "req_pkgs <- c('shiny', 'bslib', 'shinyWidgets', 'processx', 'base64enc'); new_pkgs <- req_pkgs[!(req_pkgs %%in%% installed.packages()[,'Package'])]; if(length(new_pkgs)) install.packages(new_pkgs, repos='https://cloud.r-project.org'); shiny::runApp('app.R', launch.browser = TRUE)"

pause
