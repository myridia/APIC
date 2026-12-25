<img src="APIC.svg" alt="APIC" width="120">
# APIC
APIC API: Application Programming Interface Connector - API (for QuickBooks Desktop)

APIC is a small .NET 10 HTTP API that forwards qbXML to a QuickBooks Desktop
company file through the QBXMLRP2 COM request processor, on the same Windows
machine that runs QuickBooks. No Intuit SDK or interop DLLs are required —
the COM component is registered by QuickBooks itself, and the app talks to it
by late binding.

## Requirements

- Windows machine with QuickBooks Desktop installed and the company file open (or openable)
- .NET 10 SDK (to build)
- A QuickBooks company file (`.qbw`) — set its full path in `apic_config.toml`
  (next to the exe; override with `--config <path>` or `APIC_CONFIG=<path>`)

## Run it standalone (console)

Double-click `apic.exe` — the console window stays open, shows the log, and
opens a HTTP listener, exactly as during development. Stop with `Ctrl+C` or
by closing the window.

## Do not run it as a Windows service

Windows service mode is **not supported** for APIC. The binary still accepts
`--service`, but QuickBooks Desktop cannot start from a service session. The HTTP
listener starts, `OpenConnection` succeeds, then `BeginSession` fails with:

```text
COMException (0x80040408): Could not start QuickBooks.
```

This happens because QBXML needs an interactive desktop session while services
run in Session 0. Do not spend time on `sc.exe create`, service accounts,
`failure` actions, or UNC fixes for this — none of them make QuickBooks start.

If APIC is already registered, remove it:

```powershell
sc.exe stop APIC
sc.exe delete APIC
```

## Run it at logon (production)

Run APIC in the logged-in interactive user session using Task Scheduler:

1. Open **Task Scheduler** → **Create Task**.
2. **General**: name it `APIC`, select **Run only when user is logged on**, and
   use the same Windows account that owns the QuickBooks automatic-login grant.
3. **Triggers** → **New**: begin the task **At log on** for that user.
4. **Actions** → **New** → **Start a program**:
   - Program/script: `C:\APIC\apic.exe`
   - Add no arguments. Do **not** add `--service`.
5. **Settings**: leave **Run with highest privileges** unchecked unless
   QuickBooks is also run elevated.
6. Keep `apic_config.toml` beside `apic.exe` and set `quickbooks_file` to a UNC
   path, e.g. `\\server\share\Path\To\Company File.qbw`.

Then log off/on or right-click the task → **Run**. A console window is expected;
it shows logs. Logs are also written to `logs\apic_server.txt` beside the exe.

## Build

```bash
./ask.sh    # task 1 — publish and copy apic.exe to the repo root
./build.sh  # same, without the menu
```

Produces a single-file `apic.exe` at the repository root (gitignored).

## Authentication (X-APIc-Token)

Every QuickBooks endpoint (`GET /`, `POST /`, `GET /test/`) is protected by a
shared-secret header. A request without it gets `401 {"error":"unauthorized"}`;
a matching header gets normal service. If no token is configured anywhere,
the gateway runs open.

### How the token is created

On the **first run with no `apic_config.toml`**, the exe generates a fresh
random 64-hex token, writes it into the new default config, and prints it
once on the console:

```
...generated a random token (saved to config): <64 hex>
```

If the config file already exists but **has no token or an empty one**, the exe
does the same on that start: generates one, saves it into the config, prints
it once. Either way the token is persisted — recompiling/redeploying the exe
does **not** change it. Only deleting or clearing the config generates a new
one, printed once to the console.

### Where the token is read from (priority order)

1. `APIC_TOKEN` environment variable — used when set
2. `token = "..."` in `apic_config.toml` (gitignored, never committed)
3. Both missing/empty → gateway open

### Configuring clients

The gateway never changes how clients read it; every client must send
`X-APIc-Token: <token>` with each request. The exact setups:

- **Rust APIs (e.g. sapir)** — bake the token at build time with `env!("APIC_TOKEN")`;
  the value lives in `.cargo/config.toml` `[env]` (gitignored by convention of the repo) and
  is embedded in the binary at build. No runtime env var is needed.
- **.NET sync jobs (e.g. stock / log)** — read `APIC_TOKEN` from the environment at
  runtime; if unset, fall back to `.env` next to the binary. On the host, put
  `APIC_TOKEN=...` into `/opt/.env` (root-readable, `chmod 600`) — the bare binary
  picks it up without any wrapper.
- **Smoke-test tasks (`./ask.sh` → 7 and 8)** — send the header automatically
  when `APIC_TOKEN=...` is present in the repo's `.env` (gitignored).

Example for a plain curl check:

```cmd
curl -i http://host:8000/test/
:: 401 {"error":"unauthorized"}
curl -i -H "X-APIc-Token: <token>" http://host:8000/test/
:: 200 {"testing quickbooks file access":"True", ...}
```

### Rotating the token

1. Generate a new 64-hex value (e.g. `openssl rand -hex 32` or the exe's next
   fresh-config run)
2. Stop APIC: close its console window, or run `taskkill /IM apic.exe`
3. Write the new token into `apic_config.toml` (`token = "..."`), `APIC_TOKEN`,
   and every client
4. Start APIC again (Task Scheduler → **Run**, or log off/on), then verify with
   the curl check above

## Tests

```bash
./ask.sh   # task 7 — HTTP/auth checks that do not call QuickBooks
           # task 8 — GET /test/ QuickBooks access check
```

The test tasks read these values from the environment first, then from the
gitignored `.env` next to `ask.sh`:

```dotenv
APIC_HOST=192.168.0.10
APIC_PORT=8000
APIC_TOKEN=<token from apic_config.toml>
```

`APIC_BASE_URL=http://host:8000` can be used instead of `APIC_HOST`/`APIC_PORT`.
If `APIC_TOKEN` is not set, the task prompts for it with input hidden and does
not save it. Task 8 requires QuickBooks to be available in an interactive user
session. Windows service mode is unsupported and will fail with `0x80040408`;
do not try to make it work.

The repo contains no host names or credentials; `.env`, `logs/`, `apic_config.toml`
and `apic.exe` are gitignored.

## Deploy

`./ask.sh` → task 6. On first run it asks for the host/IP, SSH user and
password, saves them to `.env` (gitignored, never committed), then uploads
`apic.exe` to the host's Desktop and signs it there with `MySPC.pfx`.
The repo contains no host names or credentials.

## HOW to sign the apic with powershell 

QuickBooks binds its automatic-login grant to the **signed identity** of the
exe. An unsigned or differently-signed `apic.exe` fails with
`0x8004041D` ("not allowed to log into this QuickBooks company data file
automatically") even though the code is identical. Sign every rebuilt exe.

Releases built by CI are **unsigned** — sign the exe yourself (below), or build
from source and sign.

### Make the Root Auth
```
makecert -r -pe -n "CN=My CA" -ss CA -a sha256 -cy authority -sky signature -sv MyCA.pvk MyCA.cer
certutil -user -addstore Root MyCA.cer
```

Keep `MyCA.pvk` and `MySPC.pfx` private — the `.gitignore` excludes `*.pfx` and `*.pvk`. Never commit them.

## Make a cert
```
makecert -pe -n "CN=My SPC" -a sha256 -cy end -sky signature -ic MyCA.cer -iv MyCA.pvk -sv MySPC.pvk MySPC.cer
pvk2pfx -pvk MySPC.pvk -spc MySPC.cer -pfx MySPC.pfx
```

## Sing it 
```
signtool sign /v /f MySPC.pfx /t http://timestamp.digicert.com /fd sha256 apic.exe
signtool verify /pa "apic.exe"
```

If `signtool verify /pa` reports the chain as untrusted, install the CA into
the machine stores:

```
certutil -addstore Root MyCA.cer
certutil -addstore TrustedPublisher MyCA.cer
```
