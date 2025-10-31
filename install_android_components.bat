@echo off
echo "Installing Android SDK components..."

REM Install Android Build Tools 36.1.0
echo "Installing Android Build Tools 36.1.0..."
"C:\Users\Admin\AppData\Local\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat" --verbose "build-tools;36.1.0"

REM Install Android Platform Tools
echo "Installing Android Platform Tools..."
"C:\Users\Admin\AppData\Local\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat" --verbose "platform-tools"

REM Install Android Platform 36
echo "Installing Android Platform 36..."
"C:\Users\Admin\AppData\Local\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat" --verbose "platforms;android-36"

echo "Android SDK components installation complete!"
pause
