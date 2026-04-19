function Connect-CloudAdmin {
    param($Config)
    Import-Module Microsoft.Graph.Authentication -ErrorAction Stop
    $scopes = @(
        'User.ReadWrite.All',
        'Group.ReadWrite.All',
        'DeviceManagementManagedDevices.ReadWrite.All',
        'CloudPC.ReadWrite.All'
    )
    Connect-MgGraph -Scopes $scopes -NoWelcome | Out-Null
}

function Invoke-PasswordResetWorkflow {
    param($Config, $Payload)
    $steps = [System.Collections.Generic.List[object]]::new()
    try {
        Connect-CloudAdmin -Config $Config
        Import-Module Microsoft.Graph.Users -ErrorAction Stop

        $user = Get-MgUser -UserId $Payload.userPrincipalName -ErrorAction Stop
        $steps.Add(@{ step = 'find-entra-user'; status = 'ok'; detail = $user.UserPrincipalName })

        $body = @{
            passwordProfile = @{
                forceChangePasswordNextSignIn = $true
                password = $Payload.newPassword
            }
        }
        Update-MgUser -UserId $user.Id -BodyParameter $body
        $steps.Add(@{ step = 'reset-password'; status = 'ok'; detail = 'Password changed and forceChangePasswordNextSignIn set.' })

        return New-WorkflowResult -Ok $true -Message 'Password reset completed.' -Steps $steps
    }
    catch {
        $steps.Add(@{ step = 'error'; status = 'failed'; detail = $_.Exception.Message })
        return New-WorkflowResult -Ok $false -Message 'Password reset failed.' -Steps $steps
    }
}

function Get-CloudAdminSummary {
    param($Config)
    try {
        Connect-CloudAdmin -Config $Config
        Import-Module Microsoft.Graph.DeviceManagement.Administration -ErrorAction Stop
        $policies = Get-MgDeviceManagementVirtualEndpointProvisioningPolicy -All
        return New-WorkflowResult -Ok $true -Message 'Cloud summary loaded.' -Data @{
            provisioningPolicies = $policies | Select-Object id, displayName, description
        }
    }
    catch {
        return New-WorkflowResult -Ok $false -Message 'Cloud summary failed.' -Steps @(@{ step = 'error'; status = 'failed'; detail = $_.Exception.Message })
    }
}

Export-ModuleMember -Function *
