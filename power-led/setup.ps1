param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'
$task = 'PowerLedAutoOff'

function Stop-Watcher {
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object { $_.CommandLine -like '*PowerLedAutoOff.ps1*' } |
        ForEach-Object { Invoke-CimMethod -InputObject $_ -MethodName Terminate | Out-Null }
}

try {
    Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue
    Stop-Watcher

    if ($Uninstall) {
        $lm = Get-CimInstance -Namespace root\WMI -ClassName LENOVO_LIGHTING_METHOD | Select-Object -First 1
        [void](Invoke-CimMethod -InputObject $lm -MethodName Set_Lighting_Current_Status -Arguments @{ Lighting_ID = [byte]4; Current_State_Type = [byte]1; Current_Brightness_Level = [byte]4 })
        Write-Host 'PowerLedAutoOff removed, power LED is on again.' -ForegroundColor Green
    } else {
        $user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        $vbs = Join-Path $PSScriptRoot 'PowerLedAutoOff.vbs'
        $action = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument "`"$vbs`""
        $trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
        $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
        $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
        Register-ScheduledTask -TaskName $task -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force | Out-Null
        Start-ScheduledTask -TaskName $task
        Write-Host 'PowerLedAutoOff installed and started.' -ForegroundColor Green
    }
} catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
}
Start-Sleep 4
