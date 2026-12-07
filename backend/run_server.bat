:: Start the server
@echo off
echo.
echo [INFO] Checking for existing process on port 8000...

:: Kill any existing process using port 8000
for /f "tokens=5" %%a in ('netstat -ano ^| findstr :8000') do (
    echo [INFO] Killing existing process PID %%a on port 8000
    taskkill /PID %%a /F >nul 2>&1
)

echo [INFO] Starting server at http://localhost:8000
echo [INFO] Press Ctrl+C to stop
echo ============================================
echo.

uvicorn main:app --host 0.0.0.0 --port 8000 --reload

pause
