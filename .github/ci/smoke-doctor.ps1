# CI smoke test (Windows PowerShell 5.1): olaf-doctor kurulumu bozulmuş bir projede
# sorunları bulup --fix ile onarıyor mu? Linux'taki ayrıntılı test: scripts/olaf-doctor-test.sh
#   -Exe powershell  -> Windows PowerShell 5.1 (varsayılan)
#   -Exe pwsh        -> PowerShell 7
param([ValidateSet('powershell', 'pwsh')][string]$Exe = 'powershell')

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
$repoDir = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$env:AI_OLAF_TEAM_DIR = $repoDir
$utf8 = New-Object System.Text.UTF8Encoding($false)
$script:fails = 0
function Fail($msg) { Write-Host "::error::[$Exe] $msg"; $script:fails++ }
function Ok($msg) { Write-Host "  ok  $msg" }
function Check($label, [bool]$cond) { if ($cond) { Ok $label } else { Fail $label } }
function Run([string]$name, [string[]]$a) {
    # PS 5.1: Stop modunda alt sürecin stderr satırı betiği durdurur
    $ErrorActionPreference = 'Continue'
    $out = & $Exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoDir "scripts\$name.ps1") @a 2>&1 | Out-String
    return @{ out = $out; rc = $LASTEXITCODE }
}

$proj = Join-Path ([System.IO.Path]::GetTempPath()) ("olaf-doc-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $proj | Out-Null
Push-Location $proj
$ErrorActionPreference = 'Continue'
git init -q 2>&1 | Out-Null
$ErrorActionPreference = 'Stop'

Write-Host "== kurulum =="
$r = Run 'olaf-init' @('--ide', 'agents,claude')
Check "olaf-init (rc=$($r.rc))" ($r.rc -eq 0)
$r = Run 'olaf-doctor' @()
Check "sağlam kurulumda hata yok (rc=$($r.rc))" ($r.rc -eq 0)
if ($r.rc -ne 0) { Write-Host $r.out }

Write-Host "== bozuk kurulum =="
Remove-Item -Force '.olaf\workflows\pm.md', 'AGENTS.md', '.olaf\memory\active-sprint.md'
[System.IO.File]::WriteAllText((Join-Path $proj '.olaf\config'), "ide=agents,claude,cursr`nprofile=webb`nagents=pm,backend,qaa`nmodel.backnd=large`nbudget.warn=150`n", $utf8)
$lock = New-Item -ItemType Directory -Force -Path '.olaf\memory\.board.lock'
$lock.LastWriteTime = (Get-Date).AddHours(-1)
[System.IO.File]::WriteAllText((Join-Path $proj '.olaf\x.olaf-tmp'), "", $utf8)
$r = Run 'olaf-doctor' @()
Check "hata kodu 1 (rc=$($r.rc))" ($r.rc -eq 1)
foreach ($m in @("bilinmeyen ide değeri 'cursr'", "bilinmeyen profil 'webb'", "bilinmeyen ajan 'qaa'", "'model.backnd' bilinmeyen ajan",
                 "budget.warn 1-100", "1 Olaf dosyası eksik: workflows/pm.md", "IDE köprüsü bozuk: AGENTS.md (yok)",
                 "Hafıza dosyası eksik: memory/active-sprint.md", "kilidi 10 dakikadan eski", "geçici dosya: .olaf/x.olaf-tmp")) {
    Check "bulundu: $m" ($r.out.Contains($m))
}

Write-Host "== onarım =="
$r = Run 'olaf-doctor' @('--fix')
Check "--fix sonrası hata yok (rc=$($r.rc))" ($r.rc -eq 0)
if ($r.rc -ne 0) { Write-Host $r.out }
Check "eksik dosyalar geri geldi" ((Test-Path '.olaf\workflows\pm.md') -and (Test-Path 'AGENTS.md') -and (Test-Path '.olaf\memory\active-sprint.md'))
$cfg = [System.IO.File]::ReadAllText((Join-Path $proj '.olaf\config'))
Check "config temizlendi" (-not ($cfg -match 'cursr|webb|qaa|backnd|budget\.warn') -and $cfg.Contains("agents=pm,backend"))
Check "config yedeklendi" (@(Get-ChildItem -Recurse '.olaf\custom\backup' -Filter config).Count -ge 1)
Check "kilit ve geçici dosya silindi" (-not (Test-Path '.olaf\memory\.board.lock') -and -not (Test-Path '.olaf\x.olaf-tmp'))
Pop-Location
Remove-Item -Recurse -Force $proj -ErrorAction SilentlyContinue

if ($script:fails -gt 0) { Write-Host "[$Exe] $($script:fails) kontrol başarısız"; exit 1 }
Write-Host "[$Exe] olaf-doctor smoke testi geçti"
