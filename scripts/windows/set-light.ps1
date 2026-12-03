param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("red", "yellow", "green", "off")]
    [string]$State,

    [string]$HostName,

    [string]$ConfigFile
)

$scriptName = [System.IO.Path]::GetFileNameWithoutExtension($MyInvocation.MyCommand.Name)
if (-not $scriptName) { $scriptName = "ai-status-light" }
if (-not $ConfigFile) {
    if ($env:AI_LIGHT_CONFIG) {
        $ConfigFile = $env:AI_LIGHT_CONFIG
    } elseif ($scriptName -eq "ai-status-light") {
        $ConfigFile = "$env:USERPROFILE\esphome\ai-status-light.config.json"
    } elseif ($scriptName -like "ai-status-light-*") {
        $ConfigFile = "$env:USERPROFILE\esphome\$scriptName.config.json"
    } else {
        $ConfigFile = "$env:USERPROFILE\esphome\ai-status-light.config.json"
    }
}

if (-not (Test-Path $ConfigFile)) {
    Write-Error "No AI Status Light configuration found for $scriptName. Expected: $ConfigFile"
    exit 1
}

$config = Get-Content -LiteralPath $ConfigFile -Raw -Encoding UTF8 | ConvertFrom-Json

$primaryHost = if ($HostName) { $HostName } else { $config.hostname }
$fallbackHost = $config.fallback_ip

$buttonNames = @{
    red    = "/button/Needs%20You%20-%20Red/press"
    yellow = "/button/Working%20-%20Yellow/press"
    green  = "/button/Done%20-%20Green/press"
    off    = "/button/Off/press"
}

$endpoint = $buttonNames[$State]

$attemptedTargets = @()
function Try-Target([string]$TargetHost) {
    if (-not $TargetHost) { return $false }
    $script:attemptedTargets += $TargetHost
    $uri = "http://$TargetHost$endpoint"
    try {
        Invoke-WebRequest -UseBasicParsing -Method Post -Uri $uri -TimeoutSec 5 -ErrorAction Stop | Out-Null
        return $true
    } catch {
        return $false
    }
}

if (Try-Target $primaryHost) { exit 0 }
if ($fallbackHost -and $fallbackHost -ne $primaryHost -and (Try-Target $fallbackHost)) { exit 0 }

Write-Error "Could not reach AI Status Light. Attempted: $($attemptedTargets -join '; ')"
exit 1
