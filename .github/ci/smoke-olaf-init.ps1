# CI smoke test: olaf-init'i (Windows) geçici bir klasörde greenfield + brownfield + güncelleme
# senaryolarında çalıştırır ve beklenen dosyaları doğrular.
#   -Runner cmd         -> scripts\olaf-init.cmd (pwsh varsa onu kullanır)
#   -Runner powershell  -> Windows PowerShell 5.1 ile scripts\olaf-init.ps1
#   -Runner pwsh        -> PowerShell 7 ile scripts\olaf-init.ps1
param([ValidateSet('cmd', 'powershell', 'pwsh')][string]$Runner = 'pwsh')

$ErrorActionPreference = 'Stop'
$repoDir = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$env:AI_OLAF_TEAM_DIR = $repoDir
$expectedAgents = (Get-ChildItem (Join-Path $repoDir 'base-agents') -Filter *.md).Count
$script:fails = 0

function Fail($msg) { Write-Host "::error::[$Runner] $msg"; $script:fails++ }
function Must-Exist($dir, $rel, $label) {
    if (-not (Test-Path -LiteralPath (Join-Path $dir $rel))) { Fail "${label}: '$rel' oluşturulmadı" }
}

function New-Repo($name) {
    $dir = Join-Path ([System.IO.Path]::GetTempPath()) ("olaf-ci-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $dir = Join-Path $dir $name
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    git -C $dir init -q
    return $dir
}

function Run-Init($dir) {
    Push-Location $dir
    try {
        switch ($Runner) {
            'cmd'        { & cmd.exe /c (Join-Path $repoDir 'scripts\olaf-init.cmd') }
            'powershell' { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoDir 'scripts\olaf-init.ps1') }
            'pwsh'       { & pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoDir 'scripts/olaf-init.ps1') }
        }
        if ($LASTEXITCODE -ne 0) { Fail "olaf-init hata kodu $LASTEXITCODE ile çıktı ($dir)" }
    } finally { Pop-Location }
}

function Check-Common($dir, $label) {
    $paths = @('.olaf/memory/project-brain.md', '.olaf/memory/active-sprint.md',
        '.olaf/scripts/olaf-worktree.ps1', '.olaf/scripts/olaf-query-memory.ps1',
        '.agent/workflows/pm.md', '.agent/workflows/olaf-train.md',
        'AGENTS.md', 'GEMINI.md', '.cursorrules', '.clinerules', '.idx/airules.md',
        '.gemini/styleguide.md', '.github/copilot-instructions.md',
        '.vscode/tasks.json', '.gitignore', '.git/hooks/pre-commit', '.git/hooks/post-commit')
    foreach ($p in $paths) { Must-Exist $dir $p $label }
    $n = @(Get-ChildItem (Join-Path $dir '.olaf/base-agents') -Filter *.md -ErrorAction SilentlyContinue).Count
    if ($n -ne $expectedAgents) { Fail "${label}: base-agents sayısı $n (beklenen $expectedAgents)" }
    $n = @(Get-ChildItem (Join-Path $dir '.olaf/learned-skills') -Filter *-skills.md -ErrorAction SilentlyContinue).Count
    if ($n -ne $expectedAgents) { Fail "${label}: learned-skills sayısı $n (beklenen $expectedAgents)" }
    $gi = Join-Path $dir '.gitignore'
    if ((Test-Path $gi) -and -not (Select-String -Path $gi -Pattern 'AI OLAF TEAM' -Quiet)) { Fail "${label}: .gitignore izolasyon bloğu yok" }
    $hook = Join-Path $dir '.git/hooks/pre-commit'
    if ((Test-Path $hook) -and -not (Select-String -Path $hook -Pattern 'AI OLAF TEAM PRE-COMMIT GUARD' -Quiet)) { Fail "${label}: pre-commit guard yok" }
    $leftover = Get-ChildItem (Join-Path $dir '.olaf/learned-skills'), (Join-Path $dir '.olaf/memory') -File -ErrorAction SilentlyContinue |
        Select-String -Pattern '{{AGENT_NAME}}|{{PROJECT_NAME}}' -SimpleMatch:$false -List
    if ($leftover) { Fail "${label}: doldurulmamış şablon yer tutucusu kaldı: $($leftover[0].Path)" }
}

Write-Host "▶ [$Runner] Greenfield"
$g = New-Repo 'greenfield-demo'
Run-Init $g
Check-Common $g 'greenfield'
if (Test-Path (Join-Path $g '.olaf/memory/TRAINING_REQUIRED.flag')) { Fail 'greenfield: TRAINING_REQUIRED.flag olmamalı' }
if (-not (Select-String -Path (Join-Path $g '.olaf/memory/project-brain.md') -Pattern 'greenfield-demo' -Quiet -ErrorAction SilentlyContinue)) { Fail "greenfield: proje adı project-brain.md'ye yazılmadı" }

Write-Host "▶ [$Runner] Brownfield"
$b = New-Repo 'brownfield-demo'
Set-Content -Path (Join-Path $b 'package.json') -Value '{"name":"demo","dependencies":{"react":"18.0.0"}}'
Run-Init $b
Check-Common $b 'brownfield'
if (-not (Test-Path (Join-Path $b '.olaf/memory/TRAINING_REQUIRED.flag'))) { Fail 'brownfield: TRAINING_REQUIRED.flag oluşmadı' }
if (-not (Select-String -Path (Join-Path $b '.olaf/memory/project-brain.md') -Pattern 'React' -Quiet -ErrorAction SilentlyContinue)) { Fail "brownfield: React tespiti project-brain.md'de yok" }

Write-Host "▶ [$Runner] Güncelleme (ikinci çalıştırma)"
Add-Content -Path (Join-Path $b '.olaf/learned-skills/backend-skills.md') -Value 'PROJEYE-OZEL-NOT'
Run-Init $b
if (-not (Select-String -Path (Join-Path $b '.olaf/learned-skills/backend-skills.md') -Pattern 'PROJEYE-OZEL-NOT' -Quiet)) { Fail 'güncelleme: learned-skills korunmadı' }
$n = @(Select-String -Path (Join-Path $b '.gitignore') -Pattern '>>> AI OLAF TEAM - LOCAL WORKSPACE' -SimpleMatch).Count
if ($n -ne 1) { Fail "güncelleme: .gitignore bloğu $n kez eklendi (beklenen 1)" }
$n = @(Select-String -Path (Join-Path $b '.git/hooks/pre-commit') -Pattern '>>> AI OLAF TEAM PRE-COMMIT GUARD' -SimpleMatch).Count
if ($n -ne 1) { Fail "güncelleme: pre-commit guard $n kez eklendi (beklenen 1)" }

if ($script:fails -gt 0) { Write-Host "❌ [$Runner] $script:fails kontrol başarısız"; exit 1 }
Write-Host "✅ [$Runner] olaf-init smoke testi geçti"
