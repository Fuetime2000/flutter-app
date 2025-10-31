@echo off
echo ========================================
echo FUETIME APP - ENVIRONMENT FIX SCRIPT
echo ========================================
echo.

echo Step 1: Checking Git installation...
where git >nul 2>&1
if %errorlevel% neq 0 (
    echo ✗ Git not found in PATH
    echo Please install Git from: https://git-scm.com/download/win
    echo After installation, restart your command prompt
    goto :flutter_check
) else (
    echo ✓ Git found: 
    git --version
)

:flutter_check
echo.
echo Step 2: Checking Flutter SDK...
where flutter >nul 2>&1
if %errorlevel% neq 0 (
    echo ✗ Flutter SDK not found in PATH
    echo.
    echo Please install Flutter SDK:
    echo 1. Download from: https://flutter.dev/docs/get-started/install/windows
    echo 2. Extract to: C:\src\flutter
    echo 3. Add to PATH: C:\src\flutter\bin
    echo 4. Run: flutter doctor
    goto :android_check
) else (
    echo ✓ Flutter found:
    flutter --version
)

:android_check
echo.
echo Step 3: Checking Android SDK...
if exist "C:\Users\Admin\AppData\Local\Android\Sdk\platform-tools\adb.exe" (
    echo ✓ Android SDK found
    echo Testing ADB...
    "C:\Users\Admin\AppData\Local\Android\Sdk\platform-tools\adb.exe" version >nul 2>&1
    if %errorlevel% equ 0 (
        echo ✓ ADB is working
    ) else (
        echo ✗ ADB not working - reinstalling...
        call :reinstall_android_sdk
    )
) else (
    echo ✗ Android SDK incomplete - installing...
    call :install_android_sdk
)

echo.
echo Step 4: Running Flutter Doctor...
flutter doctor

echo.
echo Environment check complete!
echo If you see any issues above, please fix them and run this script again.
echo.
pause
goto :eof

:install_android_sdk
echo Installing Android SDK...
if exist "C:\Users\Admin\AppData\Local\Android\Sdk" (
    rmdir /s /q "C:\Users\Admin\AppData\Local\Android\Sdk"
)

REM Note: This requires Android SDK command line tools to be pre-installed
echo Please ensure Android SDK command line tools are installed first
echo Then run: sdkmanager "platform-tools" "build-tools;35.0.0" "platforms;android-35"
goto :eof

:reinstall_android_sdk
echo Reinstalling Android SDK...
if exist "C:\Users\Admin\AppData\Local\Android\Sdk" (
    rmdir /s /q "C:\Users\Admin\AppData\Local\Android\Sdk"
)
echo Please reinstall Android SDK command line tools and platform tools
goto :eof
