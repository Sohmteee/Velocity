# Read version from pubspec.yaml
$pubspec = Get-Content pubspec.yaml
$versionLine = $pubspec | Select-String "version:"
$version = $versionLine.ToString().Split(":")[1].Trim().Split("+")[0]

Write-Host "Detected version: $version"

# Build Flutter App
Write-Host "Building Flutter App..."
flutter build windows --dart-define-from-file=.env
if ($LASTEXITCODE -ne 0) {
    Write-Host "Flutter build failed. Aborting." -ForegroundColor Red
    exit $LASTEXITCODE
}

# Build Installer
Write-Host "Building Installer..."
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DMyAppVersion="$version" installerscript.iss

Write-Host "Done! Installer created at installers\Velocity_Setup_v$version.exe"
