@echo off
setlocal EnableExtensions
title Build OfficeForge - GMTPC (Single Standalone EXE)

echo [1/4] Building Rust core (release)...
cargo build --manifest-path "rust_core\Cargo.toml" --release
if errorlevel 1 (
    echo [ERROR] Rust build failed!
    exit /b 1
)

echo [2/4] Analyzing Flutter project...
call flutter analyze
if errorlevel 1 (
    echo [ERROR] Flutter analyze failed!
    exit /b 1
)

echo [3/4] Building Flutter Windows (release)...
call flutter build windows --release
if errorlevel 1 (
    echo [ERROR] Flutter build failed!
    exit /b 1
)

if exist "rust_core\target\release\rust_core.dll" (
    copy /Y "rust_core\target\release\rust_core.dll" "build\windows\x64\runner\Release\rust_core.dll" >nul
)

echo [4/4] Packaging single standalone EXE into publish\OfficeForge-GMTPC.exe...
if not exist "publish" mkdir "publish"
if exist "scripts\make_sfx.ps1" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "scripts\make_sfx.ps1" -SourceDir "build\windows\x64\runner\Release" -OutputExe "publish\OfficeForge-GMTPC.exe"
    if errorlevel 1 (
        echo [ERROR] Standalone packaging failed!
        exit /b 1
    )
    echo.
    echo [DONE] Standalone EXE ready at: publish\OfficeForge-GMTPC.exe
) else (
    echo [INFO] scripts\make_sfx.ps1 not found; skipping SFX packaging.
    echo [DONE] Release build ready at: build\windows\x64\runner\Release\office_forge.exe
)

exit /b 0
