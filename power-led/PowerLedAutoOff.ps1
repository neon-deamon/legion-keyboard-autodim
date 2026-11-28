# PowerLedAutoOff - turns the Lenovo Legion power button LED off a few seconds
# after logon and after every power mode change (Fn + Q).
# Needs admin rights (Lenovo WMI). Started by the scheduled task "PowerLedAutoOff".

$ErrorActionPreference = 'Stop'

$cfg = @{ OffDelaySeconds = 3; OnLevel = 4; OffLevel = 1; PollMs = 250; CheckSeconds = 2 }
$cfgPath = Join-Path $PSScriptRoot 'settings.json'
if (Test-Path $cfgPath) {
    try { (Get-Content $cfgPath -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $cfg[$_.Name] = $_.Value } } catch {}
}

$logDir = Join-Path $env:LOCALAPPDATA 'PowerLedAutoOff'
New-Item -ItemType Directory -Force $logDir | Out-Null
$logFile = Join-Path $logDir 'log.txt'
function Log($t) {
    try {
        if ((Test-Path $logFile) -and (Get-Item $logFile).Length -gt 200KB) { Move-Item $logFile "$logFile.old" -Force }
        Add-Content $logFile "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $t"
    } catch {}
}

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Global\PowerLedAutoOff', [ref]$created)
if (-not $created) { exit }

$script:lm = $null; $script:gz = $null
function Init {
    $script:lm = Get-CimInstance -Namespace root\WMI -ClassName LENOVO_LIGHTING_METHOD | Select-Object -First 1
    $script:gz = Get-CimInstance -Namespace root\WMI -ClassName LENOVO_GAMEZONE_DATA | Select-Object -First 1
    if (-not $script:lm -or -not $script:gz) { throw 'Lenovo WMI not available' }
}
# 1 = Quiet (blue), 2 = Balance (white), 3 = Performance (red), 255 = Custom (purple)
function Get-Mode { [int](Invoke-CimMethod -InputObject $script:gz -MethodName GetSmartFanMode).Data }
# Lighting_ID 4 = power button LED, brightness level 1 = off ... 4 = full
function Get-Led  { [int](Invoke-CimMethod -InputObject $script:lm -MethodName Get_Lighting_Current_Status -Arguments @{ Lighting_ID = [byte]4 }).Current_Brightness_Level }
function Set-Led($lvl) {
    [void](Invoke-CimMethod -InputObject $script:lm -MethodName Set_Lighting_Current_Status -Arguments @{ Lighting_ID = [byte]4; Current_State_Type = [byte]1; Current_Brightness_Level = [byte]$lvl })
}

# WMI may not be ready right after logon
for ($i = 0; $i -lt 60; $i++) { try { Init; break } catch { Start-Sleep 2 } }
if (-not $script:lm) { Log 'Lenovo WMI not available - exiting'; exit }

$mode = Get-Mode
$ledOn = $true
$offAt = (Get-Date).AddSeconds($cfg.OffDelaySeconds)
$lastCheck = Get-Date
Log "Started. Mode=$mode OffDelay=$($cfg.OffDelaySeconds)s OnLevel=$($cfg.OnLevel) OffLevel=$($cfg.OffLevel)"

while ($true) {
    try {
        $now = Get-Date
        $m = Get-Mode
        if ($m -ne $mode) {
            Log "Mode $mode -> $m"
            $mode = $m
            Set-Led $cfg.OnLevel
            $ledOn = $true
            $offAt = $now.AddSeconds($cfg.OffDelaySeconds)
        }
        if ($ledOn -and $now -ge $offAt) {
            Set-Led $cfg.OffLevel
            $ledOn = $false
            $lastCheck = $now
        }
        elseif (-not $ledOn -and ($now - $lastCheck).TotalSeconds -ge $cfg.CheckSeconds) {
            # firmware turns the LED back on e.g. after sleep - switch it off again
            if ((Get-Led) -ne $cfg.OffLevel) { Set-Led $cfg.OffLevel; Log 'LED was on again - switched off' }
            $lastCheck = $now
        }
    } catch {
        Log "Error: $($_.Exception.Message)"
        Start-Sleep 2
        try { Init } catch {}
    }
    Start-Sleep -Milliseconds $cfg.PollMs
}
