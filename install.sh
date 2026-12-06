#!/usr/bin/env bash
# Link this repo's Claude Code config into ~/.claude (macOS, Linux, WSL).
# Safe to re-run. Anything already there that isn't our link is moved to <name>.bak-<timestamp>.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
STAMP="$(date +%Y%m%d-%H%M%S)"
mkdir -p "$DEST"

link() {  # link <repo path> <dest path>
  local src="$1" dst="$2" name
  name="${dst#"$DEST"/}"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    echo "ok      $name"
    return
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    if [ -f "$dst" ] && [ ! -L "$dst" ] && ! cmp -s "$dst" "$src"; then
      echo "WARNING $name differs from the repo copy; check $dst.bak-$STAMP for changes to keep"
    fi
    mv "$dst" "$dst.bak-$STAMP"
  fi
  ln -s "$src" "$dst"
  echo "linked  $name"
}

for f in CLAUDE.md settings.json statusline.py keybindings.json; do
  [ -e "$REPO/$f" ] && link "$REPO/$f" "$DEST/$f"
done

# Personal skills: each folder in skills/ is linked as ~/.claude/skills/<name>.
# (skills/synced is managed by the claude.ai account sync; never put anything there.)
if [ -d "$REPO/skills" ]; then
  mkdir -p "$DEST/skills"
  for s in "$REPO"/skills/*/; do
    [ -d "$s" ] || continue
    s="${s%/}"
    link "$s" "$DEST/skills/$(basename "$s")"
  done
fi

command -v python3 >/dev/null 2>&1 || echo "NOTE    python3 not found: the status line needs it"
echo "Done. Restart Claude Code to pick up the changes."
