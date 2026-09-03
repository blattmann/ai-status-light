#!/usr/bin/env bash
set -eu

REPO_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
TMP_HOME=$(mktemp -d)
trap 'rm -rf "$TMP_HOME"' EXIT

export HOME="$TMP_HOME/home"
mkdir -p "$HOME/.copilot/hooks" "$HOME/.ai-status-light" "$HOME/.local/bin" "$HOME/esphome"

cat > "$HOME/esphome/ai-status-light.config.json" <<'JSON'
{
  "hostname": "ai-light-mac.local",
  "fallback_ip": "192.168.0.105"
}
JSON

cat > "$HOME/esphome/ai-status-light-mac.config.json" <<'JSON'
{
  "hostname": "ai-light-mac.local",
  "fallback_ip": "192.168.0.105"
}
JSON

cat > "$HOME/.copilot/hooks/traffic-light.json" <<'JSON'
{
  "hooks": {
    "UserPromptSubmit": [{ "type": "command", "command": "echo old-traffic" }],
    "Stop": [{ "type": "command", "command": "echo old-stop" }]
  }
}
JSON

cat > "$HOME/.copilot/hooks/ai-status-light.json" <<'JSON'
{
  "hooks": {
    "UserPromptSubmit": [{ "type": "command", "command": "AI_LIGHT_CONFIG=\"$HOME/esphome/ai-status-light.config.json\" \"$HOME/.local/bin/ai-status-light\" yellow >/dev/null 2>&1 || true" }],
    "Stop": [{ "type": "command", "command": "AI_LIGHT_CONFIG=\"$HOME/esphome/ai-status-light.config.json\" \"$HOME/.local/bin/ai-status-light\" green >/dev/null 2>&1 || true" }]
  }
}
JSON

printf 'y\n' | env HOME="$HOME" AI_STATUS_LIGHT_AUTO_PROFILE="ai-status-light-mac" "$REPO_DIR/scripts/mac/install.sh" >/tmp/legacy-install.out 2>&1 || {
  cat /tmp/legacy-install.out
  echo 'legacy-hook migration regression failed before migration logic'
  exit 1
}

hooks=$(for f in "$HOME/.copilot/hooks"/*.json; do
  [ -f "$f" ] && basename "$f"
done | sort)
printf '%s\n' "$hooks"

if printf '%s\n' "$hooks" | grep -q '^traffic-light.json$'; then
  echo 'traffic-light.json still active after migration'
  exit 1
fi

active_count=$(printf '%s\n' "$hooks" | grep -E '^ai-status-light\.json$|^ai-status-light-[A-Za-z0-9_.-]+\.json$' | wc -l | tr -d ' ')
if [ "$active_count" -ne 1 ]; then
  echo "expected exactly one active AI Status Light hook, found $active_count"
  exit 1
fi

echo 'legacy hook migration regression passed'
