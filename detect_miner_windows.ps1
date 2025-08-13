<# 
Mining Scanner & Cleaner for Windows - v0.3 (2025-08-13)
Author: ChatGPT (Assistant)
Usage:
  1) Right-click PowerShell → "Run as administrator"
  2) Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
  3) cd <folder>
  4) .\detect_miner_windows.ps1 -ScanOnly                # just scan
     .\detect_miner_windows.ps1 -Clean                   # scan + attempt cleanup of KNOWN miners
Notes:
 - Cleanup only targets widely known miner names or connections to common pool ports.
 - Unknown high-CPU processes are reported but NOT touched automatically.
 - A report is saved to your Desktop: MiningScan_<timestamp>.txt
#>

param(
  [switch]$Clean,
  [switch]$ScanOnly,
  [string]$QuarantineDir = "$env:SystemDrive\Quarantine_Miner"
)

$ErrorActionPreference = 'SilentlyContinue'

function Write-Section($title) {
  Write-Host ""
  Write-Host "==== $title ====" -ForegroundColor Cyan
}

function Test-Admin {
  $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
  $principal = New-Object Security.Principal.WindowsPrincipal($currentIdentity)
  return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-Admin)) {
  Write-Warning "Please run this script as Administrator for best results."
}

$knownMinerNames = @(
  'xmrig','xmrig-nvidia','xmr-stak','monero',
  't-rex','trex','nbminer','phoenixminer','lolminer','gminer','bminer',
  'ethminer','claymore','kawpowminer','ccminer','zecminer','nanominer',
  'cpuminer','minerd','nicehash','teamredminer','z-enemy','cryptonight'
)

# Common mining pool ports (not exhaustive)
$poolPorts = @(3333,4444,5555,6666,7777,14444,3334,13531,16859,18080,18081,19999)

$reportPath = Join-Path $env:USERPROFILE ("Desktop\MiningScan_{0}.txt" -f (Get-Date).ToString("yyyy-MM-dd_HH-mm-ss"))
New-Item -ItemType File -Path $reportPath -Force | Out-Null
Add-Content $reportPath ("Mining Scanner Report - {0}`r`n" -f (Get-Date))

function Log($msg) {
  $msg | Tee-Object -FilePath $reportPath -Append
}

function Get-LogicalCores {
  try {
    return (Get-CimInstance -ClassName Win32_ComputerSystem).NumberOfLogicalProcessors
  } catch {
    return 8
  }
}

function Sample-CPUUsage {
  # Return hashtable: PID -> percent CPU (approx over 2 seconds)
  $cores = Get-LogicalCores
  $first = @()
  try { $first = Get-Process | Select-Object Id, ProcessName, CPU } catch {}
  Start-Sleep -Seconds 2
  $second = @()
  try { $second = Get-Process | Select-Object Id, ProcessName, CPU, Path } catch {}
  $map = @{}
  foreach ($p2 in $second) {
    $p1 = $first | Where-Object { $_.Id -eq $p2.Id }
    if ($p1 -and $p2.CPU -ne $null -and $p1.CPU -ne $null) {
      $delta = [double]($p2.CPU - $p1.CPU) # seconds
      $pct = [math]::Round( ($delta / 2.0) * (100.0 / $cores), 1)
      if ($pct -lt 0) { $pct = 0 }
      $map[$p2.Id] = @{
        Name = $p2.ProcessName
        CPUPercent = $pct
        Path = $p2.Path
      }
    }
  }
  return $map
}

function Get-SuspectConnections {
  $conns = @()
  try {
    $tmp = Get-NetTCPConnection -State Established | Where-Object { $_.RemoteAddress -ne '127.0.0.1' -and $_.RemoteAddress -ne '::1' }
    foreach ($c in $tmp) {
      if ($poolPorts -contains $c.RemotePort) {
        $conns += $c
      }
    }
  } catch {}
  return $conns
}

function Get-SuspectStartups {
  $sus = @()
  $regPaths = @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\RunOnce"
  )
  foreach ($rp in $regPaths) {
    try {
      $items = Get-ItemProperty -Path $rp
      $items.PSObject.Properties | ForEach-Object {
        if ($_.Name -ne "PSPath" -and $_.Name -ne "PSParentPath" -and $_.Name -ne "PSChildName" -and $_.Name -ne "PSDrive" -and $_.Name -ne "PSProvider") {
          $val = [string]$_.Value
          foreach ($name in $knownMinerNames) {
            if ($val -match [regex]::Escape($name)) {
              $sus += [PSCustomObject]@{ RegPath=$rp; Name=$_.Name; Value=$val; Match=$name }
              break
            }
          }
        }
      }
    } catch {}
  }
  # Startup folder shortcuts (names only)
  try {
    $startupDir = [Environment]::GetFolderPath('Startup')
    if (Test-Path $startupDir) {
      Get-ChildItem $startupDir -Filter *.lnk | ForEach-Object {
        $fname = $_.Name
        foreach ($name in $knownMinerNames) {
          if ($fname -match [regex]::Escape($name)) {
            $sus += [PSCustomObject]@{ RegPath="StartupFolder"; Name=$fname; Value="(shortcut)"; Match=$name }
            break
          }
        }
      }
    }
  } catch {}
  return $sus
}

function Get-SuspectServices {
  $sus = @()
  try {
    $svcs = Get-CimInstance Win32_Service | Select-Object Name, DisplayName, State, StartMode, PathName, ProcessId
    foreach ($s in $svcs) {
      $path = [string]$s.PathName
      foreach ($name in $knownMinerNames) {
        if ($path -and $path.ToLower().Contains($name)) {
          $sus += $s
          break
        }
      }
    }
  } catch {}
  return $sus
}

function Get-SuspectFiles {
  $sus = @()
  $dirs = @(
    "$env:APPDATA",
    "$env:LOCALAPPDATA",
    "$env:ProgramData",
    "$env:TEMP",
    "$env:WINDIR\Temp",
    "$env:SystemDrive\Users\Public",
    "$env:ProgramFiles",
    "$env:ProgramFiles(x86)"
  ) | Where-Object { $_ -and (Test-Path $_) }
  foreach ($d in $dirs) {
    foreach ($name in $knownMinerNames) {
      try {
        $files = Get-ChildItem -Path $d -Recurse -ErrorAction SilentlyContinue -Force -Include *.exe,*.bat,*.cmd,*.ps1 | Where-Object { $_.FullName.ToLower().Contains($name) }
        $sus += $files
      } catch {}
    }
  }
  return $sus | Select-Object -Unique
}

# MAIN
Write-Section "Sampling CPU usage (2s)…"
$cpuMap = Sample-CPUUsage
$high = $cpuMap.GetEnumerator() | Where-Object { $_.Value.CPUPercent -ge 30 } | Sort-Object { $_.Value.CPUPercent } -Descending
if ($high.Count -gt 0) {
  Log "High CPU processes (>=30% over ~2s):"
  foreach ($h in $high) {
    $line = "{0,6}  {1,-30}  CPU={2,5}%  Path={3}" -f $h.Key, $h.Value.Name, $h.Value.CPUPercent, ($h.Value.Path ?? 'N/A')
    Log $line
  }
} else {
  Log "No processes over 30% CPU in this short sample."
}

Write-Section "Checking for known miner-named processes…"
$suspectProcs = @()
try {
  $all = Get-Process | Select-Object Id, ProcessName, Path
  foreach ($p in $all) {
    foreach ($name in $knownMinerNames) {
      if ($p.ProcessName -and $p.ProcessName.ToLower().Contains($name)) {
        $suspectProcs += $p
        break
      }
    }
  }
} catch {}
if ($suspectProcs.Count -gt 0) {
  Log "Processes with known miner names:"
  $suspectProcs | Sort-Object ProcessName | ForEach-Object { Log ("{0,6}  {1,-30}  {2}" -f $_.Id, $_.ProcessName, ($_.Path ?? 'N/A')) }
} else {
  Log "No running processes matched known miner names."
}

Write-Section "Network connections to common pool ports…"
$conns = Get-SuspectConnections
if ($conns.Count -gt 0) {
  Log "Established connections to common pool ports:"
  foreach ($c in $conns) {
    $proc = $null; try { $proc = Get-Process -Id $c.OwningProcess -ErrorAction SilentlyContinue } catch {}
    $pname = if ($proc) { $proc.ProcessName } else { "PID $($c.OwningProcess)" }
    Log ("{0,-16} -> {1}:{2}  via {3}" -f $pname, $c.RemoteAddress, $c.RemotePort, $c.LocalAddress)
  }
} else {
  Log "No established connections to common pool ports found."
}

Write-Section "Startup entries (Run/RunOnce + Startup folder)…"
$startups = Get-SuspectStartups
if ($startups.Count -gt 0) {
  Log "Suspicious startup entries:"
  $startups | ForEach-Object { Log ("[{0}] {1} = {2}" -f $_.RegPath, $_.Name, $_.Value) }
} else {
  Log "No suspicious startup entries found."
}

Write-Section "Services with miner-like binaries…"
$svcSus = Get-SuspectServices
if ($svcSus.Count -gt 0) {
  Log "Suspicious services:"
  $svcSus | ForEach-Object { Log ("{0}  ({1})  State={2}  Start={3}  Path={4}" -f $_.Name, $_.DisplayName, $_.State, $_.StartMode, $_.PathName) }
} else {
  Log "No suspicious services found."
}

Write-Section "Files named like miners in common folders…"
$fileSus = Get-SuspectFiles
if ($fileSus.Count -gt 0) {
  Log "Suspicious files:"
  $fileSus | ForEach-Object { Log $_.FullName }
} else {
  Log "No miner-named files found in common folders."
}

# CLEANUP (only for known miners / pool connections)
if ($Clean -and -not $ScanOnly) {
  Write-Section "CLEAN MODE: Attempting safe neutralization of KNOWN miners…"
  New-Item -ItemType Directory -Path $QuarantineDir -Force | Out-Null

  # 1) Stop processes that match known names or pool connections
  $pidsToStop = @()
  foreach ($p in $suspectProcs) { $pidsToStop += $p.Id }
  foreach ($c in $conns) { if ($c.OwningProcess) { $pidsToStop += $c.OwningProcess } }
  $pidsToStop = $pidsToStop | Select-Object -Unique
  if ($pidsToStop.Count -gt 0) {
    Log "Stopping suspect PIDs: $($pidsToStop -join ', ')"
    foreach ($pid in $pidsToStop) {
      try { Stop-Process -Id $pid -Force -ErrorAction SilentlyContinue; Log "Stopped PID $pid" } catch {}
    }
  } else {
    Log "No suspect PIDs to stop."
  }

  # 2) Disable suspicious scheduled tasks
  try {
    $tasks = Get-ScheduledTask
    $susTasks = @()
    foreach ($t in $tasks) {
      $j = ($t.Actions | ConvertTo-Json -Depth 3)
      foreach ($name in $knownMinerNames) {
        if ($j -and $j.ToLower().Contains($name)) { $susTasks += $t; break }
      }
    }
    $susTasks = $susTasks | Select-Object -Unique
    if ($susTasks.Count -gt 0) {
      foreach ($t in $susTasks) {
        try { Disable-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -ErrorAction SilentlyContinue; Log "Disabled task: $($t.TaskPath)$($t.TaskName)" } catch {}
      }
    } else {
      Log "No suspicious scheduled tasks found."
    }
  } catch {}

  # 3) Disable suspicious services
  foreach ($s in $svcSus) {
    try {
      if ($s.State -eq 'Running') { Stop-Service -Name $s.Name -Force -ErrorAction SilentlyContinue; Log "Stopped service $($s.Name)" }
      Set-Service -Name $s.Name -StartupType Disabled -ErrorAction SilentlyContinue
      Log "Disabled service $($s.Name)"
    } catch {}
  }

  # 4) Remove suspicious startup registry values (backup to text log)
  foreach ($st in $startups) {
    if ($st.RegPath -ne "StartupFolder") {
      try {
        $key = Get-Item $st.RegPath
        Remove-ItemProperty -Path $st.RegPath -Name $st.Name -ErrorAction SilentlyContinue
        Log "Removed startup value [$($st.RegPath)] $($st.Name)"
      } catch {}
    } else {
      Log "Manual action needed: check Startup folder shortcut $($st.Name)"
    }
  }

  # 5) Quarantine suspicious files
  foreach ($f in $fileSus) {
    try {
      $dest = Join-Path $QuarantineDir ($f.Name + "." + (Get-Date -Format 'yyyyMMddHHmmss'))
      Move-Item -LiteralPath $f.FullName -Destination $dest -Force -ErrorAction SilentlyContinue
      Log "Quarantined file: $($f.FullName) -> $dest"
    } catch {}
  }

  Log "CLEAN MODE complete. Please reboot your PC. If problems persist, run a full antivirus scan."
} else {
  Log "Scan complete (no cleanup performed). To attempt cleanup, run with -Clean."
}

Write-Host ""
Write-Host "Report saved to: $reportPath" -ForegroundColor Green
