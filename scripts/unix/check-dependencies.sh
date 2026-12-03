#!/bin/sh
platform=$1
missing=0

has_python() {
  python=$(command -v python3 2>/dev/null) || return 1

  # On macOS the system path can point to the developer-tools stub.
  if [ "$platform" = mac ] && [ "$python" = /usr/bin/python3 ] &&
     ! /usr/bin/xcode-select -p >/dev/null 2>&1; then
    return 1
  fi
  "$python" --version >/dev/null 2>&1
}

offer_macos_python() {
  python_download=https://www.python.org/downloads/macos/
  homebrew_website=https://brew.sh/

  if [ ! -t 0 ]; then
    printf 'Default: get the macOS installer from %s\n' "$python_download" >&2
    printf 'Advanced: if you use Homebrew, run brew install python. Learn more at %s\n' "$homebrew_website" >&2
    return 1
  fi

  printf '\nHow would you like to get Python 3?\n' >&2
  printf '  1. Python.org installer (default)\n' >&2
  printf '  2. Homebrew (advanced)\n' >&2
  printf '     Homebrew is a command-line package manager for installing and updating Mac software.\n' >&2
  printf '  q. Quit setup\n' >&2
  printf 'Choose [1/2/q] (default 1): ' >&2
  IFS= read -r choice || return 1

  case "$choice" in
    ""|1)
      printf 'Open %s, install Python 3, then reopen setup.\n' "$python_download" >&2
      open "$python_download"
      ;;
    2)
      if ! command -v brew >/dev/null 2>&1; then
        printf 'Homebrew is unavailable in this Terminal. Installation instructions are at %s\n' "$homebrew_website" >&2
        printf 'Open the Homebrew website? [y/N] ' >&2
        IFS= read -r answer || return 1
        case "$answer" in
          y|Y|yes|Yes|YES) open "$homebrew_website" ;;
        esac
        return 1
      fi

      printf 'Run brew install python now? [y/N] ' >&2
      IFS= read -r answer || return 1
      case "$answer" in
        y|Y|yes|Yes|YES)
          if brew install python; then
            if has_python; then
              return 0
            fi
            printf 'Python was installed. Open a new Terminal, confirm python3 --version works, then rerun setup.\n' >&2
          else
            printf 'Homebrew did not finish installing Python. Check the output above before retrying setup.\n' >&2
          fi
          ;;
      esac
      ;;
    q|Q) ;;
    *) printf 'Please reopen setup and select 1 or 2.\n' >&2 ;;
  esac
  return 1
}

if ! has_python; then
  printf 'AI Status Light requires a working python3 command.\n' >&2
  if [ "$platform" != mac ] || ! offer_macos_python; then
    missing=1
  fi
fi

if ! command -v curl >/dev/null 2>&1; then
  printf 'AI Status Light requires curl for the status commands.\n' >&2
  missing=1
fi

if [ "$missing" -ne 0 ] && [ "$platform" = linux ]; then
  printf 'Install python3 and curl with your distribution’s package manager, then rerun setup.\n' >&2
  printf 'On Debian or Ubuntu: sudo apt install python3 curl\n' >&2
fi

exit "$missing"
