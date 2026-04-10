@echo off
title Building BootNextManager.exe
echo ============================================
echo   Building BootNextManager.exe
echo ============================================
echo.

:: Check Admin
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [!] Requesting Administrator privileges...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

:: Install ps2exe if not present
echo [1/3] Checking ps2exe module...
powershell -NoProfile -Command "if (-not (Get-Module -ListAvailable -Name ps2exe)) { Install-Module ps2exe -Force -Scope CurrentUser; Write-Host '[OK] ps2exe installed' } else { Write-Host '[OK] ps2exe already installed' }"

:: Compile
echo.
echo [2/3] Compiling BootNextManager.ps1 to EXE...
powershell -NoProfile -Command "Invoke-ps2exe -InputFile '%~dp0BootNextManager.ps1' -OutputFile '%~dp0BootNextManager.exe' -NoConsole -RequireAdmin -Title 'UEFI BootNext Manager' -Description 'One-click UEFI boot target selector' -Company 'BootNextManager' -Version '1.0.0.0' -IconFile '%~dp0icon.ico' 2>$null; Invoke-ps2exe -InputFile '%~dp0BootNextManager.ps1' -OutputFile '%~dp0BootNextManager.exe' -NoConsole -RequireAdmin -Title 'UEFI BootNext Manager' -Description 'One-click UEFI boot target selector' -Company 'BootNextManager' -Version '1.0.0.0'"

echo.
if exist "%~dp0BootNextManager.exe" (
    echo [3/3] ========================================
    echo   SUCCESS: BootNextManager.exe created!
    echo   ========================================
    echo.
    echo   File: %~dp0BootNextManager.exe
    echo   Size: 
    for %%A in ("%~dp0BootNextManager.exe") do echo   %%~zA bytes
    echo.
    echo   Just double-click the .exe to run.
    echo   It will auto-request Admin privileges.
) else (
    echo [ERROR] Build failed. Check errors above.
)

echo.
pause
