# Packs a finished Windows build into dist: an installer and a portable ZIP.
#
#   flutter build windows --release
#   powershell -ExecutionPolicy Bypass -File windows\installer\package.ps1
#
# The version is the one in pubspec.yaml. Needs Inno Setup 6 (https://jrsoftware.org/isdl.php)
# and the Visual Studio used for the build.
$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "../..")).Path
$bundle = Join-Path $root "build/windows/x64/runner/Release"
$dist = Join-Path $root "dist"

$found = Select-String -Path (Join-Path $root "pubspec.yaml") -Pattern '^version:\s*([0-9.]+)'
if (!$found) { throw "There is no version in pubspec.yaml" }
$version = $found.Matches[0].Groups[1].Value

if (!(Test-Path (Join-Path $bundle "bweather.exe"))) {
  throw "Build the app first: there is no bweather.exe in $bundle"
}

# The Visual C++ runtime goes beside the app, because not every PC has it.
$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio/Installer/vswhere.exe"
$visualStudio = & $vswhere -latest -products * -property installationPath
$runtime = Get-ChildItem (Join-Path $visualStudio "VC/Redist/MSVC/*/x64/Microsoft.VC*.CRT") -Directory |
  Sort-Object { [version]$_.Parent.Parent.Name } | Select-Object -Last 1
if (!$runtime) { throw "The Visual C++ runtime was not found in $visualStudio" }
foreach ($dll in "msvcp140.dll", "vcruntime140.dll", "vcruntime140_1.dll") {
  Copy-Item (Join-Path $runtime.FullName $dll) $bundle -Force
}

New-Item -ItemType Directory -Force -Path $dist | Out-Null
Compress-Archive -Path (Join-Path $bundle "*") -DestinationPath (Join-Path $dist "bweather-windows.zip") -Force

$iscc = @(
  (Get-Command iscc -ErrorAction SilentlyContinue).Source
  foreach ($folder in ${env:ProgramFiles(x86)}, $env:ProgramFiles, "$env:LOCALAPPDATA/Programs") {
    if ($folder) { Join-Path $folder "Inno Setup 6/ISCC.exe" }
  }
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (!$iscc) { throw "Inno Setup 6 is not installed: https://jrsoftware.org/isdl.php" }

& $iscc /Qp "/DAppVersion=$version" "/DSourceDir=$bundle" "/DOutputDir=$dist" (Join-Path $PSScriptRoot "bweather.iss")
if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed ($LASTEXITCODE)" }
Get-ChildItem $dist
