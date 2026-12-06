:: Start the server
echo.
echo [INFO] Starting server at http://localhost:8000
echo [INFO] Press Ctrl+C to stop
echo ============================================
echo.

uvicorn main:app --host 0.0.0.0 --port 8000 --reload

pause
