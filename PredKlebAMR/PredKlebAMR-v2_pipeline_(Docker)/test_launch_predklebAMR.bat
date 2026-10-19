@echo off
SETLOCAL EnableDelayedExpansion
TITLE PredKlebAMR v2.0 Local Test Launcher
SET IMAGE_NAME=predklebamr:v2.0
SET CONTAINER_NAME=predklebamr_app
SET TARGET_CONTAINER_PORT=3838

ECHO ==========================================================
ECHO 🚀 Testing PredKlebAMR v2.0 Local Launcher
ECHO ==========================================================

:: 1. Verify Docker Engine is active
docker info >nul 2>&1
IF %ERRORLEVEL% NEQ 0 (
    ECHO ❌ ERROR: Docker Desktop is not running.
    ECHO Please start Docker Desktop and double-click this launcher again.
    PAUSE
    EXIT /B 1
)

:: 2. Forcefully remove any existing container instance (running or stopped)
ECHO 🧹 Cleaning up any existing container instance (%CONTAINER_NAME%)...
docker rm -f %CONTAINER_NAME% >nul 2>&1

:: 3. Try launching on port 8080, falling back to 8081 or 3839 if occupied
SET HOST_PORT=8080
ECHO ⚙️ Attempting to launch container on host port !HOST_PORT!...

docker run -d ^
  --name %CONTAINER_NAME% ^
  -p !HOST_PORT!:%TARGET_CONTAINER_PORT% ^
  --restart unless-stopped ^
  %IMAGE_NAME% >nul 2>&1

IF %ERRORLEVEL% NEQ 0 (
    ECHO ⚠️ Port 8080 is allocated. Trying fallback port 8081...
    SET HOST_PORT=8081
    docker rm -f %CONTAINER_NAME% >nul 2>&1
    
    docker run -d ^
      --name %CONTAINER_NAME% ^
      -p !HOST_PORT!:%TARGET_CONTAINER_PORT% ^
      --restart unless-stopped ^
      %IMAGE_NAME% >nul 2>&1
)

IF %ERRORLEVEL% NEQ 0 (
    ECHO ⚠️ Port 8081 is allocated. Trying fallback port 3839...
    SET HOST_PORT=3839
    docker rm -f %CONTAINER_NAME% >nul 2>&1
    
    docker run -d ^
      --name %CONTAINER_NAME% ^
      -p !HOST_PORT!:%TARGET_CONTAINER_PORT% ^
      --restart unless-stopped ^
      %IMAGE_NAME%
)

IF %ERRORLEVEL% NEQ 0 (
    ECHO ❌ ERROR: Failed to bind to any available host port (8080, 8081, 3839).
    PAUSE
    EXIT /B 1
)

:: 4. Pause for Shiny server boot
ECHO ✅ Container running successfully!
ECHO ⏳ Waiting 3 seconds for R Shiny server initialization...
TIMEOUT /T 3 >nul

:: 5. Attempt Shell Launch & Display Direct Access URL
SET "APP_URL=http://localhost:!HOST_PORT!"

ECHO ==========================================================
ECHO 🔗 DASHBOARD URL: %APP_URL%
ECHO ==========================================================
ECHO (If your browser does not open automatically, Ctrl+Click or
ECHO  copy and paste the link above into Chrome / Edge / Firefox)
ECHO ==========================================================

:: Shell trigger using explicit empty title parameter
start "" "%APP_URL%"

:: Keep window open briefly so the user can read or click the link if needed
TIMEOUT /T 5

ENDLOCAL
EXIT
