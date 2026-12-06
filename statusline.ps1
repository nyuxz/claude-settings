# Claude Code status line (Windows PowerShell 5.1), two lines:
#   axivalo (main) │ cache 42m │ +156 −23 │ 1h12m
#   Opus 5.5 · xhigh │ ctx ███░░░░░░░ 31% 62k/200k │ 5h ████░░ 64% ↻2h14m · 7d █████░ 88% ↻3d4h
# Non-ASCII glyphs are built from char codes so the file works without a BOM.

$ErrorActionPreference = 'SilentlyContinue'

$E     = [char]27
$FULL  = [string][char]0x2588   # █
$EMPT  = [string][char]0x2591   # ░
$VBAR  = [string][char]0x2502   # │
$DOT   = [string][char]0x00B7   # ·
$RST   = [string][char]0x21BB   # ↻
$MINUS = [string][char]0x2212   # −

function C([string]$code, [string]$text) { "$E[${code}m$text$E[0m" }

function PctColor([double]$p) {
    if ($p -ge 80) { '31' } elseif ($p -ge 50) { '33' } else { '32' }   # red / yellow / green
}

function Bar([double]$p, [int]$w) {
    if ($w -le 0) { return '' }
    $p = [Math]::Max(0, [Math]::Min(100, $p))
    $n = [int][Math]::Round($p / 100 * $w)
    (C (PctColor $p) ($FULL * $n)) + (C '90' ($EMPT * ($w - $n))) + ' '
}

function Tok([double]$n) {
    if ($n -ge 1e6) { '{0:0.#}M' -f ($n / 1e6) }
    elseif ($n -ge 1e3) { '{0:0}k' -f ($n / 1e3) }
    else { '{0:0}' -f $n }
}

function Now { [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

# Time until an epoch-seconds timestamp: 3d4h / 2h14m / 7m
function Left($epoch) {
    if (-not $epoch) { return '' }
    $secs = [int64]$epoch - (Now)
    if ($secs -le 0) { return 'now' }
    $ts = [TimeSpan]::FromSeconds($secs)
    if ($ts.TotalDays -ge 1)      { '{0}d{1}h'    -f [int][Math]::Floor($ts.TotalDays),  $ts.Hours }
    elseif ($ts.TotalHours -ge 1) { '{0}h{1:00}m' -f [int][Math]::Floor($ts.TotalHours), $ts.Minutes }
    else                          { '{0}m'        -f [Math]::Max(1, $ts.Minutes) }
}

# Elapsed milliseconds: <1m / 42m / 1h12m
function Dur([double]$ms) {
    $m = [int][Math]::Floor($ms / 60000)
    if ($m -lt 1) { '<1m' } elseif ($m -lt 60) { "${m}m" } else { '{0}h{1:00}m' -f [int][Math]::Floor($m / 60), ($m % 60) }
}

function Limit([string]$label, $win, [int]$w) {
    $p = [double]$win.used_percentage
    $s = "$label " + (Bar $p $w) + (C (PctColor $p) ('{0:0}%' -f $p))
    $l = Left $win.resets_at
    if ($l) { $s += (C '90' " $RST$l") }
    $s
}

# Current branch read straight from .git (git.exe is not required).
function Get-Branch([string]$dir) {
    $gitDir = $null
    while ($dir) {
        $g = Join-Path $dir '.git'
        if (Test-Path -LiteralPath $g -PathType Container) { $gitDir = $g; break }
        if (Test-Path -LiteralPath $g -PathType Leaf) {     # worktree / submodule: ".git" file
            $first = Get-Content -LiteralPath $g -TotalCount 1
            if ($first -match '^gitdir:\s*(.+)$') {
                $gitDir = $Matches[1].Trim()
                if (-not [IO.Path]::IsPathRooted($gitDir)) { $gitDir = Join-Path $dir $gitDir }
            }
            break
        }
        $parent = [IO.Path]::GetDirectoryName($dir)
        if (-not $parent -or $parent -eq $dir) { break }
        $dir = $parent
    }
    if (-not $gitDir) { return '' }
    $head = Get-Content -LiteralPath (Join-Path $gitDir 'HEAD') -TotalCount 1
    if ($head -match '^ref:\s*refs/heads/(.+)$') { return $Matches[1].Trim() }
    if ($head -match '^[0-9a-f]{7,}') { return $head.Substring(0, 7) }
    ''
}

function Write-Out([string]$text) {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($text + "`n")
    $out = [Console]::OpenStandardOutput()
    $out.Write($bytes, 0, $bytes.Length)
    $out.Flush()
}

try {
    # Read stdin as raw UTF-8 bytes to avoid code-page problems.
    $ms = New-Object System.IO.MemoryStream
    [Console]::OpenStandardInput().CopyTo($ms)
    $d = [System.Text.Encoding]::UTF8.GetString($ms.ToArray()) | ConvertFrom-Json

    $sep = C '90' " $VBAR "

    # Narrow terminal: drop the bars.
    $cols = 0; [void][int]::TryParse("$env:COLUMNS", [ref]$cols)
    $compact = ($cols -gt 0 -and $cols -lt 100)
    $ctxW = if ($compact) { 0 } else { 10 }
    $limW = if ($compact) { 0 } else { 6 }

    # ===================== Line 1: where you are / this session =====================
    $line1 = @()

    # Project folder + branch
    $cwd = "$($d.workspace.current_dir)"
    if (-not $cwd) { $cwd = "$($d.cwd)" }
    if ($cwd) {
        $folder = Split-Path $cwd -Leaf
        if (-not $folder) { $folder = $cwd }
        $proj = C '1;34' $folder
        $branch = Get-Branch $cwd
        if ($branch) { $proj += ' ' + (C '35' "($branch)") }
        $line1 += $proj
    }

    # Prompt cache: dim while warm, yellow in the last 5 minutes, red once cold
    $pc = $d.prompt_cache
    if ($pc -and $pc.caching_observed -ne $false) {
        if ($pc.warm -eq $true) {
            if ($pc.expires_at) {
                $secs = [int64]$pc.expires_at - (Now)
                if ($secs -le 0)       { $line1 += C '31' 'cache cold' }
                elseif ($secs -le 300) { $line1 += C '33' ('cache ' + (Left $pc.expires_at)) }
                else                   { $line1 += C '90' ('cache ' + (Left $pc.expires_at)) }
            } else {
                $line1 += C '90' 'cache warm'
            }
        } else {
            $line1 += C '31' 'cache cold'
        }
    }

    # Lines changed this session
    $add = [int]$d.cost.total_lines_added
    $rem = [int]$d.cost.total_lines_removed
    if ($add -eq 0 -and $rem -eq 0) { $line1 += C '90' ("+0 " + $MINUS + "0") }
    else { $line1 += (C '32' "+$add") + ' ' + (C '31' "$MINUS$rem") }

    # Session length
    if ($null -ne $d.cost.total_duration_ms) { $line1 += C '90' (Dur ([double]$d.cost.total_duration_ms)) }

    # ===================== Line 2: model / context / plan usage =====================
    $id   = "$($d.model.id)"
    $name = "$($d.model.display_name)"
    if ($name -notmatch '\d' -and $id -match 'claude-([a-z]+)-(\d+)(?:-(\d{1,2}))?(?=$|-|\[)') {
        $name = (Get-Culture).TextInfo.ToTitleCase($Matches[1]) + ' ' + $Matches[2]
        if ($Matches[3]) { $name += '.' + $Matches[3] }
    }
    if (-not $name) { $name = if ($id) { $id } else { 'Claude' } }
    $head = C '1;36' $name

    $eff = "$($d.effort.level)"
    if ($eff) {
        $effColor = switch ($eff) { 'low' { '90' } 'medium' { '37' } 'high' { '34' } 'xhigh' { '35' } 'max' { '1;35' } default { '37' } }
        $head += (C '90' " $DOT ") + (C $effColor $eff)
    }
    if ($d.fast_mode -eq $true) { $head += ' ' + (C '33' 'fast') }

    $cw = $d.context_window
    if ($null -ne $cw -and $null -ne $cw.used_percentage) {
        $pct  = [double]$cw.used_percentage
        $size = [double]$cw.context_window_size
        $cu   = $cw.current_usage
        $used = if ($cu) { [double]$cu.input_tokens + [double]$cu.cache_creation_input_tokens + [double]$cu.cache_read_input_tokens } else { $size * $pct / 100 }
        $ctx  = 'ctx ' + (Bar $pct $ctxW) + (C (PctColor $pct) ('{0:0}%' -f $pct))
        if ($size -gt 0) { $ctx += (C '90' (' {0}/{1}' -f (Tok $used), (Tok $size))) }
    } else {
        $ctx = C '90' 'ctx --'
    }

    $rl = $d.rate_limits
    $parts = @()
    if ($rl.five_hour)   { $parts += Limit '5h' $rl.five_hour $limW }
    if ($rl.seven_day)   { $parts += Limit '7d' $rl.seven_day $limW }
    if ($rl.spend_limit) {
        $sp = $rl.spend_limit
        $parts += 'spend ' + (C (PctColor ([double]$sp.used_percentage)) ('${0:0.00}/${1:0}' -f [double]$sp.used_usd, [double]$sp.limit_usd))
    }
    if ($parts.Count -gt 0) {
        $usage = $parts -join (C '90' " $DOT ")
    } elseif ([double]$d.cost.total_cost_usd -gt 0) {
        $usage = C '90' ('session ${0:0.00}' -f [double]$d.cost.total_cost_usd)
    } else {
        $usage = C '90' 'usage --'
    }

    $line2 = $head + $sep + $ctx + $sep + $usage

    if ($line1.Count -gt 0) { Write-Out (($line1 -join $sep) + "`n" + $line2) }
    else { Write-Out $line2 }
} catch {
    Write-Out 'Claude'
}
exit 0
