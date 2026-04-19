function Get-AppConfig {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        throw "Config file not found: $Path"
    }
    return (Get-Content $Path -Raw | ConvertFrom-Json -Depth 10)
}

function Get-ContentType {
    param([string]$Path)
    switch ([IO.Path]::GetExtension($Path).ToLowerInvariant()) {
        '.html' { 'text/html; charset=utf-8' }
        '.css'  { 'text/css; charset=utf-8' }
        '.js'   { 'application/javascript; charset=utf-8' }
        '.json' { 'application/json; charset=utf-8' }
        default { 'application/octet-stream' }
    }
}

function Read-JsonBody {
    param($Request)
    $reader = New-Object IO.StreamReader($Request.InputStream, $Request.ContentEncoding)
    $body = $reader.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($body)) { return @{} }
    return $body | ConvertFrom-Json -Depth 10
}

function Write-BytesResponse {
    param($Response, [byte[]]$Bytes, [string]$ContentType)
    $Response.ContentType = $ContentType
    $Response.ContentLength64 = $Bytes.Length
    $Response.OutputStream.Write($Bytes, 0, $Bytes.Length)
    $Response.OutputStream.Close()
}

function Write-JsonResponse {
    param($Response, $Object)
    $json = $Object | ConvertTo-Json -Depth 10
    $bytes = [Text.Encoding]::UTF8.GetBytes($json)
    Write-BytesResponse -Response $Response -Bytes $bytes -ContentType 'application/json; charset=utf-8'
}

function New-WorkflowResult {
    param(
        [bool]$Ok,
        [string]$Message,
        [array]$Steps = @(),
        $Data = $null
    )
    [pscustomobject]@{
        ok = $Ok
        message = $Message
        steps = $Steps
        data = $Data
        at = (Get-Date).ToString('s')
    }
}

Export-ModuleMember -Function *
