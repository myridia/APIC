#!/bin/sh
# id: 12
# group: WINDOWS
# desc: Quiet - stop QuickBooks extras at login

ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/ask.d/lib.sh"

apic_load_conn "$ROOT/.env"
printf "  Switch off QuickBooks extras on the Windows machine? [y/N]: "
read answer || answer=""
[ "$answer" = "y" ] || [ "$answer" = "Y" ] || exit 0
apic_powershell "$ROOT/ask.d/qb_autostart_off.ps1"
