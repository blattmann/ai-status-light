param(
    [Parameter(Position = 0)]
    [string]$Command
)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$clientDir = "$env:USERPROFILE\.ai-status-light"
$selectedProfileFile = Join-Path $clientDir "selected-profile"
$hookDir = "$env:USERPROFILE\.copilot\hooks"
$hookFile = "$hookDir\ai-status-light.json"
$scriptName = [System.IO.Path]::GetFileNameWithoutExtension($MyInvocation.MyCommand.Name)
if (-not $scriptName) { $scriptName = "ai-status-light" }

if ($env:AI_LIGHT_CONFIG) {
    $configFile = $env:AI_LIGHT_CONFIG
} elseif ($scriptName -eq "ai-status-light") {
    $selectedProfile = $null
    if (Test-Path $selectedProfileFile) {
        $selectedProfile = (Get-Content -Raw $selectedProfileFile).Trim()
    }
    if ($selectedProfile -and (Test-Path "$env:USERPROFILE\esphome\$selectedProfile.config.json")) {
        $configFile = "$env:USERPROFILE\esphome\$selectedProfile.config.json"
    } else {
        $configFile = "$env:USERPROFILE\esphome\ai-status-light.config.json"
    }
} elseif ($scriptName -like "ai-status-light-*") {
    $configFile = "$env:USERPROFILE\esphome\$scriptName.config.json"
} else {
    $configFile = "$env:USERPROFILE\esphome\ai-status-light.config.json"
}

$profileName = if ($scriptName -like "ai-status-light-*") { $scriptName } else { "ai-status-light" }
if ($profileName -eq "ai-status-light" -and (Test-Path $selectedProfileFile)) {
    $profileName = (Get-Content -Raw $selectedProfileFile).Trim()
    if (-not $profileName) { $profileName = "ai-status-light" }
    if ($profileName.StartsWith("ai-status-light-")) { $profileName = $profileName.Substring("ai-status-light-".Length) }
}
if ($scriptName -like "ai-status-light-*") { $profileName = $scriptName.Substring("ai-status-light-".Length) }
$failures = 0

function Write-Pass([string]$Message) { Write-Host "PASS  $Message" -ForegroundColor Green }
function Write-Info([string]$Message) { Write-Host "INFO  $Message" -ForegroundColor Cyan }
function Write-Warn([string]$Message) { Write-Host "WARN  $Message" -ForegroundColor Yellow }
function Write-Fail([string]$Message) {
    Write-Host "FAIL  $Message" -ForegroundColor Red
    $script:failures++
}

function Resolve-HostIp([string]$TargetHost) {
    if (-not $TargetHost) { return $null }
    try {
        $resolved = [System.Net.Dns]::GetHostAddresses($TargetHost) | Where-Object { $_.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork } | Select-Object -First 1
        if ($resolved) { return $resolved.ToString() }
    } catch {}
    return $null
}

function Test-Dashboard([string]$TargetHost, [string]$Label) {
    if (-not $TargetHost) { return $false }
    $resolvedIp = Resolve-HostIp $TargetHost

    try {
        $uri = "http://$TargetHost/"
        $handler = [System.Net.Http.HttpClientHandler]::new()
        $handler.AllowAutoRedirect = $true
        $httpClient = [System.Net.Http.HttpClient]::new($handler)
        $httpClient.Timeout = [TimeSpan]::FromSeconds(8)
        if ($resolvedIp) {
            $requestUri = [System.Uri]::new("http://$resolvedIp/")
            $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Get, $requestUri)
            $request.Headers.Host = $TargetHost
            $response = $httpClient.SendAsync($request).GetAwaiter().GetResult()
        } else {
            $response = $httpClient.GetAsync($uri).GetAwaiter().GetResult()
        }
        if ($response.IsSuccessStatusCode) {
            Write-Pass "$Label reachable at http://$TargetHost/ using resolved host"
            $script:activeHost = $TargetHost
            return $true
        }
        Write-Warn "$Label returned HTTP $($response.StatusCode) at http://$TargetHost/"
    } catch {
        Write-Warn "$Label did not connect to http://$TargetHost/ (DNS/mDNS resolution or HTTP connection failure)"
    }
    return $false
}

function Invoke-Doctor {
    $script:activeHost = $null
    Write-Host "AI Status Light doctor`n"
    Write-Host "Profile: $profileName"
    Write-Host "Configuration: $configFile"
    Write-Host "Hook file: $hookFile"
    Write-Host ""

    $config = $null
    if (Test-Path $configFile) {
        try {
            $config = Get-Content -Raw $configFile | ConvertFrom-Json
            Write-Pass "Configuration is valid JSON: $configFile"
        } catch {
            Write-Fail "Configuration is not valid JSON: $configFile"
        }
    } else {
        Write-Fail "Configuration file is missing: $configFile"
        Write-Host "Expected configuration path for ${scriptName}: $configFile"
    }

    $primaryHost = if ($config) { [string]$config.hostname } else { "" }
    $fallbackHost = if ($config) { [string]$config.fallback_ip } else { "" }

    if ($primaryHost) { Write-Pass "Configured hostname: $primaryHost" } else { Write-Fail "hostname is missing from the configuration" }
    if ($fallbackHost) { Write-Pass "Configured fallback IP: $fallbackHost" } else { Write-Warn "No fallback_ip is configured" }

    if ($primaryHost) {
        try {
            [System.Net.Dns]::GetHostAddresses($primaryHost) | Out-Null
            Write-Pass "Hostname resolves: $primaryHost"
        } catch {
            Write-Warn "Hostname does not currently resolve: $primaryHost"
        }
    }

    if (-not (Test-Dashboard $primaryHost "Primary host")) {
        if ($fallbackHost -and $fallbackHost -ne $primaryHost) {
            if (-not (Test-Dashboard $fallbackHost "Fallback IP")) {
                Write-Fail "The dashboard is not reachable through the hostname or fallback IP"
            }
        } else {
            Write-Fail "The dashboard is not reachable through the hostname or configured fallback IP"
        }
    }

    if ($script:activeHost) {
        $statusUrl = "http://$($script:activeHost)/text_sensor/current_status"
        try {
            $statusValue = Invoke-RestMethod -Uri $statusUrl -Method Get -TimeoutSec 8 -MaximumRedirection 5
            $stateText = if ($null -ne $statusValue) { [string]$statusValue } else { "" }
            if ($stateText) {
                Write-Pass "Current status endpoint responded: $statusUrl [state=$stateText]"
            } else {
                Write-Pass "Current status endpoint responded: $statusUrl"
            }
        } catch {
            Write-Info "Dashboard is reachable; current status is not available at $statusUrl"
        }
    }

    $statusClient = Join-Path $clientDir "set-light.ps1"
    if (Test-Path $statusClient) { Write-Pass "Status client is installed: $statusClient" } else { Write-Fail "Status client is missing: $statusClient" }

    if (Test-Path $hookFile) {
        try {
            $hook = Get-Content -Raw $hookFile | ConvertFrom-Json
            Write-Pass "VS Code hook is valid JSON: $hookFile"
            
            if ($hook.version -eq 1) { 
                Write-Pass "Hook uses version 1 format" 
            } else { 
                Write-Warn "Hook should use version 1 format, found: $($hook.version)" 
            }
            
            if ($hook.hooks.userPromptSubmitted) { Write-Pass "userPromptSubmitted hook is present" } else { Write-Fail "userPromptSubmitted hook is missing" }
            if ($hook.hooks.notification) { Write-Pass "notification hook is present" } else { Write-Fail "notification hook is missing" }
            if ($hook.hooks.postToolUse) { Write-Pass "postToolUse hook is present" } else { Write-Fail "postToolUse hook is missing" }
            if ($hook.hooks.postToolUseFailure) { Write-Pass "postToolUseFailure hook is present" } else { Write-Fail "postToolUseFailure hook is missing" }
            if ($hook.hooks.agentStop) { Write-Pass "agentStop hook is present" } else { Write-Fail "agentStop hook is missing" }

            if ($hook.hooks.notification -and @($hook.hooks.notification).Count -gt 0) {
                if ($hook.hooks.notification[0].matcher -eq "permission_prompt") {
                    Write-Pass "notification hook has permission_prompt matcher"
                } else {
                    Write-Warn "notification hook should have permission_prompt matcher, found: $($hook.hooks.notification[0].matcher)"
                }
            } else {
                Write-Warn "notification hook is empty; cannot check matcher"
            }

            $hookNames = @("userPromptSubmitted", "notification", "postToolUse", "postToolUseFailure", "agentStop")
            foreach ($hookName in $hookNames) {
                if ($hook.hooks.$hookName -and @($hook.hooks.$hookName).Count -gt 0) {
                    $hookCmd = if ($hook.hooks.$hookName[0].windows) { $hook.hooks.$hookName[0].windows } else { $hook.hooks.$hookName[0].command }
                    if (($hookCmd -match 'set-light\.ps1') -and ($hookCmd -match '-ConfigFile')) {
                        Write-Pass "$hookName hook targets set-light.ps1 with -ConfigFile"
                    } else {
                        Write-Warn "$hookName hook should use set-light.ps1 and -ConfigFile"
                    }
                }
            }
        } catch {
            Write-Fail "VS Code hook is not valid JSON: $hookFile"
        }
    } else {
        Write-Fail "VS Code hook is missing: $hookFile"
    }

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
    if ($legacyHooks.Count -gt 0) {
        Write-Fail "Multiple active AI Status Light hooks detected. Only $hookFile should remain active."
        Write-Host "Legacy active hooks:"
        foreach ($legacyHook in $legacyHooks) { Write-Host "  - $legacyHook" }
        Write-Host "Move obsolete hook files to $clientDir\legacy-hooks before using the light."
    }

    Write-Host ""
    if ($script:failures -eq 0) {
        Write-Host "Doctor finished without critical errors. WARN items may still need attention."
        exit 0
    }

    Write-Host "Doctor found $script:failures critical problem(s)."
    exit 1
}

$normalizedCommand = if ($Command) { $Command.ToLowerInvariant() } else { "" }

switch ($normalizedCommand) {
    "doctor" { Invoke-Doctor }
    { $_ -in @("red", "yellow", "green", "off") } {
        & "$clientDir\set-light.ps1" $Command -ConfigFile $configFile
        exit $LASTEXITCODE
    }
    default {
        Write-Host "Usage: $scriptName <doctor|red|yellow|green|off>"
        exit 2
    }
}
