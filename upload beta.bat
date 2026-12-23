@echo off
setlocal EnableExtensions
title Upload Beta Flutter (OfficeForge - GMTPC)

set "EXE_PATH=publish\OfficeForge-GMTPC.exe"
if not exist "%EXE_PATH%" (
    echo [INFO] %EXE_PATH% not found, running build.bat first...
    call build.bat
    if errorlevel 1 exit /b 1
)

if exist "scripts\upload_beta_s3.ps1" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "scripts\upload_beta_s3.ps1" -FilePath "%EXE_PATH%" -Owner "ghostminhtoan" -Repo "quickoffice-GMTPC" -Tag "beta-flutter" -ReleaseName "beta flutter" -AssetName "OfficeForge-GMTPC.exe"
    exit /b %ERRORLEVEL%
) else (
    echo [ERROR] scripts\upload_beta_s3.ps1 not found!
    exit /b 1
)
