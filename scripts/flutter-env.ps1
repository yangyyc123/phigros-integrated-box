# Flutter toolchain environment (workdir-local caches, sandbox-safe).
$root = (Get-Location).Path

$env:FLUTTER_ROOT = Join-Path $root '.toolchain\flutter'
$env:FLUTTER_SKIP_UPDATE_CHECK = 'true'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'

# Redirect user dirs and package caches into the workspace.
$homeDir = Join-Path $root '.toolchain\home'
$appData = Join-Path $root '.toolchain\appdata\Roaming'
$localAppData = Join-Path $root '.toolchain\appdata\Local'
$pubCache = Join-Path $root '.toolchain\pub-cache'
$gradleHome = Join-Path $root '.toolchain\gradle-home'
$tmpDir = Join-Path $root '.toolchain\tmp'

New-Item -ItemType Directory -Force -Path $homeDir, $appData, $localAppData, $pubCache, $gradleHome, $tmpDir | Out-Null

$env:USERPROFILE = $homeDir
$env:HOME = $homeDir
$env:APPDATA = $appData
$env:LOCALAPPDATA = $localAppData
$env:PUB_CACHE = $pubCache
$env:GRADLE_USER_HOME = $gradleHome
$env:TEMP = $tmpDir
$env:TMP = $tmpDir
# NuGet（audioplayers_windows 等原生插件需要可写缓存）
$env:NUGET_PACKAGES = Join-Path $root '.toolchain\nuget-packages'
$env:NUGET_HTTP_CACHE_PATH = Join-Path $root '.toolchain\nuget-http-cache'
$env:NUGET_SCRATCH = Join-Path $root '.toolchain\nuget-scratch'
$env:ANDROID_USER_HOME = (Join-Path $homeDir '.android')

$env:ANDROID_HOME = 'C:\Android\Sdk'
$env:ANDROID_SDK_ROOT = 'C:\Android\Sdk'
$env:JAVA_HOME = 'C:\Android\jdk17'
$env:Path = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;$env:Path"

# Portable CMake (downloads to .toolchain\cmake) for Windows desktop builds.
$cmakeBin = Join-Path $root '.toolchain\cmake\bin'
if (Test-Path $cmakeBin) {
  $env:Path = "$cmakeBin;$env:Path"
  $env:FLUTTER_CMAKE_PATH = Join-Path $cmakeBin 'cmake.exe'
}

# Portable GitHub CLI (downloads to .toolchain\gh).
$ghDir = Join-Path $root '.toolchain\gh'
if (Test-Path (Join-Path $ghDir 'gh.exe')) {
  $env:Path = "$ghDir;$env:Path"
}

# MinGit (bundled with Flutter) so tools like gh can find `git`.
$mingitBin = Join-Path $env:FLUTTER_ROOT 'bin\mingit\cmd'
if (Test-Path (Join-Path $mingitBin 'git.exe')) {
  $env:Path = "$mingitBin;$env:Path"
}

$env:FLUTTER_BIN = Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat'
