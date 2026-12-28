#!/bin/sh

APIC_ASKPASS=$(cd "$(dirname "$0")" && pwd)/askpass

apic_read_env() {
  sed -n "s/^$2=//p" "$1" 2>/dev/null | head -n1 | tr -d '\r'
}

apic_load_conn() {
  env_file=$1
  APIC_HOST=$(apic_read_env "$env_file" APIC_HOST)
  APIC_USER=$(apic_read_env "$env_file" APIC_USER)
  SSHPASS=$(apic_read_env "$env_file" SSHPASS)

  changed=0
  if [ -z "$APIC_HOST" ]; then
    printf "  Host/IP for the QuickBooks machine (example 192.168.0.10): "
    IFS= read -r APIC_HOST || exit 1
    changed=1
  fi
  if [ -z "$APIC_USER" ]; then
    printf "  SSH user on %s: " "$APIC_HOST"
    IFS= read -r APIC_USER || exit 1
    changed=1
  fi
  if [ -z "$SSHPASS" ]; then
    printf "  SSH password for %s@%s: " "$APIC_USER" "$APIC_HOST"
    if [ -t 0 ]; then
      stty -echo 2>/dev/null
      IFS= read -r SSHPASS || exit 1
      stty echo 2>/dev/null
    else
      IFS= read -r SSHPASS || exit 1
    fi
    printf "\n"
    changed=1
  fi
  if [ "$changed" = "1" ]; then
    {
      printf 'APIC_HOST=%s\n' "$APIC_HOST"
      printf 'APIC_USER=%s\n' "$APIC_USER"
      printf 'SSHPASS=%s\n' "$SSHPASS"
    } > "$env_file" || exit 1
    chmod 600 "$env_file"
    printf "  Saved to %s (gitignored)\n" "$env_file"
  fi
  export APIC_HOST APIC_USER SSHPASS
}

apic_ssh() {
  if command -v sshpass >/dev/null 2>&1; then
    sshpass -e ssh "$@"
  else
    SSH_ASKPASS="$APIC_ASKPASS" SSH_ASKPASS_REQUIRE=force ssh "$@"
  fi
}

apic_scp() {
  if command -v sshpass >/dev/null 2>&1; then
    sshpass -e scp "$@"
  else
    SSH_ASKPASS="$APIC_ASKPASS" SSH_ASKPASS_REQUIRE=force scp "$@"
  fi
}

apic_load_test_target() {
  env_file=$1

  APIC_HOST=${APIC_HOST:-$(apic_read_env "$env_file" APIC_HOST)}
  APIC_PORT=${APIC_PORT:-$(apic_read_env "$env_file" APIC_PORT)}
  APIC_BASE_URL=${APIC_BASE_URL:-$(apic_read_env "$env_file" APIC_BASE_URL)}
  [ -n "$APIC_PORT" ] || APIC_PORT=8000

  if [ -z "$APIC_BASE_URL" ]; then
    if [ -z "$APIC_HOST" ] && [ -t 0 ]; then
      printf "  APIC host/IP (example 192.168.0.10): "
      IFS= read -r APIC_HOST || exit 1
    fi
    [ -n "$APIC_HOST" ] || {
      printf "  APIC_HOST missing - run task 6 (Deploy), set APIC_HOST in .env, or set APIC_BASE_URL\n"
      exit 1
    }
    APIC_BASE_URL="http://$APIC_HOST:$APIC_PORT"
  fi
  APIC_BASE_URL=${APIC_BASE_URL%/}

  APIC_TOKEN=${APIC_TOKEN:-$(apic_read_env "$env_file" APIC_TOKEN)}
  if [ -z "$APIC_TOKEN" ] && [ -t 0 ]; then
    printf "  APIC token (input hidden): "
    stty -echo 2>/dev/null
    IFS= read -r APIC_TOKEN || { stty echo 2>/dev/null; exit 1; }
    stty echo 2>/dev/null
    printf "\n"
  fi

  export APIC_HOST APIC_PORT APIC_BASE_URL APIC_TOKEN
}

apic_curl() {
  body_file=$1
  use_token=$2
  url=$3
  shift 3

  if [ "$use_token" = "1" ] && [ -n "$APIC_TOKEN" ]; then
    curl -sS --max-time "${APIC_CURL_TIMEOUT:-20}" -o "$body_file" -w '%{http_code}' \
      -H "X-APIc-Token: $APIC_TOKEN" "$@" "$url"
  else
    curl -sS --max-time "${APIC_CURL_TIMEOUT:-20}" -o "$body_file" -w '%{http_code}' \
      "$@" "$url"
  fi
}

apic_body() {
  if [ -s "$1" ]; then
    cat "$1"
  else
    printf '(empty)'
  fi
}

apic_report() {
  ok=$1
  name=$2
  detail=$3

  if [ "$ok" -eq 0 ]; then
    printf "  PASS  %s\n" "$name"
  else
    printf "  FAIL  %s\n" "$name"
    [ -z "$detail" ] || printf "        %s\n" "$detail"
    failed=1
  fi
}

apic_powershell() {
  command -v iconv >/dev/null 2>&1 || {
    printf "  iconv is required\n"
    return 1
  }
  loader='$s=[Console]::In.ReadToEnd(); . ([ScriptBlock]::Create([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($s))))'
  enc=$(printf '%s' "$loader" | iconv -t UTF-16LE | base64 | tr -d '\n') || return 1
  base64 < "$1" | tr -d '\n' | apic_ssh "$APIC_USER@$APIC_HOST" powershell.exe -NoProfile -OutputFormat Text -EncodedCommand "$enc"
}
