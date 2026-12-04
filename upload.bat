@echo off
setlocal EnableExtensions
cd /d "%~dp0"

set "REMOTE=https://github.com/enhancementx/bwenhancement.git"
set "BRANCH=main"

echo.
echo  Enhancement.gg - GitHub uploader
echo  Target: %REMOTE%
echo.

where git >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Git is not installed or is not in PATH.
    echo Install Git for Windows, then run this file again.
    pause
    exit /b 1
)

where powershell >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Windows PowerShell was not found. Cannot bump version.txt.
    pause
    exit /b 1
)

if not exist ".git" (
    git init
    if errorlevel 1 goto :failed
)

git branch -M %BRANCH%
if errorlevel 1 goto :failed

git remote get-url origin >nul 2>nul
if errorlevel 1 (
    git remote add origin %REMOTE%
) else (
    git remote set-url origin %REMOTE%
)
if errorlevel 1 goto :failed

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build_manifest.ps1"
if errorlevel 1 goto :failed

powershell -NoProfile -ExecutionPolicy Bypass -Command "$p='version.txt'; $v=0; if (Test-Path $p) { [void][int]::TryParse((Get-Content -Raw $p).Trim(), [ref]$v) }; Set-Content -Path $p -Value ($v + 1) -NoNewline -Encoding ASCII"
if errorlevel 1 goto :failed

git add -A
if errorlevel 1 goto :failed

git diff --cached --quiet
if errorlevel 2 goto :failed
if errorlevel 1 (
    git commit -m "Update Enhancement.gg sources"
    if errorlevel 1 goto :failed
) else (
    echo [INFO] No source changes to commit.
)

echo.
echo Pushing to %REMOTE% ...
git push -u origin %BRANCH%
if errorlevel 1 goto :pushfailed

echo.
echo [SUCCESS] Repository upload completed.
echo You can now run the raw init.lua from enhancementx/bwenhancement.
pause
exit /b 0

:pushfailed
echo.
echo [ERROR] Push failed.
echo Check that the GitHub repository exists, is empty on first upload,
echo and that Git is authenticated as enhancementx with write access.
pause
exit /b 1

:failed
echo.
echo [ERROR] A Git or version update command failed. No success was reported.
pause
exit /b 1
