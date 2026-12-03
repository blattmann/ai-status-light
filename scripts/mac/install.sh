#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)
CLIENT_DIR="$HOME/.ai-status-light"
BIN_DIR="$HOME/.local/bin"
HOOK_DIR="$HOME/.copilot/hooks"
ESPHOME_DIR="$HOME/esphome"
GENERIC_CONFIG_FILE="$ESPHOME_DIR/ai-status-light.config.json"
SELECTED_PROFILE_FILE="$CLIENT_DIR/selected-profile"
AUTO_HOOK_FILE="$HOOK_DIR/ai-status-light.json"
LEGACY_HOOK_DIR="$CLIENT_DIR/legacy-hooks"

migrate_legacy_hooks() {
  legacy_hook_files=""
  for hook_path in "$HOOK_DIR"/traffic-light.json "$HOOK_DIR"/ai-status-light-*.json; do
    [ -e "$hook_path" ] || continue
    base_name=$(basename "$hook_path")
    if [ "$base_name" = "ai-status-light.json" ]; then
      continue
    fi
    if [ "$base_name" = "traffic-light.json" ] || printf '%s' "$base_name" | grep -Eq '^ai-status-light-[A-Za-z0-9_.-]+\.json$'; then
      legacy_hook_files="${legacy_hook_files}${legacy_hook_files:+\n}$hook_path"
    fi
  done

  [ -n "$legacy_hook_files" ] || return 0

  printf 'Detected legacy AI Status Light hook files that may trigger multiple devices:\n'
  printf '%b\n' "$legacy_hook_files" | while IFS= read -r hook_path; do
    [ -n "$hook_path" ] || continue
    printf '  - %s\n' "$hook_path"
  done

  if [ -t 0 ]; then
    printf 'Move these files to %s and keep only the shared ai-status-light.json hook? [Y/n]: ' "$LEGACY_HOOK_DIR"
    IFS= read -r move_choice || move_choice='Y'
    move_choice=${move_choice:-Y}
  else
    move_choice='Y'
  fi
  move_choice_lower=$(printf '%s' "$move_choice" | tr '[:upper:]' '[:lower:]')

  case "$move_choice_lower" in
    y|yes|"")
      mkdir -p "$LEGACY_HOOK_DIR"
      printf '%b\n' "$legacy_hook_files" | while IFS= read -r hook_path; do
        [ -n "$hook_path" ] || continue
        base_name=$(basename "$hook_path")
        backup_path="$LEGACY_HOOK_DIR/$base_name"
        if [ -e "$backup_path" ]; then
          backup_path="$LEGACY_HOOK_DIR/${base_name}.$(date +%Y%m%d-%H%M%S)"
        fi
        mv "$hook_path" "$backup_path"
        printf 'Moved %s -> %s\n' "$hook_path" "$backup_path"
      done
      ;;
    *)
      printf 'Leaving the legacy hook files in place. VS Code may continue to trigger multiple devices.\n'
      ;;
  esac
}

install_profile_command() {
  profile_name="$1"
  [ -n "$profile_name" ] || return 0
  ln -sf "$CLIENT_DIR/ai-status-light" "$BIN_DIR/$profile_name"
}

write_selected_hook() {
  selected_profile="$1"
  selected_config="$2"
  cat > "$AUTO_HOOK_FILE" <<EOF
{
  "version": 1,
  "hooks": {
    "userPromptSubmitted": [
      {
        "type": "command",
        "command": "AI_LIGHT_CONFIG=\"$selected_config\" \"$HOME/.local/bin/ai-status-light\" yellow >/dev/null 2>&1 || true",
        "timeoutSec": 12
      }
    ],
    "notification": [
      {
        "type": "command",
        "matcher": "permission_prompt",
        "command": "AI_LIGHT_CONFIG=\"$selected_config\" \"$HOME/.local/bin/ai-status-light\" red >/dev/null 2>&1 || true",
        "timeoutSec": 12
      }
    ],
    "postToolUse": [
      {
        "type": "command",
        "command": "AI_LIGHT_CONFIG=\"$selected_config\" \"$HOME/.local/bin/ai-status-light\" yellow >/dev/null 2>&1 || true",
        "timeoutSec": 12
      }
    ],
    "postToolUseFailure": [
      {
        "type": "command",
        "command": "AI_LIGHT_CONFIG=\"$selected_config\" \"$HOME/.local/bin/ai-status-light\" yellow >/dev/null 2>&1 || true",
        "timeoutSec": 12
      }
    ],
    "agentStop": [
      {
        "type": "command",
        "command": "AI_LIGHT_CONFIG=\"$selected_config\" \"$HOME/.local/bin/ai-status-light\" green >/dev/null 2>&1 || true",
        "timeoutSec": 12
      }
    ]
  }
}
EOF
}

ensure_path_exports() {
  case "${SHELL##*/}" in
    bash) PROFILE_FILES="$HOME/.bash_profile $HOME/.bashrc" ;;
    zsh) PROFILE_FILES="$HOME/.zprofile $HOME/.zshrc" ;;
    *) PROFILE_FILES="$HOME/.profile $HOME/.zshrc" ;;
  esac
  PATH_LINE='export PATH="$HOME/.local/bin:$PATH"'
  for PROFILE_FILE in $PROFILE_FILES; do
    if [ -f "$PROFILE_FILE" ]; then
      if ! grep -Fq "$PATH_LINE" "$PROFILE_FILE" 2>/dev/null; then
        printf '\n# AI Status Light\n%s\n' "$PATH_LINE" >> "$PROFILE_FILE"
      fi
    fi
  done
  if [ ! -f "$HOME/.bash_profile" ] && [ ! -f "$HOME/.bashrc" ] && [ ! -f "$HOME/.zprofile" ] && [ ! -f "$HOME/.zshrc" ] && [ ! -f "$HOME/.profile" ]; then
    printf '\n# AI Status Light\n%s\n' "$PATH_LINE" >> "$HOME/.zprofile"
  fi
}

backup_file_if_exists() {
  file_path="$1"
  [ -e "$file_path" ] || return 0

  backup_path="${file_path}.bak.$(date +%Y%m%d-%H%M%S)"
  cp "$file_path" "$backup_path"
  printf 'Backed up %s -> %s\n' "$file_path" "$backup_path"
}

sync_dashboard_assets() {
  mkdir -p "$ESPHOME_DIR/dashboard"
  cp "$PROJECT_ROOT/firmware/dashboard/ai-status-light-dashboard.css" "$ESPHOME_DIR/dashboard/ai-status-light-dashboard.css"
  cp "$PROJECT_ROOT/firmware/dashboard/ai-status-light-dashboard.js" "$ESPHOME_DIR/dashboard/ai-status-light-dashboard.js"
  printf 'Synced dashboard assets to %s\n' "$ESPHOME_DIR/dashboard"
}

write_profile_yaml() {
  profile_name="$1"
  config_file="$ESPHOME_DIR/${profile_name}.config.json"
  yaml_file="$ESPHOME_DIR/${profile_name}.yaml"

  [ -f "$config_file" ] || return 0

  backup_file_if_exists "$yaml_file"

  cp "$PROJECT_ROOT/firmware/ai-status-light.yaml" "$yaml_file"
  awk -v profile_name="$profile_name" '
    BEGIN { replaced = 0 }
    {
      if (!replaced && $0 ~ /^substitutions:/) {
        print "substitutions: !include " profile_name ".config.json"
        replaced = 1
        next
      }
      print
    }
    END {
      if (!replaced) {
        print "substitutions: !include " profile_name ".config.json"
      }
    }
  ' "$yaml_file" > "$yaml_file.tmp" && mv "$yaml_file.tmp" "$yaml_file"

  printf 'Wrote %s for %s\n' "$yaml_file" "$config_file"
}

choose_auto_profile() {
  selected_profile="${AI_STATUS_LIGHT_AUTO_PROFILE:-}"
  if [ -z "$selected_profile" ] && [ -f "$SELECTED_PROFILE_FILE" ]; then
    selected_profile=$(tr -d '\r' < "$SELECTED_PROFILE_FILE" 2>/dev/null || true)
  fi

  if [ -n "$selected_profile" ] && [ -f "$ESPHOME_DIR/${selected_profile}.config.json" ]; then
    if [ -n "$PROFILE_NAMES" ] && [ -t 0 ] && [ -z "${AI_STATUS_LIGHT_AUTO_PROFILE:-}" ] && [ "$PROFILE_NAMES" != "$selected_profile" ]; then
      PROFILE_LIST=$(printf '%s\n' "$PROFILE_NAMES" | sed '/^$/d' | sort)
      PROFILE_COUNT=$(printf '%s\n' "$PROFILE_LIST" | grep -c '.' || true)
      if [ "$PROFILE_COUNT" -gt 1 ]; then
        printf 'Current automatic profile: %s\n' "$selected_profile"
        printf 'Keep this selection? [Y/n]: '
        IFS= read -r keep_choice || keep_choice='Y'
        keep_choice=${keep_choice:-Y}
        case "${keep_choice,,}" in
          y|yes|"")
            printf '%s\n' "$selected_profile"
            return 0
            ;;
        esac
      fi
    fi
    printf '%s\n' "$selected_profile"
    return 0
  fi

  if [ -n "$PROFILE_NAMES" ] && [ -t 0 ] && [ -z "${AI_STATUS_LIGHT_AUTO_PROFILE:-}" ] && [ ! -f "$SELECTED_PROFILE_FILE" ]; then
    PROFILE_LIST=$(printf '%s\n' "$PROFILE_NAMES" | sed '/^$/d' | sort)
    PROFILE_COUNT=$(printf '%s\n' "$PROFILE_LIST" | grep -c '.' || true)
    if [ "$PROFILE_COUNT" -gt 1 ]; then
      printf 'Multiple AI Status Light profiles were detected.\n'
      index=1
      printf '%s\n' "$PROFILE_LIST" | while IFS= read -r profile_name; do
        [ -n "$profile_name" ] || continue
        printf '  %s. %s\n' "$index" "$profile_name"
        index=$((index + 1))
      done
      printf 'Select the automatic VS Code profile [1-%s]: ' "$PROFILE_COUNT"
      IFS= read -r choice || choice="1"
      choice=${choice:-1}
      if printf '%s' "$choice" | grep -Eq '^[0-9]+$'; then
        selected_profile=$(printf '%s\n' "$PROFILE_LIST" | sed -n "${choice}p" | tr -d '\r')
        if [ -n "$selected_profile" ]; then
          printf '%s\n' "$selected_profile"
          return 0
        fi
      fi
    fi
  fi

  if [ -n "$PROFILE_NAMES" ]; then
    profile_name=$(printf '%s\n' "$PROFILE_NAMES" | tr ' ' '\n' | sed '/^$/d' | head -n 1)
    if [ -n "$profile_name" ]; then
      printf '%s\n' "$profile_name"
      return 0
    fi
  fi

  if [ -f "$GENERIC_CONFIG_FILE" ]; then
    printf 'ai-status-light\n'
    return 0
  fi

  printf 'ai-status-light\n'
}

mkdir -p "$CLIENT_DIR" "$BIN_DIR" "$HOOK_DIR" "$ESPHOME_DIR"
cp "$SCRIPT_DIR/set-light.sh" "$CLIENT_DIR/set-light.sh"
cp "$SCRIPT_DIR/ai-status-light" "$CLIENT_DIR/ai-status-light"
cp "$PROJECT_ROOT/scripts/unix/network.py" "$CLIENT_DIR/network.py"
chmod +x "$CLIENT_DIR/set-light.sh" "$CLIENT_DIR/ai-status-light"
ln -sf "$CLIENT_DIR/ai-status-light" "$BIN_DIR/ai-status-light"

ensure_path_exports
sync_dashboard_assets

PROFILE_FILES="$(find "$ESPHOME_DIR" -maxdepth 1 -type f -name 'ai-status-light*.config.json' 2>/dev/null | sort)"
PROFILE_NAMES=""
for config_file in $PROFILE_FILES; do
  [ -e "$config_file" ] || continue
  base_name=$(basename "$config_file" .config.json)
  if [ "$base_name" != "ai-status-light" ]; then
    PROFILE_NAMES="$PROFILE_NAMES
$base_name"
    install_profile_command "$base_name"
  fi
done
PROFILE_NAMES=$(printf '%s\n' "$PROFILE_NAMES" | sed '/^$/d' | sort | tr '\n' ' ')

for config_file in $PROFILE_FILES; do
  [ -e "$config_file" ] || continue
  base_name=$(basename "$config_file" .config.json)
  write_profile_yaml "$base_name"
done

if [ -f "$GENERIC_CONFIG_FILE" ]; then
  write_profile_yaml "ai-status-light"
fi

if [ -n "$PROFILE_NAMES" ] && [ -t 0 ] && [ -z "${AI_STATUS_LIGHT_AUTO_PROFILE:-}" ] && [ ! -f "$SELECTED_PROFILE_FILE" ]; then
  PROFILE_LIST=$(printf '%s\n' "$PROFILE_NAMES" | sed '/^$/d' | sort)
  PROFILE_COUNT=$(printf '%s\n' "$PROFILE_LIST" | grep -c '.' || true)
  if [ "$PROFILE_COUNT" -gt 1 ]; then
    printf 'Multiple AI Status Light profiles were detected.\n'
    index=1
    printf '%s\n' "$PROFILE_LIST" | while IFS= read -r profile_name; do
      [ -n "$profile_name" ] || continue
      printf '  %s. %s\n' "$index" "$profile_name"
      index=$((index + 1))
    done
    printf 'Select the automatic VS Code profile [1-%s]: ' "$PROFILE_COUNT"
    IFS= read -r choice || choice="1"
    choice=${choice:-1}
    if printf '%s' "$choice" | grep -Eq '^[0-9]+$'; then
      selected_profile=$(printf '%s\n' "$PROFILE_LIST" | sed -n "${choice}p" | tr -d '\r')
      if [ -n "$selected_profile" ]; then
        AI_STATUS_LIGHT_AUTO_PROFILE="$selected_profile"
      fi
    fi
  fi
fi

if [ -z "$PROFILE_FILES" ] && [ ! -f "$GENERIC_CONFIG_FILE" ]; then
  cp "$PROJECT_ROOT/firmware/ai-status-light.config.json" "$GENERIC_CONFIG_FILE"
  write_profile_yaml "ai-status-light"
fi

migrate_legacy_hooks

auto_profile=$(choose_auto_profile)
if [ -n "$auto_profile" ]; then
  printf '%s\n' "$auto_profile" > "$SELECTED_PROFILE_FILE"
fi

auto_config="$GENERIC_CONFIG_FILE"
if [ "$auto_profile" != "ai-status-light" ] && [ -f "$ESPHOME_DIR/${auto_profile}.config.json" ]; then
  auto_config="$ESPHOME_DIR/${auto_profile}.config.json"
fi
write_selected_hook "$auto_profile" "$auto_config"

if command -v python3 >/dev/null 2>&1; then
  AI_LIGHT_CONFIG="$auto_config" "$CLIENT_DIR/ai-status-light" refresh-ip || true
else
  printf 'WARN  Install Python 3 and run ai-status-light refresh-ip to discover the fallback IP.\n'
fi

printf 'Detected profiles:\n'
if [ -n "$PROFILE_FILES" ]; then
  for config_file in $PROFILE_FILES; do
    [ -e "$config_file" ] || continue
    printf '  - %s\n' "$(basename "$config_file" .config.json)"
  done
else
  printf '  - ai-status-light\n'
fi
printf 'Selected automatic profile: %s\n' "$auto_profile"
printf 'Selected configuration: %s\n' "$auto_config"
printf 'Installed command names: %s\n' "$(printf '%s\n' "$PROFILE_NAMES ai-status-light" | sed '/^$/d' | sort -u | tr '\n' ' ' | sed 's/[[:space:]]\+$//')"
printf 'VS Code hook: %s\n' "$AUTO_HOOK_FILE"
printf 'Diagnostic command: ai-status-light doctor\n'
printf 'Open a new Terminal window before using the installed AI Status Light commands.\n'
printf '\nTo apply firmware or dashboard asset changes, rebuild and reinstall the ESPHome firmware from %s.\n' "$ESPHOME_DIR"
printf 'Installation complete. You can close this window.\n'
