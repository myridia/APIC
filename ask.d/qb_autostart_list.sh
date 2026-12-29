#!/bin/sh
# id: 11
# group: WINDOWS
# desc: Show what starts by itself (QuickBooks, APIC)

ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/ask.d/lib.sh"

apic_load_conn "$ROOT/.env"
apic_powershell "$ROOT/ask.d/qb_autostart_list.ps1"
