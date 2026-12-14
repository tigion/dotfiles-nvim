#!/usr/bin/env bash
# Symlinks <repo>/config to ~/.config/nvim.
# An existing config is renamed with a timestamp, unless it already links there.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$DIR/config"
TARGET="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"

if [[ ! -d "$SOURCE" ]]; then
  echo "Error: repo config $SOURCE does not exist." >&2
  exit 1
fi

mkdir -p "$(dirname "$TARGET")"

# Existing config already points to the same target? Then skip backup and linking.
if [[ -L "$TARGET" && "$(readlink -f "$TARGET")" == "$(readlink -f "$SOURCE")" ]]; then
  echo "Existing config already points to the repo config: $TARGET -> $SOURCE"
  exit 0
fi

# Back up the existing config (directory, link, or broken link)
if [[ -e "$TARGET" || -L "$TARGET" ]]; then
  BACKUP="${TARGET}.backup.$(date +%Y%m%d-%H%M%S)"
  mv "$TARGET" "$BACKUP"
  echo "Existing config backed up: $TARGET -> $BACKUP"
fi

ln -s "$SOURCE" "$TARGET"
echo "Config linked: $TARGET -> $SOURCE"
