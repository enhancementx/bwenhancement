@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"

set "REMOTE=https://github.com/enhancementx/bwenhancement.git"
set "BRANCH=main"

echo.
echo  Enhancement.gg - GitHub uploader
 echo Target: %REMOTE%
echo  Conflict policy: keep local project files when the same file changed remotely.
echo.

where git >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Git is not installed or is not in PATH.
    echo Install Git for Windows, then run this file again.
    goto :failed
)

where powershell >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Windows PowerShell was not found. Cannot rebuild the manifest.
    goto :failed
)

if not exist ".git" (
    git init
    if errorlevel 1 goto :failed
)

rem Recover from the unfinished merge left by the previous uploader.
git rev-parse -q --verify MERGE_HEAD >nul 2>nul
if not errorlevel 1 (
    echo [INFO] An unfinished merge was found.
    echo [INFO] Aborting only that incomplete merge, then retrying safely.
    git merge --abort
    if errorlevel 1 (
        echo [ERROR] Git could not abort the unfinished merge automatically.
        echo Run "git status" and send its complete output.
        goto :failed
    )
)

rem Stop rather than accidentally operating during another Git operation.
git status --porcelain=v1 >nul 2>nul
if errorlevel 1 goto :failed

for /f "delims=" %%G in ('git rev-parse --git-path rebase-merge 2^>nul') do set "REBASE_MERGE=%%G"
for /f "delims=" %%G in ('git rev-parse --git-path rebase-apply 2^>nul') do set "REBASE_APPLY=%%G"
if defined REBASE_MERGE if exist "%REBASE_MERGE%" (
    echo [ERROR] A rebase is still in progress. Run "git status" and resolve or abort it first.
    goto :failed
)
if defined REBASE_APPLY if exist "%REBASE_APPLY%" (
    echo [ERROR] A rebase or am operation is still in progress. Run "git status" first.
    goto :failed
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

echo.
echo [INFO] Rebuilding the download manifest ...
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
    echo [INFO] No local source changes to commit.
)

echo.
echo [INFO] Fetching the current GitHub branch ...
git fetch origin
if errorlevel 1 goto :fetchfailed

git show-ref --verify --quiet "refs/remotes/origin/%BRANCH%"
if errorlevel 1 goto :push

git merge-base HEAD "origin/%BRANCH%" >nul 2>nul
if errorlevel 1 (
    echo [INFO] Local and remote histories are unrelated.
    echo [INFO] Combining them; local files win only where the same path conflicts.
    git merge --no-edit --allow-unrelated-histories -X ours "origin/%BRANCH%"
) else (
    echo [INFO] Merging remote changes; local files win only where the same path conflicts.
    git merge --no-edit -X ours "origin/%BRANCH%"
)
if errorlevel 1 goto :mergefailed

:push
echo.
echo [INFO] Pushing to %REMOTE% ...
git push -u origin %BRANCH%
if errorlevel 1 goto :pushfailed

echo.
echo [SUCCESS] Repository upload completed.
pause
exit /b 0

:fetchfailed
echo.
echo [ERROR] Could not fetch from GitHub.
echo Check your internet connection and GitHub authentication.
goto :failed

:mergefailed
echo.
echo [ERROR] Git still found a conflict it could not resolve automatically.
echo No force-push was performed. Run "git status" and send the complete output.
goto :failed

:pushfailed
echo.
echo [ERROR] Push failed after fetch and merge.
echo Check GitHub write access, then run this uploader again.
goto :failed

:failed
echo.
echo [ERROR] Upload did not complete. No success was reported.
pause
exit /b 1
