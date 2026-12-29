# Agents7.md: APIC

Our notes. Project facts are in `AGENTS.md`.

## Windows host
Windows Server, used over Remote Desktop. Its Task Manager has no Startup tab. Leave with
disconnect, never "Sign out": that stops APIC and QuickBooks.

Nobody opens QuickBooks there: APIC starts it itself without a window (tested after a
restart on 2026-12-25, `BeginSession` took 46 s). One `QBW` process without a window is
normal while APIC runs. As fallback, open it by hand first, then start APIC: same company
file, multi-user mode, no box, `pd_web0`, neither as administrator.

`0x80040408` "Could not start QuickBooks" on 2026-12-25 came with three hanging `QBW`
processes without a window. Fix: close APIC, end all `QBW`, open QuickBooks, start APIC.

Scheduled task `APIC-Shutdown` restarts the server daily at 00:00 server time (15:00
Bangkok), Windows logs `pd_web0` in by itself, and task `APIC` starts `apic.exe`. That task
had rights Highest and no delay; Master was given the change to Limited and 2 minutes.

Tasks 11, 12, 13 (`ask.d/qb_autostart_*.ps1`) show, switch off and restore what QuickBooks
starts at login: Run keys, startup shortcuts, scheduled tasks, Web Connector, Windows
crash boxes. They act for the SSH user, which must be the Windows user that runs APIC.
12 also disables the services
`QBWCMonitor` (watches the Web Connector) and `QBUpdateMonitorService`. Database manager,
Intuit Data Protect and backups are never touched. Undo data: `Run-APIC_off`
registry keys and `C:\ProgramData\APIC_off`.

APIC waits for QuickBooks without a time limit (`RunOnSta`), so one box blocks all requests.

## Invalid session ticket
`0x8004040D` "The ticket parameter is invalid" on 2026-12-28: APIC reused a stored ticket
that QuickBooks no longer accepted, so the first request after that failed (`slbj2tamuz` got 1
answer instead of 2). `Process_request()` now opens a new session on this error and sends
the request once more. Only on this error: QuickBooks refused the ticket, so nothing was
executed and a write cannot run twice. Other errors are not repeated. `/test/` only checks
that a ticket is stored, so it can say `True` with an invalid one.
