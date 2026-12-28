#!/bin/sh
# id: 13
# group: WINDOWS
# desc: Undo task 12

ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/ask.d/lib.sh"

apic_load_conn "$ROOT/.env"
printf "  Switch the QuickBooks extras on again? [y/N]: "
read answer || answer=""
[ "$answer" = "y" ] || [ "$answer" = "Y" ] || exit 0
apic_powershell "$ROOT/ask.d/qb_autostart_on.ps1"
