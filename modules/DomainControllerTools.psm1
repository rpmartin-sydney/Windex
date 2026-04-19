function Get-BestDomainController {
    [CmdletBinding()]
    param(
        [string]$DomainName,
        [switch]$PreferPDC
    )

    try {
        Import-Module ActiveDirectory -ErrorAction Stop
    }
    catch {
        throw "ActiveDirectory module is required on the admin host."
    }

    try {
        if ($PreferPDC) {
            if ($DomainName) {
                $domain = Get-ADDomain -Server $DomainName -ErrorAction Stop
            }
            else {
                $domain = Get-ADDomain -ErrorAction Stop
            }

            $pdcHost = $domain.PDCEmulator
            $pdcDc = Get-ADDomainController -Identity $pdcHost -ErrorAction Stop

            return [pscustomobject]@{
                HostName    = $pdcDc.HostName
                IPv4Address = $pdcDc.IPv4Address
                Site        = $pdcDc.Site
                IsPDC       = $true
                Source      = "PDCEmulator"
            }
        }

        $dc = if ($DomainName) {
            Get-ADDomainController -Discover -DomainName $DomainName -ErrorAction Stop
        }
        else {
            Get-ADDomainController -Discover -ErrorAction Stop
        }

        [pscustomobject]@{
            HostName    = $dc.HostName
            IPv4Address = $dc.IPv4Address
            Site        = $dc.Site
            IsPDC       = $false
            Source      = "Discover"
        }
    }
    catch {
        throw "Failed to discover a domain controller. $($_.Exception.Message)"
    }
}

function Test-DomainControllerConnection {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$HostName
    )

    try {
        $ok = Test-Connection -ComputerName $HostName -Count 1 -Quiet -ErrorAction Stop
        return $ok
    }
    catch {
        return $false
    }
}

function Get-OperationalDomainController {
    [CmdletBinding()]
    param(
        [string]$DomainName,
        [switch]$PreferPDC
    )

    $candidates = @()

    if ($PreferPDC) {
        try {
            $candidates += Get-BestDomainController -DomainName $DomainName -PreferPDC
        }
        catch {}
    }

    try {
        $candidates += Get-BestDomainController -DomainName $DomainName
    }
    catch {}

    foreach ($dc in ($candidates | Group-Object HostName | ForEach-Object { $_.Group[0] })) {
        if (Test-DomainControllerConnection -HostName $dc.HostName) {
            return $dc
        }
    }

    throw "No reachable domain controller found."
}

Export-ModuleMember -Function Get-BestDomainController, Test-DomainControllerConnection, Get-OperationalDomainController