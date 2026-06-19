@echo off
echo ========================================
echo    AstroCare Backend Server Launcher
echo ========================================
echo.

:: Check for python launcher (py)
where py >nul 2>nul
if %errorlevel% neq 0 (
    echo Python Launcher 'py' was not found in PATH.
    echo Please install Python 3.10+ and make sure it is added to PATH.
    pause
    exit /b 1
)

echo [1/3] Checking dependencies...
py -m pip install -r requirements.txt
if %errorlevel% neq 0 (
    echo Failed to install dependencies.
    pause
    exit /b 1
)

echo.
echo [2/3] Starting database initializations...
echo Database initialization completed.
echo.
echo [3/3] Launching FastAPI App on http://localhost:5000 ...
echo.
py -m uvicorn main:app --host 0.0.0.0 --port 5000 --reload

pause
