# ==============================================================================
# AI OLAF TEAM - Token ve Bağlam Raporu (olaf-token-report)
# ==============================================================================
# Projede her mesajda otomatik yüklenen dosyaları (sabit yük), ajan başına yükü
# ve hafıza dosyalarının boyut bütçesini ölçer.
# Token sayısı tahminidir: Türkçe Markdown için ~3,2 bayt = 1 token.
#
# Kullanım:  .olaf\scripts\olaf-token-report.ps1 [-Root <proje>] [-Strict]
#   -Strict : bütçe aşılırsa 1 ile çıkar (CI için)
# ==============================================================================
param(
    [string]$Root = "",
    [switch]$Strict
)
$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($Root)) {
    if ((Split-Path -Leaf (Split-Path -Parent $scriptDir)) -eq ".olaf") {
        $Root = (Resolve-Path (Join-Path $scriptDir "..\..")).Path
    } else {
        $Root = (Get-Location).Path
    }
}
if (-not (Test-Path (Join-Path $Root ".olaf"))) {
    Write-Host "HATA: $Root içinde .olaf\ bulunamadı. Proje kökünde çalıştırın veya -Root verin."
    exit 2
}
Set-Location $Root

$alwaysOnBudget = 2500
$agentBudget = 2500
$over = $false

function Get-Bytes([string]$path) {
    if (Test-Path -LiteralPath $path -PathType Leaf) { return [int64](Get-Item -LiteralPath $path).Length }
    return [int64]0
}
function Get-Tok([int64]$b) { return [int64][math]::Floor($b * 10 / 32) }

Write-Host "== Sabit yük (IDE'nin her mesajda otomatik okuduğu dosyalar) =="
$always = [int64]0
$maxNative = [int64]0
$bridges = @("AGENTS.md", ".olaf/OLAF.md", "GEMINI.md", "CLAUDE.md", ".cursorrules", ".clinerules", ".github/copilot-instructions.md", ".idx/airules.md", ".gemini/styleguide.md")
foreach ($f in $bridges) {
    if (-not (Test-Path -LiteralPath $f -PathType Leaf)) { continue }
    $b = Get-Bytes $f
    Write-Host ("  {0,-36} {1,6} bayt  ~{2,5} token" -f $f, $b, (Get-Tok $b))
    if ($f -eq "AGENTS.md" -or $f -eq ".olaf/OLAF.md") { $always += $b }
    elseif ($b -gt $maxNative) { $maxNative = $b }
}
$always += $maxNative
$ruleFiles = @()
foreach ($dir in @(".agents/rules", ".agent/rules")) { if (Test-Path $dir) { $ruleFiles += Get-ChildItem -Path $dir -Filter *.md -File } }
if (Test-Path ".cursor/rules") { $ruleFiles += Get-ChildItem -Path ".cursor/rules" -Filter *.mdc -File }
foreach ($rf in $ruleFiles) {
    if (Select-String -Path $rf.FullName -Pattern '^(trigger: *always_on|alwaysApply: *true)' -Quiet) {
        $always += $rf.Length
        Write-Host ("  {0,-36} {1,6} bayt  ~{2,5} token (always_on)" -f $rf.Name, $rf.Length, (Get-Tok $rf.Length))
    }
}
Write-Host ("  MESAJ BAŞINA TAHMİN                  {0,6} bayt  ~{1,5} token (bütçe {2})" -f $always, (Get-Tok $always), $alwaysOnBudget)
if ((Get-Tok $always) -gt $alwaysOnBudget) { Write-Host "  ⚠️  Sabit yük bütçeyi aşıyor."; $over = $true }

Write-Host ""
Write-Host "== Ajan çağrısı başına yük (çekirdek DNA + kendi skills) =="
if (Test-Path ".olaf/base-agents") {
    foreach ($a in (Get-ChildItem -Path ".olaf/base-agents" -Filter "*-agent.md" -File | Sort-Object Name)) {
        if ($a.Name -notmatch '^\d\d-(.+)-agent\.md$') { continue }
        $agent = $Matches[1]
        $b1 = $a.Length
        $b2 = Get-Bytes ".olaf/learned-skills/$agent-skills.md"
        $t = Get-Tok ($b1 + $b2)
        $flag = ""
        if ($t -gt $agentBudget) { $flag = "  ⚠️"; $over = $true }
        Write-Host ("  @{0,-10} DNA {1,6} + skills {2,6} bayt  ~{3,5} token{4}" -f $agent, $b1, $b2, $t, $flag)
    }
}

Write-Host ""
Write-Host "== Hafıza bütçesi (.olaf/rules/memory-hygiene.md) =="
function Test-Budget([string]$path, [int64]$limit) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $false }
    $b = Get-Bytes $path
    if ($b -gt $limit) {
        Write-Host ("  ⚠️  {0,-44} {1,6} / {2} bayt  -> /olaf-compact çalıştırın" -f $path, $b, $limit)
        return $true
    }
    Write-Host ("  ✓  {0,-44} {1,6} / {2} bayt" -f $path, $b, $limit)
    return $false
}
if (Test-Budget ".olaf/memory/project-brain.md" 6144) { $over = $true }
if (Test-Budget ".olaf/memory/active-sprint.md" 4096) { $over = $true }
if (Test-Budget ".olaf/memory/handover.md" 2500) { $over = $true }
if (Test-Path ".olaf/learned-skills") {
    foreach ($s in (Get-ChildItem -Path ".olaf/learned-skills" -Filter "*-skills.md" -File | Sort-Object Name)) {
        if (Test-Budget (".olaf/learned-skills/" + $s.Name) 4096) { $over = $true }
    }
}

Write-Host ""
if ($over) {
    Write-Host "Sonuç: bütçe aşımı var."
    if ($Strict) { exit 1 }
} else {
    Write-Host "Sonuç: tüm bütçeler içinde."
}
exit 0
