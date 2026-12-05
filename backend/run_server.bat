@echo off
cd /d "%~dp0"

echo ============================================
echo   KrishiMitra LiveKit Token Server
echo ============================================
echo.

:: Check if .env exists
if exist .env (
    echo [INFO] Loading .env file...
) else (
    echo [WARNING] .env file not found!
    echo         Please copy .env.example to .env and add your API keys.
    echo.
)

:: Check if requirements are installed
echo [INFO] Installing/updating dependencies...
pip install -r requirements.txt >nul 2>&1

:: Start the server
echo.
echo [INFO] Starting server at http://localhost:8000
echo [INFO] Press Ctrl+C to stop
echo ============================================
echo.

uvicorn main:app --host 0.0.0.0 --port 8000 --reload

pause
