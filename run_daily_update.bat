@echo off
setlocal enabledelayedexpansion
chcp 65001 >nul
cd /d "%~dp0"
if not exist "logs" mkdir "logs"
echo [%date% %time%] Starting scheduled dashboard update... >> "logs\update.log"

set "PY_EXE="
set "PY_ARGS="
if defined MARKET_DASHBOARD_PYTHON (
    "%MARKET_DASHBOARD_PYTHON%" -c "import sys" >nul 2>&1 && set "PY_EXE=%MARKET_DASHBOARD_PYTHON%"
)
if not defined PY_EXE (
    for /f "delims=" %%P in ('dir /b /s "%APPDATA%\uv\python\cpython-*\python.exe" 2^>nul') do (
        if not defined PY_EXE (
            "%%P" -c "import sys" >nul 2>&1 && set "PY_EXE=%%P"
        )
    )
)
if not defined PY_EXE (
    for /f "delims=" %%P in ('dir /b /s "%LOCALAPPDATA%\Programs\Python\Python*\python.exe" 2^>nul') do (
        if not defined PY_EXE (
            "%%P" -c "import sys" >nul 2>&1 && set "PY_EXE=%%P"
        )
    )
)
if not defined PY_EXE (
    python -c "import sys" >nul 2>&1 && set "PY_EXE=python"
)
if not defined PY_EXE (
    py -3 -c "import sys" >nul 2>&1 && (
        set "PY_EXE=py"
        set "PY_ARGS=-3"
    )
)
if not defined PY_EXE (
    echo [%date% %time%] ERROR: No working Python executable found. >> "logs\update.log"
    exit /b 1
)

if exist ".git" (
    git fetch origin >> "logs\update.log" 2>&1
    git pull --rebase --autostash origin main >> "logs\update.log" 2>&1
)

"%PY_EXE%" %PY_ARGS% -u "scripts\update_daily.py" >> "logs\update.log" 2>&1
if %errorlevel% neq 0 (
    echo [%date% %time%] ERROR: update_daily.py failed with exit code %errorlevel%. >> "logs\update.log"
    exit /b %errorlevel%
)

echo [%date% %time%] Data update completed successfully. >> "logs\update.log"
if exist ".git" (
    git add data\ dist\ >> "logs\update.log" 2>&1
    git diff --cached --quiet
    if %errorlevel% neq 0 (
        git commit -m "chore: scheduled market data update (%date% %time%)" >> "logs\update.log" 2>&1
        git push origin main >> "logs\update.log" 2>&1
        if %errorlevel% neq 0 (
            echo [%date% %time%] Push rejected, rebasing and retrying once... >> "logs\update.log"
            git pull --rebase origin main >> "logs\update.log" 2>&1
            git push origin main >> "logs\update.log" 2>&1
            if %errorlevel% neq 0 (
                echo [%date% %time%] ERROR: git push still failed after rebase! >> "logs\update.log"
                exit /b 1
            )
        )
        echo [%date% %time%] Successfully pushed updated data to GitHub Pages. >> "logs\update.log"
    ) else (
        echo [%date% %time%] No data diff to push. >> "logs\update.log"
    )
)
