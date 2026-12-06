#!/usr/bin/env python3
# Claude Code status line (cross-platform Python port of statusline.ps1), two lines:
#   axivalo (main) │ cache 42m │ +156 −23 │ 1h12m
#   Opus 5.5 · xhigh │ ctx ███░░░░░░░ 31% 62k/200k │ 5h ████░░ 64% ↻2h14m · 7d █████░ 88% ↻3d4h
# Works on Linux/WSL, macOS and Windows (python3, standard library only).

import json
import os
import re
import sys
import time

FULL, EMPT, VBAR, DOT, RST, MINUS = "█", "░", "│", "·", "↻", "−"


def c(code, text):
    return f"\x1b[{code}m{text}\x1b[0m"


def pct_color(p):
    return "31" if p >= 80 else "33" if p >= 50 else "32"


def bar(p, w):
    if w <= 0:
        return ""
    p = max(0.0, min(100.0, p))
    n = int(round(p / 100 * w))
    return c(pct_color(p), FULL * n) + c("90", EMPT * (w - n)) + " "


def tok(n):
    if n >= 1e6:
        return f"{n / 1e6:.1f}".rstrip("0").rstrip(".") + "M"
    if n >= 1e3:
        return f"{n / 1e3:.0f}k"
    return f"{n:.0f}"


def num(v, default=0.0):
    try:
        return float(v)
    except (TypeError, ValueError):
        return default


def left(epoch):
    """Time until an epoch-seconds timestamp: 3d4h / 2h14m / 7m"""
    if not epoch:
        return ""
    secs = int(num(epoch)) - int(time.time())
    if secs <= 0:
        return "now"
    days, rem = divmod(secs, 86400)
    hours, rem = divmod(rem, 3600)
    mins = rem // 60
    if days >= 1:
        return f"{days}d{hours}h"
    if hours >= 1:
        return f"{hours}h{mins:02d}m"
    return f"{max(1, mins)}m"


def dur(ms):
    """Elapsed milliseconds: <1m / 42m / 1h12m"""
    m = int(ms // 60000)
    if m < 1:
        return "<1m"
    if m < 60:
        return f"{m}m"
    return f"{m // 60}h{m % 60:02d}m"


def limit(label, win, w):
    p = num(win.get("used_percentage"))
    s = f"{label} " + bar(p, w) + c(pct_color(p), f"{p:.0f}%")
    l = left(win.get("resets_at"))
    if l:
        s += c("90", f" {RST}{l}")
    return s


def get_branch(d):
    """Current branch read straight from .git (git binary not required)."""
    git_dir = None
    while d:
        g = os.path.join(d, ".git")
        if os.path.isdir(g):
            git_dir = g
            break
        if os.path.isfile(g):  # worktree / submodule: ".git" file
            with open(g, encoding="utf-8", errors="replace") as f:
                m = re.match(r"^gitdir:\s*(.+)$", f.readline().strip())
            if m:
                git_dir = m.group(1).strip()
                if not os.path.isabs(git_dir):
                    git_dir = os.path.join(d, git_dir)
            break
        parent = os.path.dirname(d)
        if not parent or parent == d:
            break
        d = parent
    if not git_dir:
        return ""
    try:
        with open(os.path.join(git_dir, "HEAD"), encoding="utf-8", errors="replace") as f:
            head = f.readline().strip()
    except OSError:
        return ""
    m = re.match(r"^ref:\s*refs/heads/(.+)$", head)
    if m:
        return m.group(1).strip()
    if re.match(r"^[0-9a-f]{7,}", head):
        return head[:7]
    return ""


def write_out(text):
    sys.stdout.buffer.write((text + "\n").encode("utf-8"))
    sys.stdout.flush()


def main():
    d = json.loads(sys.stdin.buffer.read().decode("utf-8"))
    sep = c("90", f" {VBAR} ")

    # Narrow terminal: drop the bars.
    try:
        cols = int(os.environ.get("COLUMNS", "0"))
    except ValueError:
        cols = 0
    compact = 0 < cols < 100
    ctx_w = 0 if compact else 10
    lim_w = 0 if compact else 6

    # ===================== Line 1: where you are / this session =====================
    line1 = []

    cwd = (d.get("workspace") or {}).get("current_dir") or d.get("cwd") or ""
    if cwd:
        folder = re.split(r"[\\/]", cwd.rstrip("/\\"))[-1] or cwd
        proj = c("1;34", folder)
        branch = get_branch(cwd)
        if branch:
            proj += " " + c("35", f"({branch})")
        line1.append(proj)

    # Prompt cache: dim while warm, yellow in the last 5 minutes, red once cold
    pc = d.get("prompt_cache")
    if pc and pc.get("caching_observed") is not False:
        if pc.get("warm") is True:
            exp = pc.get("expires_at")
            if exp:
                secs = int(num(exp)) - int(time.time())
                if secs <= 0:
                    line1.append(c("31", "cache cold"))
                elif secs <= 300:
                    line1.append(c("33", "cache " + left(exp)))
                else:
                    line1.append(c("90", "cache " + left(exp)))
            else:
                line1.append(c("90", "cache warm"))
        else:
            line1.append(c("31", "cache cold"))

    # Lines changed this session
    cost = d.get("cost") or {}
    add = int(num(cost.get("total_lines_added")))
    rem = int(num(cost.get("total_lines_removed")))
    if add == 0 and rem == 0:
        line1.append(c("90", f"+0 {MINUS}0"))
    else:
        line1.append(c("32", f"+{add}") + " " + c("31", f"{MINUS}{rem}"))

    # Session length
    if cost.get("total_duration_ms") is not None:
        line1.append(c("90", dur(num(cost.get("total_duration_ms")))))

    # ===================== Line 2: model / context / plan usage =====================
    model = d.get("model") or {}
    mid = str(model.get("id") or "")
    name = str(model.get("display_name") or "")
    m = re.search(r"claude-([a-z]+)-(\d+)(?:-(\d{1,2}))?(?=$|-|\[)", mid)
    if not re.search(r"\d", name) and m:
        name = m.group(1).title() + " " + m.group(2)
        if m.group(3):
            name += "." + m.group(3)
    if not name:
        name = mid or "Claude"
    head = c("1;36", name)

    eff = str((d.get("effort") or {}).get("level") or "")
    if eff:
        eff_color = {"low": "90", "medium": "37", "high": "34", "xhigh": "35", "max": "1;35"}.get(eff, "37")
        head += c("90", f" {DOT} ") + c(eff_color, eff)
    if d.get("fast_mode") is True:
        head += " " + c("33", "fast")

    cw = d.get("context_window")
    if cw and cw.get("used_percentage") is not None:
        pct = num(cw.get("used_percentage"))
        size = num(cw.get("context_window_size"))
        cu = cw.get("current_usage")
        if cu:
            used = (num(cu.get("input_tokens")) + num(cu.get("cache_creation_input_tokens"))
                    + num(cu.get("cache_read_input_tokens")))
        else:
            used = size * pct / 100
        ctx = "ctx " + bar(pct, ctx_w) + c(pct_color(pct), f"{pct:.0f}%")
        if size > 0:
            ctx += c("90", f" {tok(used)}/{tok(size)}")
    else:
        ctx = c("90", "ctx --")

    rl = d.get("rate_limits") or {}
    parts = []
    if rl.get("five_hour"):
        parts.append(limit("5h", rl["five_hour"], lim_w))
    if rl.get("seven_day"):
        parts.append(limit("7d", rl["seven_day"], lim_w))
    if rl.get("spend_limit"):
        sp = rl["spend_limit"]
        parts.append("spend " + c(pct_color(num(sp.get("used_percentage"))),
                                  f"${num(sp.get('used_usd')):.2f}/${num(sp.get('limit_usd')):.0f}"))
    if parts:
        usage = c("90", f" {DOT} ").join(parts)
    elif num(cost.get("total_cost_usd")) > 0:
        usage = c("90", f"session ${num(cost.get('total_cost_usd')):.2f}")
    else:
        usage = c("90", "usage --")

    line2 = head + sep + ctx + sep + usage
    write_out(sep.join(line1) + "\n" + line2 if line1 else line2)


if __name__ == "__main__":
    try:
        main()
    except Exception:
        write_out("Claude")
    sys.exit(0)
