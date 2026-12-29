$ProgressPreference = 'SilentlyContinue'
function Say($t) { [Console]::Out.WriteLine($t) }
$m = 'QuickBooks|Intuit|QBW|QBUpdate|\bapic'
Say "Windows user: $env:USERNAME"
Say "`n-- Starts at Windows login"
foreach ($k in 'HKCU:\Software\Microsoft', 'HKLM:\Software\Microsoft', 'HKLM:\Software\WOW6432Node\Microsoft') {
  $i = Get-Item "$k\Windows\CurrentVersion\Run" -ErrorAction SilentlyContinue
  if (-not $i) { continue }
  foreach ($n in $i.GetValueNames()) {
    $v = $i.GetValue($n)
    if ("$n $v" -match $m) { Say "  $n = $v" }
  }
}
foreach ($d in [Environment]::GetFolderPath('Startup'), [Environment]::GetFolderPath('CommonStartup')) {
  Get-ChildItem -LiteralPath $d -Filter *.lnk -ErrorAction SilentlyContinue | Where-Object Name -match $m | ForEach-Object { Say "  $($_.FullName)" }
}
Say "`n-- Scheduled tasks"
Get-ScheduledTask | Where-Object { "$($_.TaskPath)$($_.TaskName) $($_.Actions.Execute)" -match $m } | ForEach-Object { Say "  $($_.TaskPath)$($_.TaskName) [$($_.State), user $($_.Principal.UserId), rights $($_.Principal.RunLevel), delay $($_.Triggers.Delay)] $($_.Actions.Execute)" }
Say "`n-- Services"
Get-CimInstance Win32_Service | Where-Object { "$($_.Name) $($_.DisplayName) $($_.PathName)" -match $m } | ForEach-Object { Say "  $($_.Name) - $($_.DisplayName) [$($_.State), $($_.StartMode)]" }
Say "`n-- Running now"
Get-Process | Where-Object { "$($_.Name) $($_.Path)" -match $m } | ForEach-Object { Say "  $($_.Name) (session $($_.SessionId)) $($_.MainWindowTitle)" }
$w = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\Windows Error Reporting' -ErrorAction SilentlyContinue).DontShowUI
Say "`nWindows crash boxes: $(if ($w -eq 1) { 'off' } else { 'on' })"
exit 0
