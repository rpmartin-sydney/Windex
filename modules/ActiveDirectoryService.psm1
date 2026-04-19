function Invoke-OnboardWorkflow {
    param($Config, $Payload)

    $steps = [System.Collections.Generic.List[object]]::new()
    try {
        Import-Module ActiveDirectory -ErrorAction Stop
        $steps.Add(@{ step = 'validate'; status = 'ok'; detail = 'Payload validated.' })

        if (-not $Payload.userSamAccountName -or -not $Payload.departmentKey) {
            throw 'userSamAccountName and departmentKey are required.'
        }

        $dept = $Config.departments.$($Payload.departmentKey)
        if (-not $dept) { throw "Unknown departmentKey: $($Payload.departmentKey)" }

        $user = Get-ADUser -Identity $Payload.userSamAccountName -Properties DistinguishedName, MemberOf
        $steps.Add(@{ step = 'find-user'; status = 'ok'; detail = $user.DistinguishedName })

        if ($Payload.computerName) {
            $computer = Get-ADComputer -Identity $Payload.computerName -Properties DistinguishedName
            $steps.Add(@{ step = 'find-computer'; status = 'ok'; detail = $computer.DistinguishedName })
        }

        Move-ADObject -Identity $user.DistinguishedName -TargetPath $dept.userOu
        $steps.Add(@{ step = 'move-user-ou'; status = 'ok'; detail = $dept.userOu })

        if ($computer) {
            Move-ADObject -Identity $computer.DistinguishedName -TargetPath $dept.computerOu
            $steps.Add(@{ step = 'move-computer-ou'; status = 'ok'; detail = $dept.computerOu })
        }

        foreach ($group in $dept.groups) {
            Add-ADGroupMember -Identity $group -Members $user.SamAccountName
            $steps.Add(@{ step = 'add-group'; status = 'ok'; detail = $group })
        }

        # GPOs are generally linked to OUs rather than added directly to users/computers.
        $steps.Add(@{ step = 'gpo-note'; status = 'info'; detail = 'Ensure required GPOs are linked to target OUs.' })

        return New-WorkflowResult -Ok $true -Message 'Onboarding workflow completed.' -Steps $steps
    }
    catch {
        $steps.Add(@{ step = 'error'; status = 'failed'; detail = $_.Exception.Message })
        return New-WorkflowResult -Ok $false -Message 'Onboarding workflow failed.' -Steps $steps
    }
}

function Invoke-OffboardWorkflow {
    param($Config, $Payload)

    $steps = [System.Collections.Generic.List[object]]::new()
    try {
        Import-Module ActiveDirectory -ErrorAction Stop
        $archive = $Config.offboarding.archiveOu
        $disabledGroups = @($Config.offboarding.disableGroups)

        $user = Get-ADUser -Identity $Payload.userSamAccountName -Properties DistinguishedName, MemberOf
        Disable-ADAccount -Identity $user.SamAccountName
        $steps.Add(@{ step = 'disable-user'; status = 'ok'; detail = $user.SamAccountName })

        Move-ADObject -Identity $user.DistinguishedName -TargetPath $archive
        $steps.Add(@{ step = 'move-user-archive'; status = 'ok'; detail = $archive })

        foreach ($groupDn in $user.MemberOf) {
            Remove-ADGroupMember -Identity $groupDn -Members $user.SamAccountName -Confirm:$false
        }
        $steps.Add(@{ step = 'remove-groups'; status = 'ok'; detail = 'Removed existing memberships.' })

        foreach ($group in $disabledGroups) {
            Add-ADGroupMember -Identity $group -Members $user.SamAccountName
            $steps.Add(@{ step = 'add-disabled-group'; status = 'ok'; detail = $group })
        }

        if ($Payload.computerName) {
            $computer = Get-ADComputer -Identity $Payload.computerName -Properties DistinguishedName
            Disable-ADAccount -Identity $computer.DistinguishedName
            Move-ADObject -Identity $computer.DistinguishedName -TargetPath $Config.offboarding.computerArchiveOu
            $steps.Add(@{ step = 'archive-computer'; status = 'ok'; detail = $Payload.computerName })
        }

        return New-WorkflowResult -Ok $true -Message 'Offboarding workflow completed.' -Steps $steps
    }
    catch {
        $steps.Add(@{ step = 'error'; status = 'failed'; detail = $_.Exception.Message })
        return New-WorkflowResult -Ok $false -Message 'Offboarding workflow failed.' -Steps $steps
    }
}

function Invoke-DepartmentMoveWorkflow {
    param($Config, $Payload)

    $steps = [System.Collections.Generic.List[object]]::new()
    try {
        Import-Module ActiveDirectory -ErrorAction Stop
        $dept = $Config.departments.$($Payload.departmentKey)
        if (-not $dept) { throw "Unknown departmentKey: $($Payload.departmentKey)" }

        $user = Get-ADUser -Identity $Payload.userSamAccountName -Properties DistinguishedName
        Move-ADObject -Identity $user.DistinguishedName -TargetPath $dept.userOu
        $steps.Add(@{ step = 'move-user-ou'; status = 'ok'; detail = $dept.userOu })

        if ($Payload.computerName) {
            $computer = Get-ADComputer -Identity $Payload.computerName -Properties DistinguishedName
            Move-ADObject -Identity $computer.DistinguishedName -TargetPath $dept.computerOu
            $steps.Add(@{ step = 'move-computer-ou'; status = 'ok'; detail = $dept.computerOu })
        }

        foreach ($group in $dept.groups) {
            Add-ADGroupMember -Identity $group -Members $Payload.userSamAccountName
            $steps.Add(@{ step = 'add-group'; status = 'ok'; detail = $group })
        }

        return New-WorkflowResult -Ok $true -Message 'Department move completed.' -Steps $steps
    }
    catch {
        $steps.Add(@{ step = 'error'; status = 'failed'; detail = $_.Exception.Message })
        return New-WorkflowResult -Ok $false -Message 'Department move failed.' -Steps $steps
    }
}

Export-ModuleMember -Function *
