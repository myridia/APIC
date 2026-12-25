# APIC Windows service mode is unsupported

This file keeps its old name for compatibility, but the instructions it used to
contain are obsolete. **Do not register APIC as a Windows service. Do not spend
time trying to make it work.**

`apic.exe` still accepts `--service`, but QuickBooks Desktop cannot start from a
service session. The observed failure is:

```text
CreateRequestProcessor: activation OK
OpenConnection returned
calling BeginSession (mode 2 = multi-user)
COMException (0x80040408): Could not start QuickBooks.
```

The reason is the runtime context, not the config or credentials: QBXML needs an
interactive desktop session, while Windows services run in Session 0. Changing
service accounts, passwords, UNC paths, failure actions, or signing will not fix
`0x80040408`.

## Remove an existing service

From elevated PowerShell/Terminal:

```powershell
sc.exe stop APIC
sc.exe delete APIC
sc.exe query APIC
```

`sc.exe query APIC` should report that the service does not exist. This only
removes the service registration; `apic.exe`, `apic_config.toml`, and logs stay
on disk.

## Supported production setup

Run APIC as the logged-in user via Task Scheduler.

1. Build and deploy as usual:
   - `./ask.sh` → task 1 (build)
   - `./ask.sh` → task 6 (upload + sign)
2. Put `apic_config.toml` next to `apic.exe` and use a UNC company-file path:
   ```toml
   quickbooks_file = '\\FILESERVER\New QB File$\shining light body jewelry - working.qbw'
   ```
   UNC avoids mapped-drive timing issues at logon and is readable by the account
   that has the QuickBooks grant.
3. Stop any running `apic.exe` so port 8000 is free.
4. Open **Task Scheduler** → **Create Task**:
   - **General**: name `APIC`; select **Run only when user is logged on**; use the
     same account that owns the QuickBooks automatic-login grant.
   - **Triggers**: **At log on** for that user.
   - **Actions**: **Start a program** → `C:\APIC\apic.exe`. Add **no arguments**;
     do **not** add `--service`.
   - **Settings**: leave **Run with highest privileges** unchecked unless
     QuickBooks is also run elevated.
5. Right-click the task → **Run**, or log off/on. A console window is expected.
   Logs also go to `logs\apic_server.txt` beside the exe.

## Verify

From your dev machine:

```bash
./ask.sh   # task 7 for HTTP/auth checks, task 8 for QuickBooks access
```

Task 8 should return:

```json
{"testing quickbooks file access":"True", ...}
```

If you see `"False"` and the APIC log shows `0x80040408`, APIC is not running in
an interactive user session. Do not switch to a service — check the Task
Scheduler setting **Run only when user is logged on**.

## Maintenance

- Stop: close the APIC console window, or `taskkill /IM apic.exe`.
- Restart: Task Scheduler → **Run**, or log off/on.
- After changing `apic_config.toml`, stop and start APIC again to reload it.
- After a rebuild: task 1 → task 6 → stop APIC → overwrite the exe → start APIC.

The QuickBooks automatic-login grant still depends on the signed exe and app
name. The token still lives in `apic_config.toml` and does not rotate on rebuild.
