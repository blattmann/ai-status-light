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

$config = Get-Content -Raw $ConfigFile | ConvertFrom-Json

$primaryHost = if ($HostName) { $HostName } else { $config.hostname }
$fallbackHost = $config.fallback_ip

$buttonNames = @{
    red    = "Needs You - Red"
    yellow = "Working - Yellow"
    green  = "Done - Green"
    off    = "Off"
}

$encodedButton = [Uri]::EscapeDataString($buttonNames[$State])

function Resolve-HostAddress([string]$TargetHost) {
    if (-not $TargetHost) { return $null }
    if ($TargetHost -match '^\d+\.\d+\.\d+\.\d+$') { return $TargetHost }
    try {
        $resolved = [System.Net.Dns]::GetHostAddresses($TargetHost) |
            Where-Object { $_.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork } |
            Select-Object -First 1
        if ($resolved) { return $resolved.ToString() }
    } catch {}
    return $null
}

function Send-Status([string]$TargetHost, [string]$ResolvedAddress) {
    try {
        $requestUri = if ($ResolvedAddress) { [System.Uri]::new("http://$ResolvedAddress/button/$encodedButton/press") } else { [System.Uri]::new("http://$TargetHost/button/$encodedButton/press") }
        $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Post, $requestUri)
        if ($TargetHost -and $TargetHost -notmatch '^\d+\.\d+\.\d+\.\d+$') {
            $request.Headers.Host = $TargetHost
        }
        $client = [System.Net.Http.HttpClient]::new()
        $client.Timeout = [TimeSpan]::FromSeconds(2)
        $response = $client.SendAsync($request).GetAwaiter().GetResult()
        return $response.IsSuccessStatusCode
    } catch {
        return $false
    }
}

$attemptedTargets = @()
function Try-Target([string]$TargetHost) {
    $resolvedAddress = Resolve-HostAddress $TargetHost
    if ($resolvedAddress) {
        $targetDescription = "$TargetHost (resolved $resolvedAddress)"
    } else {
        $targetDescription = $TargetHost
    }
    $script:attemptedTargets += $targetDescription
    return (Send-Status $TargetHost $resolvedAddress)
}

if (Try-Target $primaryHost) { exit 0 }
if ($fallbackHost -and $fallbackHost -ne $primaryHost -and (Try-Target $fallbackHost)) { exit 0 }

Write-Error "Could not reach AI Status Light. Attempted: $($attemptedTargets -join '; ')"
exit 1
