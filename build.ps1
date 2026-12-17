$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot
$godot = Join-Path $PSScriptRoot ".tools\Godot_v4.4.1-stable_win64_console.exe"
if (!(Test-Path $godot) -or !(Test-Path ".tools\templates\windows_release_x86_64.exe")) {
    throw "See README.md for the Godot 4.4.1 tool paths."
}
$env:APPDATA = Join-Path $PSScriptRoot ".tools"
$env:LOCALAPPDATA = $env:APPDATA
New-Item -ItemType Directory -Force dist,dist\packs\river | Out-Null
Set-Content -LiteralPath dist\.gdignore -Value ""
function Invoke-GodotCheck {
    $lines = & $godot --headless --path . @args 2>&1
    $lines | Write-Output
    if ($LASTEXITCODE -ne 0 -or ($lines -match 'SCRIPT ERROR:|ERROR:|WARNING:')) {
        throw "Godot check failed: $args"
    }
}
Invoke-GodotCheck --import
Invoke-GodotCheck --script tests/rules.gd
Invoke-GodotCheck --script tests/performance.gd
Invoke-GodotCheck --script tests/combat.gd
Invoke-GodotCheck --script tests/terrain.gd
Invoke-GodotCheck --script tests/camera.gd
Invoke-GodotCheck --script tests/play.gd
Invoke-GodotCheck --script tests/campaign.gd
Invoke-GodotCheck --script tests/editor.gd
Invoke-GodotCheck --script tests/journey.gd
Invoke-GodotCheck --script tests/zoc.gd
Invoke-GodotCheck --script tests/jojo_rules.gd
Invoke-GodotCheck --script tests/pilot_ui.gd
Invoke-GodotCheck --script tests/licenses.gd
Invoke-GodotCheck --export-release Windows dist/RiverBanner.exe
New-Item -ItemType Directory -Force dist\packs\jojo_pilot | Out-Null
Copy-Item -LiteralPath packs\river\pack.json -Destination dist\packs\river\pack.json
Copy-Item -LiteralPath packs\jojo_pilot\pack.json -Destination dist\packs\jojo_pilot\pack.json
Copy-Item -LiteralPath PLAY.txt -Destination dist\PLAY.txt
$game = Start-Process -FilePath (Resolve-Path dist\RiverBanner.exe).Path -ArgumentList '--headless','--','--verify' -WindowStyle Hidden -Wait -PassThru
if ($game.ExitCode -ne 0) { throw "Exported executable check failed" }
$archivePath = Join-Path $PSScriptRoot "dist\RiverBanner-Windows.zip"
$stream = [IO.File]::Create($archivePath)
$archive = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($entry in @("RiverBanner.exe","PLAY.txt","Engine-Licenses.txt","packs/river/pack.json","packs/jojo_pilot/pack.json")) {
        $source = Join-Path $PSScriptRoot "dist" $entry
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$source,$entry) | Out-Null
    }
} finally {
    $archive.Dispose()
    $stream.Dispose()
}
Get-Item dist\RiverBanner.exe,dist\RiverBanner-Windows.zip | Select-Object Name,Length
