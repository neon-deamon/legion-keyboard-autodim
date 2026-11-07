<#
  KeyboardAutoDim - MacBook-style keyboard backlight timeout for Windows "Dynamic Lighting" keyboards.

  Fades the keyboard backlight out after N seconds without keyboard/touchpad/mouse input
  and fades it back in on the next input. Works by changing the Windows Dynamic Lighting
  brightness (HKCU\Software\Microsoft\Lighting). Developed and tested on a
  Lenovo Legion 7 15ASH11 (RGB keyboard, HID LampArray VID 048D / PID C115).

  Settings: settings.json next to this script (all optional).
#>

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

# ---------------------------------------------------------------- settings
$cfg = [ordered]@{
  TimeoutSeconds = 6       # idle time before the light fades out
  FadeOutMs      = 3000    # fade-out duration
  FadeInMs       = 500     # fade-in duration
  DeviceFilter   = ''      # optional regex on the device key name, e.g. 'VID_048D&PID_C115'
}
$cfgFile = Join-Path $PSScriptRoot 'settings.json'
if (Test-Path $cfgFile) {
  try {
    $j = Get-Content -Raw $cfgFile | ConvertFrom-Json
    foreach ($k in @($cfg.Keys)) { if ($null -ne $j.$k) { $cfg[$k] = $j.$k } }
  } catch {}
}
$TimeoutSeconds = [double]$cfg.TimeoutSeconds
$FadeOutMs = [int]$cfg.FadeOutMs
$FadeInMs = [int]$cfg.FadeInMs

# ---------------------------------------------------------------- single instance
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\KeyboardAutoDim', [ref]$createdNew)
if (-not $createdNew) { exit 0 }
$stopEvent = New-Object System.Threading.EventWaitHandle($false, [System.Threading.EventResetMode]::ManualReset, 'Local\KeyboardAutoDim_Stop')
$stopEvent.Reset() | Out-Null

Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class IdleInfo {
  [StructLayout(LayoutKind.Sequential)] struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }
  [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LASTINPUTINFO p);
  public static uint IdleMs() {
    var i = new LASTINPUTINFO(); i.cbSize = (uint)Marshal.SizeOf(i);
    if (!GetLastInputInfo(ref i)) return 0;
    unchecked { return (uint)Environment.TickCount - i.dwTime; }
  }
}
'@

# ---------------------------------------------------------------- state / log
$stateDir  = Join-Path $env:LOCALAPPDATA 'KeyboardAutoDim'
$stateFile = Join-Path $stateDir 'brightness.txt'
$logFile   = Join-Path $stateDir 'log.txt'
New-Item -ItemType Directory -Force -Path $stateDir | Out-Null
function Log($t) {
  try {
    if ((Test-Path $logFile) -and (Get-Item $logFile).Length -gt 200KB) { Remove-Item $logFile -Force }
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $t" | Out-File $logFile -Append -Encoding utf8
  } catch {}
}

# ---------------------------------------------------------------- Dynamic Lighting registry
$rootKey = 'HKCU:\Software\Microsoft\Lighting'

function Get-DeviceKeys {
  $all = @(Get-ChildItem "$rootKey\Devices" -ErrorAction SilentlyContinue)
  if ($cfg.DeviceFilter) { $all = @($all | Where-Object { $_.PSChildName -match $cfg.DeviceFilter }) }
  # Prefer devices on which Dynamic Lighting is enabled (old, disconnected devices stay in the registry)
  $enabled = @($all | Where-Object { (Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue).AmbientLightingEnabled -eq 1 })
  if ($enabled.Count -gt 0) { $all = $enabled }
  $all | ForEach-Object { $_.PSPath }
}

$script:keys = @(Get-DeviceKeys)
if ($script:keys.Count -eq 0) { Log 'No Dynamic Lighting device found in the registry. Exiting.'; exit 1 }
Log ("Devices: " + (($script:keys | ForEach-Object { Split-Path $_ -Leaf }) -join ', '))

function Read-Brightness { [int](Get-ItemProperty -LiteralPath $script:keys[0] -Name Brightness).Brightness }
function Write-Brightness([int]$v) {
  if ($v -lt 0) { $v = 0 }; if ($v -gt 100) { $v = 100 }
  foreach ($k in $script:keys) { Set-ItemProperty -LiteralPath $k -Name Brightness -Value $v -Type DWord }
  # Also write the global value: only then does Windows apply the change immediately,
  # without the Dynamic Lighting settings page being open.
  Set-ItemProperty -LiteralPath $rootKey -Name Brightness -Value $v -Type DWord
  $script:written = $v
}

# Target brightness (recover if we were stopped while faded out)
$script:target = Read-Brightness
if ($script:target -le 0) {
  $script:target = 50
  try { $saved = [int](Get-Content $stateFile -ErrorAction Stop); if ($saved -gt 0) { $script:target = $saved } } catch {}
  Write-Brightness $script:target
}
$script:written = Read-Brightness
Set-Content $stateFile $script:target
Log "Started. Target=$($script:target)% Timeout=$TimeoutSeconds s FadeOut=$FadeOutMs ms FadeIn=$FadeInMs ms"

# ---------------------------------------------------------------- state machine
# 'on' -> 'fadeout' -> 'off' -> 'fadein' -> 'on'
$script:state = 'on'
$script:level = [double]$script:target
$script:fadeStart = [DateTime]::Now
$script:fadeFrom = $script:level
$script:paused = $false
$script:lastCheck = [DateTime]::Now

function Start-Fade([string]$to) {
  $script:state = $to; $script:fadeStart = [DateTime]::Now; $script:fadeFrom = $script:level
}

# ---------------------------------------------------------------- tray icon
$tray = New-Object System.Windows.Forms.NotifyIcon
$tray.Icon = [System.Drawing.SystemIcons]::Information
$tray.Text = "Keyboard light: off after $TimeoutSeconds s"
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$pauseItem = $menu.Items.Add('Pause')
$exitItem = $menu.Items.Add('Exit')
$tray.ContextMenuStrip = $menu
$tray.Visible = $true

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 30

$pauseItem.Add_Click({
  $script:paused = -not $script:paused
  if ($script:paused) {
    Write-Brightness $script:target; $script:level = $script:target; $script:state = 'on'
    $pauseItem.Text = 'Resume'; $tray.Text = 'Keyboard light: paused'
  } else {
    $pauseItem.Text = 'Pause'; $tray.Text = "Keyboard light: off after $TimeoutSeconds s"
  }
})
$script:quit = {
  $timer.Stop()
  try { Write-Brightness $script:target } catch {}
  Set-Content $stateFile $script:target
  Log 'Stopped, brightness restored.'
  $tray.Visible = $false; $tray.Dispose()
  [System.Windows.Forms.Application]::Exit()
}
$exitItem.Add_Click($script:quit)

$timer.Add_Tick({
  try {
    if ($stopEvent.WaitOne(0)) { & $script:quit; return }
    if ($script:paused) { return }
    $active = [IdleInfo]::IdleMs() -lt ($TimeoutSeconds * 1000)
    $now = [DateTime]::Now

    switch ($script:state) {
      'on' {
        # Pick up brightness changes you make yourself in Windows Settings
        if (($now - $script:lastCheck).TotalMilliseconds -ge 1000) {
          $script:lastCheck = $now
          $cur = Read-Brightness
          if ($cur -ne $script:written -and $cur -gt 0) {
            $script:target = $cur; $script:written = $cur; $script:level = $cur
            Set-Content $stateFile $cur; Log "New target brightness: $cur%"
          }
        }
        if (-not $active) { Start-Fade 'fadeout' }
      }
      'off' { if ($active) { Start-Fade 'fadein' } }
      'fadeout' {
        if ($active) { Start-Fade 'fadein'; return }
        $t = [Math]::Min(1.0, ($now - $script:fadeStart).TotalMilliseconds / $FadeOutMs)
        $e = 0.5 - 0.5 * [Math]::Cos([Math]::PI * $t)          # smooth S-curve
        $script:level = $script:fadeFrom * [Math]::Pow(1 - $e, 2.2)   # perceptually even (gamma 2.2)
        $v = [int][Math]::Round($script:level)
        if ($v -ne $script:written) { Write-Brightness $v }
        if ($t -ge 1) { Write-Brightness 0; $script:level = 0; $script:state = 'off' }
      }
      'fadein' {
        $t = [Math]::Min(1.0, ($now - $script:fadeStart).TotalMilliseconds / $FadeInMs)
        $e = 0.5 - 0.5 * [Math]::Cos([Math]::PI * $t)
        $pf = [Math]::Pow([Math]::Max(0, $script:fadeFrom) / [Math]::Max(1, $script:target), 1 / 2.2)
        $script:level = $script:target * [Math]::Pow($pf + (1 - $pf) * $e, 2.2)
        $v = [int][Math]::Round($script:level)
        if ($v -ne $script:written) { Write-Brightness $v }
        if ($t -ge 1) { Write-Brightness $script:target; $script:level = $script:target; $script:state = 'on'; $script:lastCheck = $now }
      }
    }
  } catch { Log ("Error: " + $_.Exception.Message) }
})

$timer.Start()
[System.Windows.Forms.Application]::Run()
$mutex.ReleaseMutex()
