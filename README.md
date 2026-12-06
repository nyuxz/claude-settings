# claude-settings

My Claude Code config, shared across Mac, Windows (WSL) and native Windows.

| File | What it is |
|---|---|
| `CLAUDE.md` | Global instructions (reply style, end-of-reply marker) |
| `settings.json` | User settings: status line, effort levels, theme, voice, notifications, agent teams |
| `statusline.py` | Two-line status bar (Python 3, works on macOS / Linux / WSL / Windows) |
| `statusline.ps1` | Same status bar for native Windows without Python |
| `skills/` | Personal skills (optional; each folder is one skill) |

Not in here on purpose: login (`.credentials.json`, `.claude.json`), session history, and auto memory (it's tied to each machine's project paths).
Skills and plugins from the claude.ai account sync on their own after login.

## New machine

**macOS / Linux / WSL**

```bash
git clone https://github.com/nyuxz/claude-settings.git ~/claude-settings
~/claude-settings/install.sh
claude   # log in once
```

**Native Windows (PowerShell)**

```powershell
git clone https://github.com/nyuxz/claude-settings.git $HOME\claude-settings
powershell -ExecutionPolicy Bypass -File $HOME\claude-settings\install.ps1
```

On Windows, running Claude Code inside WSL (with tmux for agent-team split panes) is the main setup; use the WSL steps there.

## Day to day

- **Change a setting**: edit it in the repo (or via `/config`), then `git commit` + `git push`.
- **Pick up changes on another machine**: `git pull`. Mac/WSL use symlinks, so that's all. Native Windows copies files, so run `install.ps1` again.
- If Claude Code rewrites `~/.claude/settings.json` and it stops being a symlink, re-run `install.sh`: it backs up the changed file as `settings.json.bak-<time>` so you can copy any new setting into the repo.
