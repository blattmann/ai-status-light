$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $scriptDir "network.ps1")
$projectRoot = Resolve-Path "$scriptDir\..\.."
$clientDir = "$env:USERPROFILE\.ai-status-light"
$hookDir = "$env:USERPROFILE\.copilot\hooks"
$esphomeDir = "$env:USERPROFILE\esphome"
$selectedProfileFile = Join-Path $clientDir "selected-profile"
$autoHookFile = Join-Path $hookDir "ai-status-light.json"
$legacyHookDir = Join-Path $clientDir "legacy-hooks"
$genericConfigFile = Join-Path $esphomeDir "ai-status-light.config.json"

function Move-LegacyHooks {
    $legacyHooks = @()
    foreach ($candidate in @("$hookDir\traffic-light.json") + (Get-ChildItem "$hookDir\ai-status-light-*.json" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName)) {
        if (-not $candidate) { continue }
        if (-not (Test-Path $candidate)) { continue }
        $baseName = [System.IO.Path]::GetFileName($candidate)
        if ($baseName -eq "ai-status-light.json") { continue }
        if ($baseName -eq "traffic-light.json" -or $baseName -match '^ai-status-light-[A-Za-z0-9_.-]+\.json$') {
            $legacyHooks += $candidate
        }
    }
    if ($legacyHooks.Count -eq 0) { return }

    Write-Host "Detected legacy AI Status Light hook files that may trigger multiple devices:"
    foreach ($legacyHook in $legacyHooks) { Write-Host "  - $legacyHook" }

    $moveChoice = "Y"
    if ($Host.UI.RawUI -and $Host.UI.RawUI.KeyAvailable) {
        $moveChoice = Read-Host "Move these files to $legacyHookDir and keep only the shared ai-status-light.json hook? [Y/n]"
    } elseif ($Host.Name -ne "ConsoleHost") {
        $moveChoice = Read-Host "Move these files to $legacyHookDir and keep only the shared ai-status-light.json hook? [Y/n]"
    }
    if (-not $moveChoice -or $moveChoice.Trim() -eq "" -or $moveChoice.Trim().ToLowerInvariant() -in @("y", "yes")) {
        New-Item -ItemType Directory -Force -Path $legacyHookDir | Out-Null
        foreach ($legacyHook in $legacyHooks) {
            $baseName = [System.IO.Path]::GetFileName($legacyHook)
            $backupPath = Join-Path $legacyHookDir $baseName
            if (Test-Path $backupPath) {
                $backupPath = Join-Path $legacyHookDir ("$baseName.$([DateTime]::Now.ToString('yyyyMMdd-HHmmss'))")
            }
            Move-Item -Path $legacyHook -Destination $backupPath -Force
            Write-Host "Moved $legacyHook -> $backupPath"
        }
    } else {
        Write-Host "Leaving the legacy hook files in place. VS Code may continue to trigger multiple devices."
    }
}

function Install-ProfileCommand([string]$ProfileName) {
    if (-not $ProfileName) { return }
    $profileCommand = Join-Path $clientDir "$ProfileName.ps1"
    $profileCmd = Join-Path $clientDir "$ProfileName.cmd"
    Copy-Item "$scriptDir\ai-status-light.ps1" $profileCommand -Force
    if (-not (Test-Path $profileCmd)) { Copy-Item "$scriptDir\ai-status-light.cmd" $profileCmd -Force }

    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $pathEntries = @($userPath -split ";" | Where-Object { $_ })
    if ($pathEntries -notcontains $clientDir) {
        $newUserPath = (@($pathEntries) + $clientDir) -join ";"
        [Environment]::SetEnvironmentVariable("Path", $newUserPath, "User")
    }
}

function Select-AutoProfile([string[]]$ProfileNames) {
    $selected = $env:AI_STATUS_LIGHT_AUTO_PROFILE
    if (-not $selected -and (Test-Path $selectedProfileFile)) {
        $selected = (Get-Content -Raw $selectedProfileFile).Trim()
    }

    if ($selected -and $ProfileNames -contains $selected) {
        if ($ProfileNames.Count -gt 1) {
            Write-Host "Current automatic profile: $selected"
            $keep = Read-Host "Keep this selection? [Y/n]"
            if (-not $keep -or $keep.Trim() -eq "" -or $keep.Trim().ToLowerInvariant() -in @("y", "yes")) {
                return $selected
            }
        }
        if ($ProfileNames.Count -gt 1) {
            Write-Host "Multiple AI Status Light profiles were detected."
            for ($i = 0; $i -lt $ProfileNames.Count; $i++) {
                Write-Host "  $($i + 1). $($ProfileNames[$i])"
            }
            $choice = Read-Host "Select the automatic VS Code profile [1-$($ProfileNames.Count)]"
            if ($choice -match '^[0-9]+$' -and $choice -ge 1 -and $choice -le $ProfileNames.Count) {
                return $ProfileNames[[int]$choice - 1]
            }
        }
        return $selected
    }
    if ($ProfileNames.Count -gt 1) {
        Write-Host "Multiple AI Status Light profiles were detected."
        for ($i = 0; $i -lt $ProfileNames.Count; $i++) {
            Write-Host "  $($i + 1). $($ProfileNames[$i])"
        }
        $choice = Read-Host "Select the automatic VS Code profile [1-$($ProfileNames.Count)]"
        if ($choice -match '^[0-9]+$' -and $choice -ge 1 -and $choice -le $ProfileNames.Count) {
            return $ProfileNames[[int]$choice - 1]
        }
    }
    if ($ProfileNames.Count -gt 0) {
        return $ProfileNames[0]
    }
    return "ai-status-light"
}

function Write-AutoHook([string]$SelectedProfile) {
    $selectedConfig = "$esphomeDir\ai-status-light.config.json"
    if ($SelectedProfile -and $SelectedProfile -ne "ai-status-light" -and (Test-Path "$esphomeDir\$SelectedProfile.config.json")) {
        $selectedConfig = "$esphomeDir\$SelectedProfile.config.json"
    }

    $hookObject = [ordered]@{
        version = 1
        hooks = [ordered]@{
            userPromptSubmitted = @(
                [ordered]@{
                    type = "command"
                    windows = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$env:USERPROFILE\.ai-status-light\set-light.ps1`" yellow -ConfigFile `"$selectedConfig`""
                    timeoutSec = 12
                }
            )
            notification = @(
                [ordered]@{
                    type = "command"
                    matcher = "permission_prompt"
                    windows = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$env:USERPROFILE\.ai-status-light\set-light.ps1`" red -ConfigFile `"$selectedConfig`""
                    timeoutSec = 12
                }
            )
            postToolUse = @(
                [ordered]@{
                    type = "command"
                    windows = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$env:USERPROFILE\.ai-status-light\set-light.ps1`" yellow -ConfigFile `"$selectedConfig`""
                    timeoutSec = 12
                }
            )
            postToolUseFailure = @(
                [ordered]@{
                    type = "command"
                    windows = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$env:USERPROFILE\.ai-status-light\set-light.ps1`" yellow -ConfigFile `"$selectedConfig`""
                    timeoutSec = 12
                }
            )
            agentStop = @(
                [ordered]@{
                    type = "command"
                    windows = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$env:USERPROFILE\.ai-status-light\set-light.ps1`" green -ConfigFile `"$selectedConfig`""
                    timeoutSec = 12
                }
            )
        }
    }

    $hookObject | ConvertTo-Json -Depth 10 | Set-Content -Path $autoHookFile -Encoding UTF8
}

function Sync-DashboardAssets {
    New-Item -ItemType Directory -Force -Path (Join-Path $esphomeDir "dashboard") | Out-Null
    Copy-Item (Join-Path $projectRoot "firmware\dashboard\ai-status-light-dashboard.css") (Join-Path $esphomeDir "dashboard\ai-status-light-dashboard.css") -Force
    Copy-Item (Join-Path $projectRoot "firmware\dashboard\ai-status-light-dashboard.js") (Join-Path $esphomeDir "dashboard\ai-status-light-dashboard.js") -Force
    Write-Host "Synced dashboard assets to $esphomeDir\dashboard"
}

function Backup-FileIfExists([string]$Path) {
    if (-not (Test-Path $Path)) { return }
    $backupPath = "$Path.bak.$([DateTime]::Now.ToString('yyyyMMdd-HHmmss'))"
    Copy-Item -Path $Path -Destination $backupPath -Force
    Write-Host "Backed up $Path -> $backupPath"
}

function Write-ProfileYaml([string]$ProfileName) {
    $configPath = Join-Path $esphomeDir "$ProfileName.config.json"
    if (-not (Test-Path $configPath)) { return }

    $yamlPath = Join-Path $esphomeDir "$ProfileName.yaml"
    Backup-FileIfExists $yamlPath

    $sourceYamlPath = Join-Path $projectRoot "firmware\ai-status-light.yaml"
    $yamlText = Get-Content -Path $sourceYamlPath -Raw
    $yamlText = [regex]::Replace($yamlText, '(?m)^substitutions:\s*.*$', "substitutions: !include $ProfileName.config.json", 1)
    if ($yamlText -notmatch '(?m)^substitutions:') {
        $yamlText = "substitutions: !include $ProfileName.config.json`n$yamlText"
    }

    $yamlText | Set-Content -Path $yamlPath -Encoding UTF8
    Write-Host "Wrote $yamlPath for $configPath"
}

New-Item -ItemType Directory -Force -Path $clientDir, $hookDir, $esphomeDir | Out-Null
Copy-Item "$scriptDir\set-light.ps1" "$clientDir\set-light.ps1" -Force
Copy-Item "$scriptDir\network.ps1" "$clientDir\network.ps1" -Force
Copy-Item "$scriptDir\ai-status-light.ps1" "$clientDir\ai-status-light.ps1" -Force
Copy-Item "$scriptDir\ai-status-light.cmd" "$clientDir\ai-status-light.cmd" -Force
Sync-DashboardAssets

$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
$pathEntries = @($userPath -split ";" | Where-Object { $_ })
if ($pathEntries -notcontains $clientDir) {
    $newUserPath = (@($pathEntries) + $clientDir) -join ";"
    [Environment]::SetEnvironmentVariable("Path", $newUserPath, "User")
}

$profileConfigs = @(Get-ChildItem "$esphomeDir\ai-status-light*.config.json" -ErrorAction SilentlyContinue | Sort-Object Name)
$profileNames = @($profileConfigs | ForEach-Object { $_.Name -replace '\.config\.json$', '' } | Where-Object { $_ -ne "ai-status-light" })
foreach ($profileName in $profileNames) {
    Install-ProfileCommand $profileName
    Write-ProfileYaml $profileName
}

if ($profileConfigs.Count -eq 0 -and -not (Test-Path $genericConfigFile)) {
    Copy-Item "$projectRoot\firmware\ai-status-light.config.json" $genericConfigFile
}
if (Test-Path $genericConfigFile) {
    Write-ProfileYaml "ai-status-light"
}

Move-LegacyHooks
$selected = Select-AutoProfile $profileNames
$selected | Set-Content -Path $selectedProfileFile -Encoding UTF8
Write-AutoHook $selected
$selectedConfig = Join-Path $esphomeDir "$selected.config.json"
Update-StatusLightFallback $selectedConfig "ai-status-light" | Out-Null

Write-Host "Detected profiles:"
if ($profileConfigs.Count -eq 0) {
    Write-Host "  - ai-status-light"
} else {
    foreach ($config in $profileConfigs) { Write-Host "  - $($config.Name -replace '\.config\.json$', '')" }
}
Write-Host "Selected automatic profile: $selected"
Write-Host "Selected configuration: $selectedConfig"
$commandNames = $profileNames + @("ai-status-light") | Sort-Object -Unique
Write-Host "Installed command names: $($commandNames -join ' ')"
Write-Host "VS Code hook: $autoHookFile"
Write-Host "Diagnostic command: ai-status-light doctor"
Write-Host "Open a new PowerShell window before using the ai-status-light command."
Write-Host "To apply firmware or dashboard asset changes, rebuild and reinstall the ESPHome firmware from $esphomeDir."
