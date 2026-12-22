# CI smoke test: olaf-init'i (Windows) geçici klasörlerde greenfield, brownfield, güncelleme ve
# --ide all senaryolarında çalıştırır ve tek klasör (.olaf/) düzenini doğrular.
#   -Runner cmd         -> scripts\olaf-init.cmd (pwsh varsa onu kullanır)
#   -Runner powershell  -> Windows PowerShell 5.1 ile scripts\olaf-init.ps1
#   -Runner pwsh        -> PowerShell 7 ile scripts\olaf-init.ps1
param([ValidateSet('cmd', 'powershell', 'pwsh')][string]$Runner = 'pwsh')

$ErrorActionPreference = 'Stop'
$repoDir = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$env:AI_OLAF_TEAM_DIR = $repoDir
$expectedAgents = @(Get-Content (Join-Path $repoDir 'core/agents.tsv') | Where-Object { $_ -and -not $_.StartsWith('#') }).Count
$script:fails = 0

function Fail($msg) { Write-Host "::error::[$Runner] $msg"; $script:fails++ }
function Must-Exist($dir, $rel, $label) {
    if (-not (Test-Path -LiteralPath (Join-Path $dir $rel))) { Fail "${label}: '$rel' oluşturulmadı" }
}
function Must-Not-Exist($dir, $rel, $label) {
    if (Test-Path -LiteralPath (Join-Path $dir $rel)) { Fail "${label}: '$rel' oluşmamalıydı" }
}

function New-Repo($name) {
    $dir = Join-Path ([System.IO.Path]::GetTempPath()) ("olaf-ci-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $dir = Join-Path $dir $name
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    git -C $dir init -q
    return $dir
}

function Run-Script($dir, $name, [string[]]$extra) {
    Push-Location $dir
    try {
        switch ($Runner) {
            'cmd'        { & cmd.exe /c (Join-Path $repoDir "scripts\$name.cmd") @extra }
            'powershell' { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoDir "scripts\$name.ps1") @extra }
            'pwsh'       { & pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoDir "scripts/$name.ps1") @extra }
        }
        if ($LASTEXITCODE -ne 0) { Fail "$name hata kodu $LASTEXITCODE ile çıktı ($dir)" }
    } finally { Pop-Location }
}
function Run-Init($dir, [string[]]$extra) {
    # olaf-init.cmd yalnızca init için var; diğer komutlar her koşucuda .ps1 ile çalışır
    Run-Script $dir 'olaf-init' $extra
}

function Check-Common($dir, $label) {
    $paths = @('.olaf/OLAF.md', '.olaf/agents.tsv', '.olaf/config', '.olaf/version', '.olaf/manifest.sha256', '.olaf/.gitignore',
        '.olaf/memory/project-brain.md', '.olaf/memory/active-sprint.md',
        '.olaf/scripts/olaf-worktree.ps1', '.olaf/scripts/olaf-query-memory.ps1', '.olaf/scripts/olaf-status.ps1',
        '.olaf/workflows/pm.md', '.olaf/rules/git-isolation.md',
        'AGENTS.md', '.git/hooks/pre-commit', '.git/hooks/post-commit')
    foreach ($p in $paths) { Must-Exist $dir $p $label }
    foreach ($p in @('GEMINI.md', 'CLAUDE.md', '.cursorrules', '.clinerules', '.idx', '.gemini', '.github', '.agent', '.agents', '.vscode', '.claude', '.gitignore')) {
        Must-Not-Exist $dir $p $label
    }
    $n = @(Get-ChildItem (Join-Path $dir '.olaf/base-agents') -Filter *-agent.md -File -ErrorAction SilentlyContinue).Count
    if ($n -ne $expectedAgents) { Fail "${label}: base-agents sayısı $n (beklenen $expectedAgents)" }
    $n = @(Get-ChildItem (Join-Path $dir '.olaf/learned-skills') -Filter *-skills.md -ErrorAction SilentlyContinue).Count
    if ($n -ne $expectedAgents) { Fail "${label}: learned-skills sayısı $n (beklenen $expectedAgents)" }
    $hook = Join-Path $dir '.git/hooks/pre-commit'
    if ((Test-Path $hook) -and -not (Select-String -Path $hook -Pattern 'AI OLAF TEAM PRE-COMMIT GUARD' -Quiet)) { Fail "${label}: pre-commit guard yok" }
    if (Select-String -Path (Join-Path $dir '.olaf/OLAF.md') -Pattern '{{AGENT_LIST}}' -SimpleMatch -Quiet) { Fail "${label}: OLAF.md ajan listesi doldurulmadı" }
    $leftover = Get-ChildItem (Join-Path $dir '.olaf/learned-skills'), (Join-Path $dir '.olaf/memory') -File -ErrorAction SilentlyContinue |
        Select-String -Pattern '{{AGENT_NAME}}|{{PROJECT_NAME}}' -List
    if ($leftover) { Fail "${label}: doldurulmamış şablon yer tutucusu kaldı: $($leftover[0].Path)" }
    $st = git -C $dir status --porcelain --untracked-files=all
    if ($st) { Fail "${label}: Olaf dosyaları git status'ta görünüyor: $st" }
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
git -C $b add package.json; git -C $b -c user.name=CI -c user.email=ci@example.com commit -qm init
Run-Init $b
Check-Common $b 'brownfield'
if (-not (Test-Path (Join-Path $b '.olaf/memory/TRAINING_REQUIRED.flag'))) { Fail 'brownfield: TRAINING_REQUIRED.flag oluşmadı' }
if (-not (Select-String -Path (Join-Path $b '.olaf/memory/project-brain.md') -Pattern 'React' -Quiet -ErrorAction SilentlyContinue)) { Fail "brownfield: React tespiti project-brain.md'de yok" }

Write-Host "▶ [$Runner] Güncelleme (ikinci çalıştırma)"
Add-Content -Path (Join-Path $b '.olaf/learned-skills/backend-skills.md') -Value 'PROJEYE-OZEL-NOT'
Run-Init $b
if (-not (Select-String -Path (Join-Path $b '.olaf/learned-skills/backend-skills.md') -Pattern 'PROJEYE-OZEL-NOT' -Quiet)) { Fail 'güncelleme: learned-skills korunmadı' }
$n = @(Select-String -Path (Join-Path $b '.git/hooks/pre-commit') -Pattern '>>> AI OLAF TEAM PRE-COMMIT GUARD' -SimpleMatch).Count
if ($n -ne 1) { Fail "güncelleme: pre-commit guard $n kez eklendi (beklenen 1)" }
$n = @(Select-String -Path (Join-Path $b '.git/info/exclude') -Pattern '>>> AI OLAF TEAM - LOCAL ISOLATION' -SimpleMatch).Count
if ($n -ne 1) { Fail "güncelleme: exclude bloğu $n kez eklendi (beklenen 1)" }
Check-Common $b 'güncelleme'

Write-Host "▶ [$Runner] Profil, model katmanı ve Claude Code alt ajanları"
$p = New-Repo 'profile-demo'
Run-Init $p @('--profile', 'minimal', '--ide', 'agents,claude,skills')
$n = @(Get-ChildItem (Join-Path $p '.olaf/base-agents') -Filter *-agent.md -File).Count
if ($n -ne 5) { Fail "profil: minimal profilde $n ajan kuruldu (beklenen 5)" }
$docsAgent = Join-Path $p '.claude/agents/olaf-docs.md'
if (-not (Test-Path $docsAgent) -or -not (Select-String -Path $docsAgent -Pattern '^model: haiku$' -Quiet)) { Fail 'profil: olaf-docs alt ajanı model: haiku değil' }
Must-Exist $p '.claude/skills/pm/SKILL.md' 'profil'
Must-Exist $p '.agents/skills/olaf-train/SKILL.md' 'profil'
$st = git -C $p status --porcelain --untracked-files=all
if ($st) { Fail "profil: köprüler git status'ta görünüyor: $st" }

Write-Host "▶ [$Runner] Build gizleme"
$d = New-Repo 'docker-demo'
[System.IO.File]::WriteAllText((Join-Path $d 'Dockerfile'), "FROM scratch`nCOPY . .`n")
git -C $d add -A; git -C $d -c user.name=CI -c user.email=ci@example.com commit -qm init
Run-Init $d
Check-Common $d 'build (.dockerignore yok)'
if (-not (Select-String -Path (Join-Path $d '.dockerignore') -Pattern '^/\.olaf$' -Quiet -ErrorAction SilentlyContinue)) { Fail 'build: .dockerignore oluşmadı' }
$t = New-Repo 'docker-tracked'
[System.IO.File]::WriteAllText((Join-Path $t 'Dockerfile'), "FROM scratch`nCOPY . .`n")
[System.IO.File]::WriteAllText((Join-Path $t '.dockerignore'), "node_modules`r`n.git`r`n")
git -C $t add -A; git -C $t -c user.name=CI -c user.email=ci@example.com commit -qm init
$blob = git -C $t rev-parse HEAD:.dockerignore
Run-Init $t
Check-Common $t 'build (izlenen .dockerignore)'
if (-not (Select-String -Path (Join-Path $t '.dockerignore') -Pattern '^/\.olaf$' -Quiet)) { Fail 'build: izlenen .dockerignore dosyasına blok eklenmedi' }
git -C $t add -A
if ((git -C $t rev-parse :.dockerignore) -ne $blob) { Fail 'build: Olaf bloğu git index''ine girdi' }

Write-Host "▶ [$Runner] olaf-status"
Push-Location $b
try {
    $out = if ($Runner -eq 'powershell') {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoDir 'scripts\olaf-status.ps1') 2>&1 | Out-String
    } else {
        & pwsh -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoDir 'scripts/olaf-status.ps1') 2>&1 | Out-String
    }
} finally { Pop-Location }
$ver = (Get-Content (Join-Path $repoDir 'VERSION') -Raw).Trim()
if ($out -notmatch [regex]::Escape("Sürüm        : $ver")) { Write-Host $out; Fail 'olaf-status sürümü göstermiyor' }

if ($script:fails -gt 0) { Write-Host "❌ [$Runner] $script:fails kontrol başarısız"; exit 1 }
Write-Host "✅ [$Runner] olaf-init smoke testi geçti"
