$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
function Say($t) { [Console]::Out.WriteLine($t) }
$m = 'QuickBooks|Intuit|QBW|QBUpdate'
$keep = 'DBM|Database|DataService|Server|Backup|Data Protect|APIC'
$store = 'C:\ProgramData\APIC_off'
$script:fail = 0
function Try-It($text, $code) {
  try { & $code; Say "  off: $text" } catch { $script:fail = 1; Say "  FAIL: $text - $($_.Exception.Message)" }
}
New-Item $store -ItemType Directory -Force | Out-Null
foreach ($k in 'HKCU:\Software\Microsoft', 'HKLM:\Software\Microsoft', 'HKLM:\Software\WOW6432Node\Microsoft') {
  $run = "$k\Windows\CurrentVersion\Run"
  $i = Get-Item $run -ErrorAction SilentlyContinue
  if (-not $i) { continue }
  foreach ($n in $i.GetValueNames()) {
    $v = $i.GetValue($n, $null, 'DoNotExpandEnvironmentNames')
    if ("$n $v" -notmatch $m -or "$n $v" -match $keep) { continue }
    Try-It $n {
      if (-not (Test-Path "$run-APIC_off")) { New-Item "$run-APIC_off" | Out-Null }
      New-ItemProperty "$run-APIC_off" -Name $n -Value $v -PropertyType $i.GetValueKind($n) -Force | Out-Null
      Remove-ItemProperty $run -Name $n
    }
  }
}
foreach ($f in 'Startup', 'CommonStartup') {
  $to = "$store\$f"
  Get-ChildItem -LiteralPath ([Environment]::GetFolderPath($f)) -Filter *.lnk -ErrorAction SilentlyContinue | Where-Object { $_.Name -match $m -and $_.Name -notmatch $keep } | ForEach-Object {
    $l = $_
    Try-It $l.Name { New-Item $to -ItemType Directory -Force | Out-Null; Move-Item -LiteralPath $l.FullName $to -Force }
  }
}
Get-ScheduledTask | Where-Object { $p = "$($_.TaskPath)$($_.TaskName)"; $p -match $m -and $p -notmatch $keep -and $_.State -ne 'Disabled' } | ForEach-Object {
  $t = $_
  Try-It $t.TaskName { $t | Disable-ScheduledTask | Out-Null; Add-Content "$store\tasks.txt" "$($t.TaskPath)|$($t.TaskName)" }
}
Try-It 'Windows crash boxes' {
  $w = 'HKCU:\Software\Microsoft\Windows\Windows Error Reporting'
  if (-not (Test-Path $w)) { New-Item $w -Force | Out-Null }
  Set-ItemProperty $w DontShowUI 1 -Type DWord
}
foreach ($n in 'QBWCMonitor', 'QBUpdateMonitorService') {
  $sv = Get-CimInstance Win32_Service -Filter "Name='$n'"
  if (-not $sv -or $sv.StartMode -eq 'Disabled') { continue }
  Try-It "service $n" {
    Add-Content "$store\services.txt" "$n|$($sv.StartMode)"
    Set-Service $n -StartupType Disabled
    Stop-Service $n -Force
  }
}
Get-Process QBWebConnector, Intuit.QBDT.Webconnector.Application -ErrorAction SilentlyContinue | ForEach-Object { $x = $_; Try-It "$($x.Name) (closed)" { $x | Stop-Process -Force } }
exit $script:fail
