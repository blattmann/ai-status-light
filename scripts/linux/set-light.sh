#!/bin/sh
set -eu

STATE="${1:-}"
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_CONFIG="$SCRIPT_DIR/../../firmware/ai-status-light.config.json"
SCRIPT_NAME=$(basename "$0")
CLIENT_DIR="$HOME/.ai-status-light"
SELECTED_PROFILE_FILE="$CLIENT_DIR/selected-profile"

resolve_config_file() {
  if [ -n "${AI_LIGHT_CONFIG:-}" ]; then
    printf '%s\n' "$AI_LIGHT_CONFIG"
    return 0
  fi

  if [ "$SCRIPT_NAME" = "ai-status-light" ]; then
    if [ -f "$SELECTED_PROFILE_FILE" ]; then
      selected_profile=$(tr -d '\r' < "$SELECTED_PROFILE_FILE" 2>/dev/null || true)
      if [ -n "$selected_profile" ] && [ -f "$HOME/esphome/${selected_profile}.config.json" ]; then
        printf '%s\n' "$HOME/esphome/${selected_profile}.config.json"
        return 0
      fi
    fi
    printf '%s\n' "$HOME/esphome/ai-status-light.config.json"
    return 0
  fi

  if printf '%s' "$SCRIPT_NAME" | grep -q '^ai-status-light-'; then
    printf '%s\n' "$HOME/esphome/${SCRIPT_NAME}.config.json"
    return 0
  fi

  printf '%s\n' "$HOME/esphome/ai-status-light.config.json"
}

resolve_host_ip() {
  target="$1"
  [ -n "$target" ] || return 1

  if printf '%s' "$target" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'; then
    printf '%s\n' "$target"
    return 0
  fi

  if command -v getent >/dev/null 2>&1; then
    resolved=$(getent ahostsv4 "$target" 2>/dev/null | awk 'NR==1 {print $1}' || true)
    if [ -n "$resolved" ]; then
      printf '%s\n' "$resolved"
      return 0
    fi
  fi

  if command -v python3 >/dev/null 2>&1; then
    resolved=$(python3 - "$target" <<'PY'
import socket, sys
host = sys.argv[1]
try:
    infos = socket.getaddrinfo(host, 80, type=socket.SOCK_STREAM)
    for info in infos:
        ip = info[4][0]
        if ':' not in ip:
            print(ip)
            raise SystemExit(0)
except Exception:
    pass
raise SystemExit(1)
PY
) || true
    if [ -n "$resolved" ]; then
      printf '%s\n' "$resolved"
      return 0
    fi
  fi

  return 1
}

CONFIG_FILE=$(resolve_config_file)
if [ ! -f "$CONFIG_FILE" ] && [ "$SCRIPT_NAME" = "ai-status-light" ] && [ -f "$PROJECT_CONFIG" ]; then
  CONFIG_FILE="$PROJECT_CONFIG"
fi

if [ ! -f "$CONFIG_FILE" ]; then
  echo "No AI Status Light configuration found for $SCRIPT_NAME. Expected: $CONFIG_FILE" >&2
  exit 1
fi

config_value() {
  python3 - "$CONFIG_FILE" "$1" <<'PY'
import json
import sys

try:
    with open(sys.argv[1], encoding="utf-8") as config_file:
        value = json.load(config_file).get(sys.argv[2], "")
    print(value)
except (OSError, ValueError):
    print("")
PY
}

PRIMARY_HOST="${AI_LIGHT_HOST:-$(config_value hostname)}"
FALLBACK_HOST=$(config_value fallback_ip)

if [ -z "$PRIMARY_HOST" ]; then
  PRIMARY_HOST="ai-status-light.local"
fi

case "$STATE" in
  red|needs-you|waiting)
    BUTTON_NAME="Needs%20You%20-%20Red"
    ;;
  yellow|working|running)
    BUTTON_NAME="Working%20-%20Yellow"
    ;;
  green|done|finished)
    BUTTON_NAME="Done%20-%20Green"
    ;;
  off)
    BUTTON_NAME="Off"
    ;;
  *)
    echo "Usage: $0 <red|yellow|green|off>" >&2
    exit 2
    ;;
esac

send_status() {
  target="$1"
  resolved_ip="${2:-}"
  local_http_code=""

  set +e
  if [ -n "$resolved_ip" ]; then
    local_http_code=$(curl --silent --location --connect-timeout 2 --max-time 5 \
      --request POST \
      --header "Host: $target" \
      --connect-to "$target:80:$resolved_ip:80" \
      "http://$target/button/${BUTTON_NAME}/press" \
      --output /dev/null \
      --write-out '%{http_code}' 2>/dev/null)
  else
    local_http_code=$(curl --silent --location --connect-timeout 2 --max-time 5 \
      --request POST \
      "http://$target/button/${BUTTON_NAME}/press" \
      --output /dev/null \
      --write-out '%{http_code}' 2>/dev/null)
  fi
  curl_rc=$?
  set -e

  if [ "$curl_rc" -eq 0 ] && printf '%s' "$local_http_code" | grep -Eq '2[0-9][0-9]|3[0-9][0-9]'; then
    return 0
  fi

  return 1
}

attempt_target() {
  target="$1"
  resolved_ip="${2:-}"
  if [ -n "$target" ] && send_status "$target" "$resolved_ip"; then
    return 0
  fi
  return 1
}

attempted_targets=""
if [ -n "$PRIMARY_HOST" ]; then
  PRIMARY_RESOLVED=$(resolve_host_ip "$PRIMARY_HOST" || true)
  if [ -n "$PRIMARY_RESOLVED" ]; then
    attempted_targets="primary host $PRIMARY_HOST (resolved $PRIMARY_RESOLVED)"
  else
    attempted_targets="primary host $PRIMARY_HOST"
  fi
  if attempt_target "$PRIMARY_HOST" "$PRIMARY_RESOLVED"; then
    exit 0
  fi
fi

if [ -n "$FALLBACK_HOST" ] && [ "$FALLBACK_HOST" != "$PRIMARY_HOST" ]; then
  FALLBACK_RESOLVED=$(resolve_host_ip "$FALLBACK_HOST" || true)
  if [ -n "$FALLBACK_RESOLVED" ]; then
    attempted_targets="$attempted_targets; fallback_ip $FALLBACK_HOST (resolved $FALLBACK_RESOLVED)"
  else
    attempted_targets="$attempted_targets; fallback_ip $FALLBACK_HOST"
  fi
  if attempt_target "$FALLBACK_HOST" "$FALLBACK_RESOLVED"; then
    exit 0
  fi
fi

echo "Could not reach AI Status Light. Attempted: $attempted_targets" >&2
exit 1
