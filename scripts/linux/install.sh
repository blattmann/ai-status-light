#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)
CLIENT_DIR="$HOME/.ai-status-light"
HOOK_DIR="$HOME/.copilot/hooks"
ESPHOME_DIR="$HOME/esphome"
CONFIG_FILE="$ESPHOME_DIR/ai-status-light.config.json"

mkdir -p "$CLIENT_DIR" "$HOOK_DIR" "$ESPHOME_DIR"
cp "$SCRIPT_DIR/set-light.sh" "$CLIENT_DIR/set-light.sh"
chmod +x "$CLIENT_DIR/set-light.sh"

if [ ! -f "$CONFIG_FILE" ]; then
  cp "$PROJECT_ROOT/firmware/ai-status-light.config.json" "$CONFIG_FILE"
fi

cp "$PROJECT_ROOT/hooks/linux/traffic-light.json" "$HOOK_DIR/traffic-light.json"

echo "Installed AI Status Light client files."
echo "Configuration: $CONFIG_FILE"
echo "VS Code hook: $HOOK_DIR/traffic-light.json"
