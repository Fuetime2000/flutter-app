# Fix Flutter Project Script

# Step 1: Backup important files
$backupDir = "$env:USERPROFILE\fuetime_backup_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
$importantFiles = @(
    "lib",
    "pubspec.yaml",
    "assets",
    "android\app\src\main\res",
    "android\app\src\main\AndroidManifest.xml",
    "ios\Runner\Info.plist",
    "ios\Runner.xcodeproj\project.pbxproj"
)

Write-Host "Creating backup at $backupDir" -ForegroundColor Cyan
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null

foreach ($file in $importantFiles) {
    $source = ".\$file"
    $destination = "$backupDir\$file"
    
    if (Test-Path $source) {
        $destDir = Split-Path -Parent $destination
        if (!(Test-Path $destDir)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        Copy-Item -Path $source -Destination $destination -Recurse -Force
    }
}

# Step 2: Create a new Flutter project
$tempDir = "$env:TEMP\fuetime_temp_$(Get-Random)"
Write-Host "Creating new Flutter project in $tempDir" -ForegroundColor Cyan

# Create and initialize new Flutter project
flutter create --platforms=android,ios -t app $tempDir

# Step 3: Copy new project structure
Write-Host "Copying new project structure..." -ForegroundColor Cyan

# Copy only necessary files from new project
$newProjectFiles = @(
    "android\app\build.gradle",
    "android\build.gradle",
    "android\gradle",
    "android\gradle.properties",
    "android\settings.gradle",
    "ios"
)

foreach ($file in $newProjectFiles) {
    $source = "$tempDir\$file"
    $destination = ".\$file"
    
    if (Test-Path $source) {
        $destDir = Split-Path -Parent $destination
        if (!(Test-Path $destDir)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        
        if (Test-Path -Path $destination -PathType Container) {
            Remove-Item -Path $destination -Recurse -Force
        }
        
        Copy-Item -Path $source -Destination $destination -Recurse -Force
    }
}

# Step 4: Clean up
Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue

# Step 5: Restore important files from backup
Write-Host "Restoring important files from backup..." -ForegroundColor Cyan

foreach ($file in $importantFiles) {
    $source = "$backupDir\$file"
    $destination = ".\$file"
    
    if (Test-Path $source) {
        $destDir = Split-Path -Parent $destination
        if (!(Test-Path $destDir)) {
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        }
        
        if (Test-Path -Path $destination -PathType Container) {
            Remove-Item -Path $destination -Recurse -Force
        }
        
        Copy-Item -Path $source -Destination $destination -Recurse -Force
    }
}

# Step 6: Clean and get dependencies
Write-Host "Cleaning and getting dependencies..." -ForegroundColor Cyan
flutter clean
flutter pub get

Write-Host "`nProject has been fixed! Try running 'flutter run' again.`n" -ForegroundColor Green
Write-Host "A backup of your project is available at: $backupDir" -ForegroundColor Cyan
