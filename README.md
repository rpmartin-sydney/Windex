# WinAdminPortal

PowerShell-based admin portal with an HTML UI for:
- onboarding a user and computer
- offboarding a user and computer
- moving a user/computer to a department OU
- adding AD groups by department mapping
- resetting Microsoft Entra passwords
- running remote PowerShell commands and showing CLI output
- restarting remote computers and waiting for PowerShell to come back
- reading Windows 365 / Azure provisioning policy summary

## What this scaffold does
This is a working starter app, not a finished production product. It hosts a small local web server from PowerShell and serves a browser UI.

## Requirements
- PowerShell 7+
- RSAT ActiveDirectory module on the admin workstation or server
- WinRM enabled for remote command/restart features
- Microsoft Graph PowerShell modules for cloud actions
  - Microsoft.Graph.Authentication
  - Microsoft.Graph.Users
  - Microsoft.Graph.DeviceManagement.Administration
- Rights in AD / Entra / Intune / Windows 365 appropriate to each action

## Start
```powershell
pwsh -ExecutionPolicy Bypass -File .\app.ps1 -Port 8085
```

## Important design notes
- GPOs are usually linked to OUs, not directly “added” to users or computers. This app moves objects into target OUs and adds security groups; you should link the required GPOs to those OUs.
- Password reset is implemented with Microsoft Graph `Update-MgUser` and `passwordProfile`.
- Restart with reopening apps is **best effort only**. The app writes approved executable paths into `RunOnce` before restart. It cannot restore every app session exactly as it was.
- Remote commands use PowerShell remoting and will return combined stdout/stderr as text.

## Production improvements to add next
- Authentication and RBAC
- Audit logging to file + SIEM
- Secret storage using Windows Credential Manager or Azure Key Vault
- Safer command allow-list for remote execution
- Background job queue for long-running actions
- Confirmation dialogs for destructive actions
- More Azure/Windows 365 actions: reprovision Cloud PC, resize, restore, assign policies, sync device actions
- Packaging as a signed executable with WebView2 or as a Windows service
