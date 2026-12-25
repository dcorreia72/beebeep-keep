#requires -Version 5.1
<#
.SYNOPSIS
Builds the history-protected BeeBEEP Keep portable desktop bundle for Windows x64.

.DESCRIPTION
Run this from a "Developer PowerShell" / ordinary PowerShell on Windows with:
  - Visual Studio 2022 (or Build Tools) with the C++ x64 workload,
  - Qt 6.12.1 for MSVC 2022 64-bit (msvc2022_64) with modules:
    qtconnectivity, qtmultimedia, qthttpserver, qtwebsockets, qtimageformats, qtwebview
  - OpenSSL 3 x64 (headers/import libs and libssl-3-x64.dll / libcrypto-3-x64.dll)
  - CMake and Ninja (on PATH or under <Qt>\..\..\Tools)

.PARAMETER QtDir
Path to the Qt 6.12.1 msvc2022_64 folder. Defaults to $env:BEEBEEP_QT_DIR or $env:QT_ROOT_DIR.

.PARAMETER OpenSslDir
OpenSSL 3 root folder (the one holding bin\libssl-3-x64.dll and include\openssl).
Defaults to $env:OPENSSL_ROOT_DIR, then C:\Program Files\OpenSSL-Win64, then C:\Program Files\OpenSSL.

.EXAMPLE
powershell -ExecutionPolicy Bypass -File scripts\build-keep-windows.ps1 -QtDir C:\Qt\6.12.1\msvc2022_64
#>
[CmdletBinding()]
param(
  [string] $QtDir = $env:BEEBEEP_QT_DIR,
  [string] $OpenSslDir,
  [string] $BuildDir,
  [string] $OutDir,
  [switch] $SkipBuild
)

$ErrorActionPreference = 'Stop'
$CodeDir = Split-Path -Parent $PSScriptRoot
$Version = (Get-Content (Join-Path $CodeDir 'Version.txt') -Raw).Trim()
if (-not $BuildDir) { $BuildDir = Join-Path $CodeDir 'build\keep-windows-release' }
if (-not $OutDir) { $OutDir = Join-Path $CodeDir 'dist-keep' }
$BundleName = "beebeep-keep-$Version-windows-x64-portable"
$Stage = Join-Path $OutDir 'stage-portable'
$ZipPath = Join-Path $OutDir "$BundleName.zip"
$OpenSslDlls = @('libssl-3-x64.dll', 'libcrypto-3-x64.dll')

function Log([string] $message) { Write-Host "build-keep-windows: $message" }
function Fail([string] $message) { throw "build-keep-windows: $message" }

# --- Visual Studio 2022 C++ x64 environment ---------------------------------
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (-not (Test-Path -LiteralPath $vswhere)) { Fail "vswhere.exe not found: install Visual Studio 2022 or its Build Tools with the C++ x64 workload" }
$install = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $install) { Fail "no Visual Studio installation with the C++ x64 tools was found" }
$vcvars = Join-Path $install 'VC\Auxiliary\Build\vcvars64.bat'
if (-not (Test-Path -LiteralPath $vcvars)) { Fail "vcvars64.bat not found under $install" }
$env:PATH = "$(Split-Path -Parent $vswhere);$env:PATH"
$vsEnv = @{}
foreach ($line in (& cmd.exe /c "`"$vcvars`" >nul && set")) {
  $equals = $line.IndexOf('=')
  if ($equals -gt 0) { $vsEnv[$line.Substring(0, $equals)] = $line.Substring($equals + 1) }
}
if (-not $vsEnv['VCToolsRedistDir']) { Fail "vcvars64.bat gave no VCToolsRedistDir" }
foreach ($name in $vsEnv.Keys) { Set-Item -Path "env:$name" -Value $vsEnv[$name] }
Log "Visual Studio: $install"

# --- Qt --------------------------------------------------------------------
if (-not $QtDir -and $env:QT_ROOT_DIR) { $QtDir = $env:QT_ROOT_DIR }
if (-not $QtDir -or -not (Test-Path -LiteralPath (Join-Path $QtDir 'bin\windeployqt.exe'))) {
  Fail "-QtDir must name a Qt 6.12 msvc2022_64 folder (a folder holding bin\windeployqt.exe); pass -QtDir or set BEEBEEP_QT_DIR"
}
$QtDir = (Resolve-Path -LiteralPath $QtDir).Path
$env:PATH = "$(Join-Path $QtDir 'bin');$env:PATH"

$qtTools = Join-Path (Split-Path -Parent (Split-Path -Parent $QtDir)) 'Tools'
foreach ($tool in @('cmake', 'ninja')) {
  if (-not (Get-Command "$tool.exe" -ErrorAction SilentlyContinue)) {
    $found = $null
    if (Test-Path -LiteralPath $qtTools) {
      $found = Get-ChildItem -LiteralPath $qtTools -Recurse -Filter "$tool.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    }
    if (-not $found) { Fail "$tool.exe is not on PATH and was not found under $qtTools" }
    $env:PATH = "$($found.DirectoryName);$env:PATH"
  }
}
Log "Qt: $QtDir"

# --- OpenSSL ---------------------------------------------------------------
function Resolve-OpenSslDir([string] $requested) {
  if ($requested) {
    if (-not (Test-Path -LiteralPath (Join-Path $requested 'bin\libssl-3-x64.dll'))) {
      Fail "-OpenSslDir '$requested' does not contain bin\libssl-3-x64.dll (OpenSSL 3 x64 is required)"
    }
    return (Resolve-Path -LiteralPath $requested).Path
  }
  $candidates = @()
  if ($env:OPENSSL_ROOT_DIR) { $candidates += $env:OPENSSL_ROOT_DIR }
  $candidates += @('C:\Program Files\OpenSSL-Win64', 'C:\Program Files\OpenSSL')
  $openssl = Get-Command openssl.exe -ErrorAction SilentlyContinue
  if ($openssl) {
    $root = Split-Path -Parent (Split-Path -Parent $openssl.Source)
    if ($root) { $candidates += $root }
  }
  foreach ($dir in ($candidates | Where-Object { $_ })) {
    if ((Test-Path -LiteralPath (Join-Path $dir 'bin\libssl-3-x64.dll')) -and
        (Test-Path -LiteralPath (Join-Path $dir 'bin\libcrypto-3-x64.dll'))) {
      return (Resolve-Path -LiteralPath $dir).Path
    }
  }
  Fail "OpenSSL 3 x64 was not found. Install the full Win64 OpenSSL 3 package and pass -OpenSslDir or set OPENSSL_ROOT_DIR"
}
$OpenSslDir = Resolve-OpenSslDir $OpenSslDir
Log "OpenSSL: $OpenSslDir"

# --- Optional dirty-tree warning -------------------------------------------
if (Get-Command git -ErrorAction SilentlyContinue) {
  $dirty = & git -C $CodeDir status --porcelain -- src CMakeLists.txt 2>$null
  if ($dirty) { Log "WARNING: uncommitted source changes; this build will report +dirty from its commit when it can" }
}

# --- Build -----------------------------------------------------------------
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
if (-not $SkipBuild) {
  Log "configuring Release build in $BuildDir"
  & cmake -S $CodeDir -B $BuildDir -G Ninja -DCMAKE_BUILD_TYPE=Release `
    "-DCMAKE_PREFIX_PATH=$QtDir" "-DOPENSSL_ROOT_DIR=$OpenSslDir" `
    -DCMAKE_C_COMPILER=cl -DCMAKE_CXX_COMPILER=cl `
    -DBEEBEEP_BUILD_CALL_PLUGIN=OFF -DBEEBEEP_BUILD_SCREENSHARE_PLUGIN=OFF
  if ($LASTEXITCODE -ne 0) { Fail "cmake configure failed" }

  Log "building beebeep"
  & cmake --build $BuildDir --target beebeep
  if ($LASTEXITCODE -ne 0) { Fail "cmake build failed" }
}

# --- Stage the portable folder ---------------------------------------------
if (Test-Path -LiteralPath $Stage) { Remove-Item -LiteralPath $Stage -Recurse -Force }
$savedPath = $env:PATH
try {
  $env:PATH = "$(Join-Path $BuildDir '_deps\qtkeychain-build');$(Join-Path $OpenSslDir 'bin');$env:PATH"
  Log "installing app component into $Stage"
  & cmake --install $BuildDir --component app --prefix $Stage
  if ($LASTEXITCODE -ne 0) { Fail "cmake --install --component app failed" }
} finally {
  $env:PATH = $savedPath
}

# OpenSSL DLLs are not copied by windeployqt.
foreach ($dll in $OpenSslDlls) {
  Copy-Item -LiteralPath (Join-Path $OpenSslDir "bin\$dll") -Destination $Stage -Force
}
# Microsoft C++ runtime DLLs make the portable zip self-contained.
$crt = Get-ChildItem -LiteralPath (Join-Path $vsEnv['VCToolsRedistDir'] 'x64') -Directory -Filter 'Microsoft.VC*.CRT' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $crt) { Fail "no Microsoft.VC*.CRT folder under $($vsEnv['VCToolsRedistDir'])\x64" }
Copy-Item -Path (Join-Path $crt.FullName '*.dll') -Destination $Stage -Force

# History-protected policy and bundle docs.
Copy-Item -LiteralPath (Join-Path $CodeDir 'beebeep.rc') -Destination (Join-Path $Stage 'beebeep.rc') -Force
Copy-Item -LiteralPath (Join-Path $CodeDir 'LICENSE') -Destination (Join-Path $Stage 'LICENSE') -Force
Copy-Item -LiteralPath (Join-Path $CodeDir 'packaging\README-KEEP-WINDOWS.txt') -Destination (Join-Path $Stage 'README-KEEP.txt') -Force
if (Test-Path -LiteralPath (Join-Path $Stage 'beebeep-data')) { Remove-Item -LiteralPath (Join-Path $Stage 'beebeep-data') -Recurse -Force }

$required = @(
  'beebeep.exe', 'beebeep.rc', 'qt.conf', 'Qt6Core.dll', 'Qt6Gui.dll', 'Qt6Quick.dll',
  'Qt6Network.dll', 'Qt6Sql.dll', 'Qt6Bluetooth.dll', 'Qt6Multimedia.dll', 'beebeep-keychain.dll',
  'libssl-3-x64.dll', 'libcrypto-3-x64.dll', 'vcruntime140.dll',
  'plugins\platforms\qwindows.dll', 'plugins\sqldrivers\qsqlite.dll', 'themes'
)
$missing = @($required | Where-Object { -not (Test-Path -LiteralPath (Join-Path $Stage $_)) })
if ($missing.Count -gt 0) { Fail "the staged bundle lacks: $($missing -join ', ')" }
Log "staged bundle verified ($($required.Count) required files present)"

# Smoke test the built executable with the staged DLLs only.
$savedPath = $env:PATH
try {
  $env:PATH = "$Stage;$env:SystemRoot\System32;$env:SystemRoot"
  $versionOutput = & (Join-Path $Stage 'beebeep.exe') --version 2>&1
  if ($LASTEXITCODE -ne 0) { Fail "beebeep.exe --version failed: $versionOutput" }
  Log ($versionOutput | Select-Object -First 1)
} finally {
  $env:PATH = $savedPath
}

# --- Zip with one top-level folder (forward-slash entry names) -------------
if (Test-Path -LiteralPath $ZipPath) { Remove-Item -LiteralPath $ZipPath -Force }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = (Resolve-Path -LiteralPath $Stage).Path.TrimEnd('\') + '\'
$archive = [IO.Compression.ZipFile]::Open($ZipPath, [IO.Compression.ZipArchiveMode]::Create)
try {
  foreach ($file in (Get-ChildItem -LiteralPath $Stage -Recurse -File)) {
    $entryName = 'BeeBEEP-Keep/' + $file.FullName.Substring($root.Length).Replace('\', '/')
    [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $file.FullName, $entryName, [IO.Compression.CompressionLevel]::Optimal) | Out-Null
  }
} finally {
  $archive.Dispose()
}

$hash = (Get-FileHash -LiteralPath $ZipPath -Algorithm SHA256).Hash.ToLowerInvariant()
$shaFile = "$ZipPath.sha256"
Set-Content -LiteralPath $shaFile -Encoding ascii -Value "$hash  $(Split-Path -Leaf $ZipPath)"
Log "packed $ZipPath ($([math]::Round((Get-Item -LiteralPath $ZipPath).Length / 1MB, 1)) MiB)"
Write-Host "$hash  $(Split-Path -Leaf $ZipPath)"
