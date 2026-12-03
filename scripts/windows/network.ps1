function Resolve-StatusLightIp([string]$TargetHost) {
    if (-not $TargetHost) { return $null }
    try {
        $addresses = [System.Net.Dns]::GetHostAddresses($TargetHost)
        foreach ($address in $addresses) {
            if ($address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork) {
                return $address.ToString()
            }
        }
    } catch {}
    return $null
}

function Get-StatusLightHttpCode([string]$TargetHost, [string]$Address, [string]$Path) {
    $response = $null
    try {
        $request = [System.Net.WebRequest]::CreateHttp("http://$Address$Path")
        $request.Host = $TargetHost
        $request.Proxy = $null
        $request.AllowAutoRedirect = $false
        $request.Timeout = 5000
        $response = $request.GetResponse()
        return [int]$response.StatusCode
    } catch [System.Net.WebException] {
        $response = $_.Exception.Response
        if ($response) { return [int]$response.StatusCode }
        throw
    } finally {
        if ($response) { $response.Dispose() }
    }
}

function Test-StatusLightNetwork([string]$TargetHost, [string]$Address, [string]$Label) {
    if (-not $Address) {
        Write-Host "WARN  $Label does not resolve to an IPv4 address: $TargetHost" -ForegroundColor Yellow
        return $false
    }

    Write-Host "PASS  $Label resolves: $TargetHost -> $Address" -ForegroundColor Green
    $client = [System.Net.Sockets.TcpClient]::new()
    try {
        $connection = $client.ConnectAsync([System.Net.IPAddress]::Parse($Address), 80)
        if (-not $connection.Wait(3000)) { throw "Connection timed out" }
        Write-Host "PASS  TCP port 80 is reachable at $Address" -ForegroundColor Green
    } catch {
        Write-Host "WARN  TCP port 80 is unreachable at $Address ($($_.Exception.GetBaseException().Message))" -ForegroundColor Yellow
        return $false
    } finally {
        $client.Dispose()
    }

    try {
        $code = Get-StatusLightHttpCode $TargetHost $Address "/"
        if ($code -ge 200 -and $code -lt 300) {
            Write-Host "PASS  $Label dashboard responded with HTTP $code at http://$TargetHost/" -ForegroundColor Green
            return $true
        }
        Write-Host "WARN  $Label dashboard returned HTTP $code at http://$TargetHost/" -ForegroundColor Yellow
    } catch {
        Write-Host "WARN  $Label TCP connection succeeded but the dashboard HTTP request failed ($($_.Exception.GetBaseException().Message))" -ForegroundColor Yellow
    }
    Write-Host "INFO  Open http://$Address/ in a browser on this computer to check the dashboard."
    return $false
}

function Update-StatusLightFallback([string]$ConfigPath, [string]$CommandName) {
    $temporaryPath = $null
    try {
        $path = (Get-Item -LiteralPath $ConfigPath -ErrorAction Stop).FullName
        $config = Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        $target = [string]$config.hostname
        $address = Resolve-StatusLightIp $target
        if ($address) {
            Write-Host "PASS  Configured hostname resolves: $target -> $address" -ForegroundColor Green
        }
        if (-not $address -or -not (Test-StatusLightNetwork $address $address "Discovered IP")) {
            Write-Host "WARN  Could not verify the light over HTTP. Run $CommandName refresh-ip once it is online." -ForegroundColor Yellow
            return $false
        }

        if ($config.fallback_ip -eq $address) {
            Write-Host "PASS  Fallback IP is already $address in $path" -ForegroundColor Green
            return $true
        }

        $config | Add-Member -NotePropertyName fallback_ip -NotePropertyValue $address -Force
        $temporaryPath = Join-Path (Split-Path -Parent $path) ([System.IO.Path]::GetRandomFileName())
        $json = $config | ConvertTo-Json -Depth 100
        [System.IO.File]::WriteAllText($temporaryPath, "$json`n")
        [System.IO.File]::Replace($temporaryPath, $path, [NullString]::Value)
        Write-Host "PASS  Saved fallback IP $address in $path" -ForegroundColor Green
        return $true
    } catch {
        Write-Host "WARN  Could not refresh the fallback IP in ${ConfigPath}: $($_.Exception.GetBaseException().Message)" -ForegroundColor Yellow
        return $false
    } finally {
        if ($temporaryPath -and (Test-Path -LiteralPath $temporaryPath)) {
            Remove-Item -LiteralPath $temporaryPath -Force -ErrorAction SilentlyContinue
        }
    }
}
