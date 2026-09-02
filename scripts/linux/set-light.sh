#!/bin/sh
set -eu

STATE="${1:-}"
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_CONFIG="$SCRIPT_DIR/../../firmware/ai-status-light.config.json"
USER_CONFIG="$HOME/esphome/ai-status-light.config.json"
CONFIG_FILE="${AI_LIGHT_CONFIG:-$USER_CONFIG}"

if [ ! -f "$CONFIG_FILE" ] && [ -f "$PROJECT_CONFIG" ]; then
  CONFIG_FILE="$PROJECT_CONFIG"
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
  curl --silent --fail --connect-timeout 1 --max-time 2 \
    --request POST "http://$1/button/${BUTTON_NAME}/press" \
    >/dev/null
}

if send_status "$PRIMARY_HOST"; then
  exit 0
fi

if [ -n "$FALLBACK_HOST" ] && [ "$FALLBACK_HOST" != "$PRIMARY_HOST" ]; then
  if send_status "$FALLBACK_HOST"; then
    exit 0
  fi
fi

echo "Could not reach AI Status Light at $PRIMARY_HOST or $FALLBACK_HOST" >&2
exit 1
