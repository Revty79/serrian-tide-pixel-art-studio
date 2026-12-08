param(
    [string]$Godot,
    [string]$NoticesDirectory
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $Godot) { $Godot = Join-Path $root '.tools/Godot_v4.5.2-stable_win64_console.exe' }
if (-not $NoticesDirectory) { $NoticesDirectory = Join-Path $root 'build/pass-10-tools' }
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$NoticesDirectory = (Resolve-Path -LiteralPath $NoticesDirectory).Path
if ((& $Godot --version | Select-Object -First 1) -notmatch '^4\.5\.2\.stable') {
    throw 'Use the Godot 4.5.2 stable editor and matching Windows x64 release template.'
}

$build = Join-Path $root 'build/release'
$stamp = [Guid]::NewGuid().ToString('N').Substring(0, 10)
$stage = Join-Path $build "source-$stamp"
$package = Join-Path $build "windows-x64-$stamp"
$version = Select-String -LiteralPath (Join-Path $root 'project.godot') -Pattern '^config/version="([0-9]+\.[0-9]+\.[0-9]+)"$'
if (-not $version) { throw 'Set the studio version in project.godot before exporting.' }
$zip = Join-Path $build "Pixel Art Studio $($version.Matches[0].Groups[1].Value) Windows x64 $stamp.zip"
New-Item -ItemType Directory -Path $stage, $package, (Join-Path $stage 'tools') -Force | Out-Null
foreach ($item in @('src', 'assets', 'project.godot', 'studio.tscn', 'export_presets.cfg')) {
    Copy-Item -LiteralPath (Join-Path $root $item) -Destination $stage -Recurse
}
Copy-Item -LiteralPath (Join-Path $root 'tools/godot_artwork_import.gd.txt') -Destination (Join-Path $stage 'tools')

& $Godot --headless --path $stage --editor --import
if ($LASTEXITCODE -ne 0) { throw 'Godot could not import the release project.' }
$exe = Join-Path $package 'Pixel Art Studio.exe'
& $Godot --headless --path $stage --export-release 'Windows x64' $exe
if ($LASTEXITCODE -ne 0) { throw 'Godot could not export the Windows application.' }

foreach ($notice in @('Godot-LICENSE.txt', 'Godot-NOTICES.txt')) {
    Copy-Item -LiteralPath (Join-Path $NoticesDirectory $notice) -Destination $package
}
Copy-Item -LiteralPath (Join-Path $root 'docs/windows-install-and-update.md') -Destination (Join-Path $package 'Start here.md')
$files = @('Pixel Art Studio.exe', 'Pixel Art Studio.pck', 'Godot-LICENSE.txt', 'Godot-NOTICES.txt', 'Start here.md')
foreach ($file in $files) {
    if (-not (Test-Path -LiteralPath (Join-Path $package $file) -PathType Leaf)) { throw "Release is missing $file." }
}
Compress-Archive -LiteralPath ($files | ForEach-Object { Join-Path $package $_ }) -DestinationPath $zip
Get-FileHash -Algorithm SHA256 -LiteralPath $zip | Format-List
