function Invoke-RemoteCommandWorkflow {
    param($Config, $Payload)

    $steps = [System.Collections.Generic.List[object]]::new()
    try {
        $session = $null
        if ($Payload.credentialUser -and $Payload.credentialPassword) {
            $secure = ConvertTo-SecureString $Payload.credentialPassword -AsPlainText -Force
            $cred = [pscredential]::new($Payload.credentialUser, $secure)
            $session = New-PSSession -ComputerName $Payload.targetComputer -Credential $cred
        } else {
            $session = New-PSSession -ComputerName $Payload.targetComputer
        }
        $steps.Add(@{ step = 'open-session'; status = 'ok'; detail = $Payload.targetComputer })

        $scriptBlock = [scriptblock]::Create($Payload.command)
        $output = Invoke-Command -Session $session -ScriptBlock $scriptBlock 2>&1 | Out-String
        $steps.Add(@{ step = 'run-command'; status = 'ok'; detail = 'Command executed.' })

        if ($session) { Remove-PSSession -Session $session }

        return New-WorkflowResult -Ok $true -Message 'Remote command completed.' -Steps $steps -Data @{
            output = $output
        }
    }
    catch {
        $steps.Add(@{ step = 'error'; status = 'failed'; detail = $_.Exception.Message })
        return New-WorkflowResult -Ok $false -Message 'Remote command failed.' -Steps $steps
    }
}

function Invoke-RestartWorkflow {
    param($Config, $Payload)

    $steps = [System.Collections.Generic.List[object]]::new()
    try {
        $preScript = {
            param($ApprovedApps)
            $runOnce = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\RunOnce'
            New-Item -Path $runOnce -Force | Out-Null
            foreach ($app in $ApprovedApps) {
                New-ItemProperty -Path $runOnce -Name ([guid]::NewGuid().ToString()) -PropertyType String -Value $app -Force | Out-Null
            }
        }

        Invoke-Command -ComputerName $Payload.targetComputer -ScriptBlock $preScript -ArgumentList (, $Payload.approvedApps)
        $steps.Add(@{ step = 'stage-approved-apps'; status = 'ok'; detail = 'RunOnce entries created.' })

        Restart-Computer -ComputerName $Payload.targetComputer -Force -Wait -For PowerShell -Timeout 600 -Delay 3
        $steps.Add(@{ step = 'restart'; status = 'ok'; detail = 'Computer restarted and PowerShell is reachable.' })

        return New-WorkflowResult -Ok $true -Message 'Restart workflow completed.' -Steps $steps
    }
    catch {
        $steps.Add(@{ step = 'error'; status = 'failed'; detail = $_.Exception.Message })
        return New-WorkflowResult -Ok $false -Message 'Restart workflow failed.' -Steps $steps
    }
}

Export-ModuleMember -Function *
