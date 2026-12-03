#!/usr/bin/env bash
set -eu

REPO_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
TMP_HOME=$(mktemp -d)
trap 'rm -rf "$TMP_HOME"' EXIT

export HOME="$TMP_HOME/home"
mkdir -p "$HOME/.ai-status-light" "$HOME/.local/bin" "$HOME/esphome" "$HOME/.copilot/hooks"

cat > "$HOME/esphome/ai-status-light-mac.config.json" <<'JSON'
{
  "hostname": "ai-light-mac.local",
  "fallback_ip": "192.168.0.105"
}
JSON

printf '%s\n' 'ai-status-light-mac' > "$HOME/.ai-status-light/selected-profile"

cat > "$HOME/.ai-status-light/set-light.sh" <<'SH'
#!/usr/bin/env bash
set -eu
printf 'AI_LIGHT_CONFIG=%s\n' "${AI_LIGHT_CONFIG:-}"
printf 'STATE=%s\n' "${1:-}"
SH
chmod +x "$HOME/.ai-status-light/set-light.sh"

OUTPUT=$("$REPO_DIR/scripts/mac/ai-status-light" red 2>&1)
printf '%s\n' "$OUTPUT"

grep -q 'AI_LIGHT_CONFIG=' <<< "$OUTPUT"
grep -q "AI_LIGHT_CONFIG=$HOME/esphome/ai-status-light-mac.config.json" <<< "$OUTPUT"
grep -q 'STATE=red' <<< "$OUTPUT"

ln -s "$REPO_DIR/scripts/mac/ai-status-light" "$HOME/.local/bin/ai-status-light-mac"
NAMED_OUTPUT=$("$HOME/.local/bin/ai-status-light-mac" red 2>&1)
printf '%s\n' "$NAMED_OUTPUT"

grep -q 'AI_LIGHT_CONFIG=' <<< "$NAMED_OUTPUT"
grep -q "AI_LIGHT_CONFIG=$HOME/esphome/ai-status-light-mac.config.json" <<< "$NAMED_OUTPUT"
grep -q 'STATE=red' <<< "$NAMED_OUTPUT"

echo "runtime handoff regression passed"
