# Headless Windows CLI environment helper for P&O Clinical Studio (no Android Studio)
# Usage in PowerShell: . .\scripts\env.ps1

if (-not $env:JAVA_HOME)        { $env:JAVA_HOME        = "E:\dev\jdk17" }
if (-not $env:ANDROID_HOME)     { $env:ANDROID_HOME     = "E:\dev\android-sdk" }
if (-not $env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT = "E:\dev\android-sdk" }
if (-not $env:FLUTTER_ROOT)     { $env:FLUTTER_ROOT     = "E:\dev\flutter" }
if (-not $env:PUB_CACHE)        { $env:PUB_CACHE        = "E:\dev\pub-cache" }
if (-not $env:GRADLE_USER_HOME) { $env:GRADLE_USER_HOME = "E:\dev\gradle-home" }

$toolPaths = @(
  "$env:JAVA_HOME\bin",
  "$env:FLUTTER_ROOT\bin",
  "$env:ANDROID_HOME\cmdline-tools\latest\bin",
  "$env:ANDROID_HOME\platform-tools"
)
$current = $env:PATH -split ';'
$prepend = $toolPaths | Where-Object { (Test-Path $_) -and ($current -notcontains $_) }
if ($prepend.Count -gt 0) {
  $env:PATH = ($prepend -join ';') + ';' + $env:PATH
}

Write-Output "P&O Clinical Studio CLI environment active."
Write-Output "  JAVA_HOME=$env:JAVA_HOME"
Write-Output "  ANDROID_HOME=$env:ANDROID_HOME"
Write-Output "  FLUTTER_ROOT=$env:FLUTTER_ROOT"
