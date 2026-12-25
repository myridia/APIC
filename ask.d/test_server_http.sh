#!/bin/sh
# id: 7
# group: APIC
# desc: Test HTTP - auth and XML validation (no QuickBooks)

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

printf "\n  APIC HTTP tests: %s\n\n" "$APIC_BASE_URL"

if [ -n "$APIC_TOKEN" ]; then
  if code=$(apic_curl "$TMP_BODY" 0 "$APIC_BASE_URL/test/"); then
    [ "$code" = "401" ]
    apic_report $? "GET /test/ rejects a missing token" "HTTP $code, body: $(apic_body "$TMP_BODY")"
  else
    apic_report 1 "GET /test/ rejects a missing token" "curl failed"
  fi
else
  printf "  SKIP  GET /test/ rejects a missing token (no local token configured)\n"
fi

if code=$(apic_curl "$TMP_BODY" 1 "$APIC_BASE_URL/" --data-binary 'not xml' -H 'Content-Type: application/xml'); then
  if [ "$code" = "200" ] && ! grep -q '"responses"' "$TMP_BODY"; then
    apic_report 0 "POST invalid XML is rejected before QuickBooks"
  else
    apic_report 1 "POST invalid XML is rejected before QuickBooks" "HTTP $code, body: $(apic_body "$TMP_BODY")"
  fi
else
  apic_report 1 "POST invalid XML is rejected before QuickBooks" "curl failed"
fi

if [ "$failed" -eq 0 ]; then
  printf "\n  HTTP tests passed.\n"
  exit 0
fi

printf "\n  HTTP tests failed.\n"
exit 1
