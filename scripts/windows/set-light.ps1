param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("red", "yellow", "green", "off")]
    [string]$State,

    [string]$HostName,

    [string]$ConfigFile = "$env:USERPROFILE\esphome\ai-status-light.config.json"
)

$config = if (Test-Path $ConfigFile) {
    Get-Content -Raw $ConfigFile | ConvertFrom-Json
} else {
    [PSCustomObject]@{ hostname = "ai-light-work.local"; fallback_ip = "" }
}

$primaryHost = if ($HostName) { $HostName } else { $config.hostname }
$fallbackHost = $config.fallback_ip

$buttonNames = @{
    red    = "Needs You - Red"
    yellow = "Working - Yellow"
    green  = "Done - Green"
    off    = "Off"
}

$encodedButton = [Uri]::EscapeDataString($buttonNames[$State])

function Send-Status([string]$TargetHost) {
    try {
        $uri = "http://$TargetHost/button/$encodedButton/press"
        Invoke-WebRequest -Uri $uri -Method Post -TimeoutSec 2 -UseBasicParsing | Out-Null
        return $true
    } catch {
        return $false
    }
}

if (Send-Status $primaryHost) { exit 0 }
if ($fallbackHost -and $fallbackHost -ne $primaryHost -and (Send-Status $fallbackHost)) { exit 0 }

Write-Error "Could not reach AI Status Light at $primaryHost or $fallbackHost"
exit 1
