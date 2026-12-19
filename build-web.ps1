$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot
$godot = Join-Path $PSScriptRoot ".tools\Godot_v4.4.1-stable_win64_console.exe"
$tpl = Join-Path $PSScriptRoot ".tools\templates\web_nothreads_release.zip"
if (!(Test-Path $godot) -or !(Test-Path $tpl)) {
    throw "Godot 4.4.1 console exe or web_nothreads_release.zip is missing."
}
$env:APPDATA = Join-Path $PSScriptRoot ".tools"
$env:LOCALAPPDATA = $env:APPDATA
New-Item -ItemType Directory -Force dist\web | Out-Null
Set-Content -LiteralPath dist\.gdignore -Value ""

function Invoke-Godot {
    $lines = & $godot --headless --path . @args 2>&1
    $lines | Write-Output
    if ($LASTEXITCODE -ne 0 -or ($lines -match 'SCRIPT ERROR:|ERROR:|WARNING:')) {
        throw "Godot web build failed: $args"
    }
}

Invoke-Godot --import
Invoke-Godot --export-release Web dist/web/index.html
Get-ChildItem dist\web | Select-Object Name, Length
