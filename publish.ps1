# Атлас переезда -> GitHub Pages
# Совместим с Windows PowerShell 5.1 и PS 7+.
# Запускать через publish.cmd (двойной клик).

param([switch]$Diagnose)

# UTF-8 для русского вывода в cmd
try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    $OutputEncoding = [System.Text.Encoding]::UTF8
} catch {}

$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot

$log = Join-Path $PSScriptRoot "publish.log"
"=== $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ===" | Out-File $log -Encoding UTF8

function Say {
    param([string]$msg, [string]$level = "INFO")
    $line = "[$level] $msg"
    Write-Host $line
    $line | Out-File $log -Append -Encoding UTF8
}

function Run {
    param([string]$cmd)
    Say "> $cmd" "RUN"
    $out = (& cmd /c "$cmd 2>&1") | Out-String
    $ok = ($LASTEXITCODE -eq 0)
    $out | Out-File $log -Append -Encoding UTF8
    if ($out.Trim()) { Write-Host $out }
    if ($ok) { $tag = "OK" } else { $tag = "FAIL" }
    Say "  exit=$LASTEXITCODE $tag" $tag
    return $ok
}

$REPO  = "atlas-relocation"
$OWNER = "kivych"

Say "cwd: $PSScriptRoot"
Say "PS version: $($PSVersionTable.PSVersion)"

# 1. Окружение
Say ""
Say "=== 1. Проверка окружения ==="

$gitExe = (Get-Command git -ErrorAction SilentlyContinue).Source
$ghExe  = (Get-Command gh  -ErrorAction SilentlyContinue).Source

if ($gitExe) { Say "git: $gitExe" } else { Say "git: НЕ НАЙДЕН" "ERR" }
if ($ghExe)  { Say "gh:  $ghExe"  } else { Say "gh:  НЕ НАЙДЕН" "ERR" }

if (-not $gitExe) {
    Say "Установи git: winget install Git.Git  — потом перезапусти PowerShell." "ERR"
}
if (-not $ghExe) {
    Say "Установи gh:  winget install GitHub.cli — потом 'gh auth login' и перезапусти." "ERR"
}

if ($gitExe) { Run "git --version" | Out-Null }
if ($ghExe)  {
    Run "gh --version" | Out-Null
    Say ""
    Say "--- gh auth status ---"
    Run "gh auth status" | Out-Null
}

if (-not $gitExe -or -not $ghExe) {
    Say ""
    Say "Поправь то, что отмечено ERR выше, и запусти снова." "STOP"
    Say "Лог: $log"
    Read-Host "`nНажми Enter чтобы закрыть"
    exit 1
}

if ($Diagnose) {
    Say ""
    Say "--- -Diagnose: проверка окружения завершена, публикации не было ---"
    Read-Host "`nНажми Enter чтобы закрыть"
    exit 0
}

# 2. Репозиторий
Say ""
Say "=== 2. Репозиторий $OWNER/$REPO ==="
$repoExists = Run "gh repo view $OWNER/$REPO"
if (-not $repoExists) {
    Say "Репозитория нет, создаю публичный..."
    $cmd = 'gh repo create ' + $OWNER + '/' + $REPO +
           ' --public --description "Атлас переезда — 85 стран, 19 критериев"' +
           ' --disable-issues --disable-wiki'
    $created = Run $cmd
    if (-not $created) {
        Say "Не удалось создать репозиторий — смотри лог. Можно создать руками: github.com/new → $REPO → Public → Create." "ERR"
        Read-Host "`nНажми Enter чтобы закрыть"
        exit 1
    }
} else {
    Say "Репозиторий уже есть."
}

# 3. Git локально
Say ""
Say "=== 3. Git локально ==="
if (-not (Test-Path ".git")) {
    Run "git init -b main" | Out-Null
    Run 'git config user.email "44975006+kivych@users.noreply.github.com"' | Out-Null
    Run 'git config user.name "Ilya Kerbatov"' | Out-Null
}

Run "git add -A" | Out-Null
Run 'git commit -m "Atlas переезда v1.85 + сверка данных"' | Out-Null

# 4. Push
Say ""
Say "=== 4. Push ==="
$remotes = & git remote 2>$null
$hasOrigin = $false
if ($remotes) { $hasOrigin = ($remotes -split "`n") -contains "origin" }
if (-not $hasOrigin) {
    Run "git remote add origin https://github.com/$OWNER/$REPO.git" | Out-Null
}

# Если ещё не настроен git credential helper от gh — настроим
Run "gh auth setup-git" | Out-Null

$pushed = Run "git push -u origin main"
if (-not $pushed) {
    Say "Push не прошёл — смотри вывод выше. Самая частая причина: не настроен git credential helper. Запусти 'gh auth setup-git' и попробуй снова." "ERR"
    Read-Host "`nНажми Enter чтобы закрыть"
    exit 1
}

# 5. Pages
Say ""
Say "=== 5. GitHub Pages ==="
$body = '{"source":{"branch":"main","path":"/"}}'
$body | Out-File -Encoding UTF8 -NoNewline (Join-Path $PSScriptRoot "_pages_body.json")
$pagesOk = Run "gh api -X POST repos/$OWNER/$REPO/pages --input `"$PSScriptRoot\_pages_body.json`""
if (-not $pagesOk) {
    Say "Если ответ был '409 Conflict' или 'already exists' — Pages уже включён, это нормально." "INFO"
    Say "Если нет — включи руками: Settings → Pages → Source: Deploy from a branch → main / (root) → Save." "INFO"
}

$url = "https://$OWNER.github.io/$REPO/"
Say ""
Say "================================================"
Say "=== ГОТОВО ==="
Say "================================================"
Say "Ссылка (поднимется за 1-2 минуты после первого запуска):"
Say "  $url"
Say ""
Say "Полный лог: $log"

try { Start-Process $url } catch { Say "Не смог открыть браузер — открой ссылку вручную." }

Read-Host "`nНажми Enter чтобы закрыть"
