$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
function Say($t) { [Console]::Out.WriteLine($t) }
$store = 'C:\ProgramData\APIC_off'
$script:fail = 0
function Try-It($text, $code) {
  try { & $code; Say "  on: $text" } catch { $script:fail = 1; Say "  FAIL: $text - $($_.Exception.Message)" }
}
foreach ($k in 'HKCU:\Software\Microsoft', 'HKLM:\Software\Microsoft', 'HKLM:\Software\WOW6432Node\Microsoft') {
  $run = "$k\Windows\CurrentVersion\Run"
  $i = Get-Item "$run-APIC_off" -ErrorAction SilentlyContinue
  if (-not $i) { continue }
  foreach ($n in $i.GetValueNames()) {
    Try-It $n {
      New-ItemProperty $run -Name $n -Value $i.GetValue($n, $null, 'DoNotExpandEnvironmentNames') -PropertyType $i.GetValueKind($n) -Force | Out-Null
      Remove-ItemProperty "$run-APIC_off" -Name $n
    }
  }
}
foreach ($f in 'Startup', 'CommonStartup') {
  $to = [Environment]::GetFolderPath($f)
  Get-ChildItem "$store\$f\*.lnk" -ErrorAction SilentlyContinue | ForEach-Object { $l = $_; Try-It $l.Name { Move-Item -LiteralPath $l.FullName $to -Force } }
}
if (Test-Path "$store\tasks.txt") {
  foreach ($line in Get-Content "$store\tasks.txt") {
    $p, $n = $line -split '\|', 2
    Try-It $n { Enable-ScheduledTask -TaskPath $p -TaskName $n | Out-Null }
  }
  if (-not $script:fail) { Remove-Item "$store\tasks.txt" }
}
if (Test-Path "$store\services.txt") {
  foreach ($line in Get-Content "$store\services.txt") {
    $n, $mode = $line -split '\|', 2
    Try-It "service $n" {
      Set-Service $n -StartupType $(if ($mode -eq 'Auto') { 'Automatic' } else { 'Manual' })
      if ($mode -eq 'Auto') { Start-Service $n }
    }
  }
  if (-not $script:fail) { Remove-Item "$store\services.txt" }
}
Try-It 'Windows crash boxes' { Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\Windows Error Reporting' DontShowUI 0 -Type DWord }
exit $script:fail
