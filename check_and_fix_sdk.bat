@echo off
echo Checking Android SDK installation...

if exist "C:\Users\Admin\AppData\Local\Android\Sdk\platform-tools\adb.exe" (
    echo ✓ ADB found at: C:\Users\Admin\AppData\Local\Android\Sdk\platform-tools\adb.exe
    echo.
    echo Testing ADB functionality...
    "C:\Users\Admin\AppData\Local\Android\Sdk\platform-tools\adb.exe" version
    if %errorlevel% equ 0 (
        echo ✓ ADB is working correctly
    ) else (
        echo ✗ ADB test failed - may need reinstallation
        goto :reinstall_sdk
    )
) else (
    echo ✗ ADB not found - SDK installation incomplete
    goto :reinstall_sdk
)

echo.
echo SDK check complete!
goto :end

:reinstall_sdk
echo.
echo Reinstalling Android SDK...
echo.

REM Clean up existing installation
if exist "C:\Users\Admin\AppData\Local\Android\Sdk" (
    echo Removing existing SDK...
    rmdir /s /q "C:\Users\Admin\AppData\Local\Android\Sdk"
)

REM Install Android SDK components
echo Installing Android SDK...
"C:\Users\Admin\AppData\Local\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat" --sdk_root="C:\Users\Admin\AppData\Local\Android\Sdk" "platform-tools" "build-tools;35.0.0" "platforms;android-35"

if %errorlevel% equ 0 (
    echo ✓ Android SDK installed successfully
) else (
    echo ✗ SDK installation failed
    echo Please check your internet connection and try again
)

:end
echo.
pause
