# Install this repo's Claude Code config into %USERPROFILE%\.claude (native Windows, PowerShell 5.1+).
# Native Windows can't symlink without Developer Mode, so files are copied: re-run after every git pull.
# settings.json is the shared one with the status line switched to statusline.ps1.
$ErrorActionPreference = 'Stop'

$repo  = $PSScriptRoot
$dest  = Join-Path $env:USERPROFILE '.claude'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$utf8  = New-Object System.Text.UTF8Encoding($false)   # no BOM
New-Item -ItemType Directory -Force $dest | Out-Null

function Install-Text([string]$name, [string]$text) {
    $target = Join-Path $dest $name
    if (Test-Path -LiteralPath $target) {
        $old = [IO.File]::ReadAllText($target)
        if ($old -eq $text) { Write-Output "ok      $name"; return }
        Copy-Item -LiteralPath $target "$target.bak-$stamp"
        Write-Output "updated $name (old copy: $name.bak-$stamp)"
    } else {
        Write-Output "added   $name"
    }
    [IO.File]::WriteAllText($target, $text, $utf8)
}

foreach ($f in 'CLAUDE.md', 'statusline.ps1', 'keybindings.json') {
    $src = Join-Path $repo $f
    if (Test-Path -LiteralPath $src) { Install-Text $f ([IO.File]::ReadAllText($src)) }
}

$settings = [IO.File]::ReadAllText((Join-Path $repo 'settings.json')) | ConvertFrom-Json
$ps1 = (Join-Path $dest 'statusline.ps1') -replace '\\', '/'
$settings.statusLine.command = "powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $ps1"
Install-Text 'settings.json' (($settings | ConvertTo-Json -Depth 20) + "`n")

Write-Output 'Done. Restart Claude Code to pick up the changes.'
