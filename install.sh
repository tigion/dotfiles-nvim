#!/usr/bin/env bash
# Symlinks <repo>/nvim to ~/.config/nvim.
# An existing config is renamed with a timestamp, unless it already links there.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$DIR/nvim"
TARGET="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"

if [[ ! -d "$SOURCE" ]]; then
  echo "Error: repo config $SOURCE does not exist." >&2
  exit 1
fi

mkdir -p "$(dirname "$TARGET")"

# Existing config already points to the same target? Then skip backup and linking.
if [[ -L "$TARGET" && "$(readlink -f "$TARGET")" == "$(readlink -f "$SOURCE")" ]]; then
  echo "Existing config already points to the repo config: $TARGET -> $SOURCE"
else
  # Back up the existing config (directory, link, or broken link)
  if [[ -e "$TARGET" || -L "$TARGET" ]]; then
    BACKUP="${TARGET}.backup.$(date +%Y%m%d-%H%M%S)"
    mv "$TARGET" "$BACKUP"
    echo "Existing config backed up: $TARGET -> $BACKUP"
  fi

  # Link the repo config to the target location
  ln -s "$SOURCE" "$TARGET"
  echo "Config linked: $TARGET -> $SOURCE"
fi

# Install spell files if they don't exist yet
SPELL_URL="https://ftp.nluug.nl/pub/vim/runtime/spell"
mkdir -p "$TARGET/spell"
for file in de.utf-8.spl de.utf-8.sug; do
  if [[ ! -f "$TARGET/spell/$file" ]]; then
    # Download to a temp file first, so an aborted download leaves no broken file behind
    curl -fL "$SPELL_URL/$file" -o "$TARGET/spell/$file.tmp"
    mv "$TARGET/spell/$file.tmp" "$TARGET/spell/$file"
  fi
done
