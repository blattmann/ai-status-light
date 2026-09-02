$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Resolve-Path "$scriptDir\..\.."
$clientDir = "$env:USERPROFILE\.ai-status-light"
$hookDir = "$env:USERPROFILE\.copilot\hooks"
$esphomeDir = "$env:USERPROFILE\esphome"
$configFile = "$esphomeDir\ai-status-light.config.json"

New-Item -ItemType Directory -Force -Path $clientDir, $hookDir, $esphomeDir | Out-Null
Copy-Item "$scriptDir\set-light.ps1" "$clientDir\set-light.ps1" -Force

if (-not (Test-Path $configFile)) {
    Copy-Item "$projectRoot\firmware\ai-status-light.config.json" $configFile
}

Copy-Item "$projectRoot\hooks\windows\traffic-light.json" "$hookDir\traffic-light.json" -Force

Write-Host "Installed AI Status Light client files."
Write-Host "Configuration: $configFile"
Write-Host "VS Code hook: $hookDir\traffic-light.json"
