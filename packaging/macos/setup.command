#!/bin/sh
RESOURCES=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd) || exit 1

"$RESOURCES/scripts/mac/install.sh"
result=$?

if [ -t 0 ]; then
  printf '\nPress Enter to close setup. '
  IFS= read -r unused
fi
exit "$result"
