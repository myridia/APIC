#!/bin/sh
# id: 8
# group: APIC
# desc: Test QuickBooks - GET /test/ access

ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$ROOT/ask.d/lib.sh"
ENV_FILE="$ROOT/.env"

command -v curl >/dev/null 2>&1 || {
  printf "  curl is required\n"
  exit 1
}

apic_load_test_target "$ENV_FILE"

TMP_BODY=$(mktemp) || exit 1
trap 'rm -f "$TMP_BODY"; exit 1' HUP INT TERM
trap 'rm -f "$TMP_BODY"' EXIT

failed=0

printf "\n  APIC QuickBooks test: %s\n\n" "$APIC_BASE_URL"

if code=$(apic_curl "$TMP_BODY" 1 "$APIC_BASE_URL/test/"); then
  body=$(apic_body "$TMP_BODY")
  printf "  Response: %s\n" "$body"

  if [ "$code" = "200" ]; then
    case "$body" in
      *'"testing quickbooks file access":"True"'*)
        apic_report 0 "QuickBooks file access"
        ;;
      *)
        apic_report 1 "QuickBooks file access" "Expected True. Windows service mode is unsupported; run APIC in the logged-in user session via Task Scheduler."
        ;;
    esac
  else
    apic_report 1 "GET /test/" "HTTP $code, body: $body"
  fi
else
  apic_report 1 "GET /test/" "curl failed"
fi

if [ "$failed" -eq 0 ]; then
  printf "\n  QuickBooks test passed.\n"
  exit 0
fi

printf "\n  QuickBooks test failed.\n"
exit 1
