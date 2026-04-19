param(
    [int]$Port = 8085,
    [string]$ConfigPath = "$PSScriptRoot/config/appsettings.json"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$modulesPath = Join-Path $PSScriptRoot 'modules'
Import-Module (Join-Path $modulesPath 'Helpers.psm1') -Force
Import-Module (Join-Path $modulesPath 'ActiveDirectoryService.psm1') -Force
Import-Module (Join-Path $modulesPath 'CloudService.psm1') -Force
Import-Module (Join-Path $modulesPath 'RemoteOpsService.psm1') -Force
Import-Module (Join-Path $modulesPath 'DomainControllerTools.psm1') -Force

$config = Get-AppConfig -Path $ConfigPath
$listener = [System.Net.HttpListener]::new()
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "WinAdminPortal listening on http://localhost:$Port"
Start-Process "http://localhost:$Port"

try {
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        try {
            $request = $context.Request
            $response = $context.Response
            $path = $request.Url.AbsolutePath.TrimStart('/')

            if ([string]::IsNullOrWhiteSpace($path)) { $path = 'index.html' }

            switch -Regex ($path) {
                '^api/health$' {
                    Write-JsonResponse -Response $response -Object @{
                        ok = $true
                        time = (Get-Date).ToString('s')
                        version = '0.1.0'
                    }
                    continue
                }
                '^api/onboard$' {
                    $payload = Read-JsonBody -Request $request
                    $result = Invoke-OnboardWorkflow -Config $config -Payload $payload
                    Write-JsonResponse -Response $response -Object $result
                    continue
                }
                '^api/offboard$' {
                    $payload = Read-JsonBody -Request $request
                    $result = Invoke-OffboardWorkflow -Config $config -Payload $payload
                    Write-JsonResponse -Response $response -Object $result
                    continue
                }
                '^api/move$' {
                    $payload = Read-JsonBody -Request $request
                    $result = Invoke-DepartmentMoveWorkflow -Config $config -Payload $payload
                    Write-JsonResponse -Response $response -Object $result
                    continue
                }
                '^api/reset-password$' {
                    $payload = Read-JsonBody -Request $request
                    $result = Invoke-PasswordResetWorkflow -Config $config -Payload $payload
                    Write-JsonResponse -Response $response -Object $result
                    continue
                }
                '^api/remote-command$' {
                    $payload = Read-JsonBody -Request $request
                    $result = Invoke-RemoteCommandWorkflow -Config $config -Payload $payload
                    Write-JsonResponse -Response $response -Object $result
                    continue
                }
                '^api/restart$' {
                    $payload = Read-JsonBody -Request $request
                    $result = Invoke-RestartWorkflow -Config $config -Payload $payload
                    Write-JsonResponse -Response $response -Object $result
                    continue
                }
                '^api/cloud/summary$' {
                    $result = Get-CloudAdminSummary -Config $config
                    Write-JsonResponse -Response $response -Object $result
                    continue
                }
                default {
                    $filePath = Join-Path $PSScriptRoot (Join-Path 'ui' $path)
                    if (-not (Test-Path $filePath)) {
                        $response.StatusCode = 404
                        Write-BytesResponse -Response $response -Bytes ([Text.Encoding]::UTF8.GetBytes('Not found')) -ContentType 'text/plain; charset=utf-8'
                        continue
                    }
                    $bytes = [System.IO.File]::ReadAllBytes($filePath)
                    $contentType = Get-ContentType -Path $filePath
                    Write-BytesResponse -Response $response -Bytes $bytes -ContentType $contentType
                    continue
                }
            }
        }
        catch {
            Write-Host $_ -ForegroundColor Red
            try {
                $context.Response.StatusCode = 500
                Write-JsonResponse -Response $context.Response -Object @{
                    ok = $false
                    error = $_.Exception.Message
                }
            } catch {}
        }
    }
}
finally {
    $listener.Stop()
    $listener.Close()
}
