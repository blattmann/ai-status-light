#!/usr/bin/env bash
set -eu

REPO_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
TMP_ROOT=$(mktemp -d)
trap 'rm -rf "$TMP_ROOT"' EXIT

export HOME="$TMP_ROOT/home"
mkdir -p "$HOME/esphome" "$HOME/.ai-status-light" "$HOME/.local/bin" "$TMP_ROOT/bin"

cat > "$HOME/esphome/ai-status-light.config.json" <<'JSON'
{
  "hostname": "ai-light-mac.local",
  "fallback_ip": "192.168.0.105"
}
JSON

cat > "$TMP_ROOT/bin/curl" <<'SH'
#!/usr/bin/env bash
set +e
url=""
for arg in "$@"; do
  if [[ "$arg" == http://* ]]; then
    url="$arg"
    break
  fi
done

if [[ -z "$url" ]]; then
  exit 1
fi

if [[ "$url" == *"ai-light-mac.local"* ]]; then
  echo "curl: (28) Resolving timed out" >&2
  exit 28
fi

if [[ "$url" == "http://192.168.0.105/button/Needs%20You%20-%20Red/press" ]]; then
  printf '%s\n' "$url" > "$HOME/fallback-request"
  printf '200'
  exit 0
fi

exit 1
SH
chmod +x "$TMP_ROOT/bin/curl"

export PATH="$TMP_ROOT/bin:$PATH"

platform=linux
if [[ "$(uname -s)" == Darwin ]]; then
  platform=mac
fi

if ! AI_LIGHT_CONFIG="$HOME/esphome/ai-status-light.config.json" "$REPO_DIR/scripts/$platform/set-light.sh" red >"$TMP_ROOT/output" 2>&1; then
  cat "$TMP_ROOT/output"
  echo "expected fallback retry to succeed with normalized endpoint mapping"
  exit 1
fi

grep -Fxq 'http://192.168.0.105/button/Needs%20You%20-%20Red/press' "$HOME/fallback-request"
printf '%s\n' 'fallback retry regression passed'
