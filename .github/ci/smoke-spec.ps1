# CI smoke test (Windows PowerShell 5.1): olaf-spec ile bir spec'i baştan sona yürütür
# (onay sırası, kapı, görev bazlı okuma, doğrulama komutu cmd ile, amend, kapanış).
# Linux'taki ayrıntılı ve bash ile bayt bayt karşılaştırmalı test: scripts/olaf-spec-test.sh
#   -Exe powershell  -> Windows PowerShell 5.1 (varsayılan)
#   -Exe pwsh        -> PowerShell 7
param([ValidateSet('powershell', 'pwsh')][string]$Exe = 'powershell')

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
$repoDir = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$utf8 = New-Object System.Text.UTF8Encoding($false)
$script:fails = 0
function Fail($msg) { Write-Host "::error::[$Exe] $msg"; $script:fails++ }
function Ok($msg) { Write-Host "  ok  $msg" }
function Check($label, [bool]$cond) { if ($cond) { Ok $label } else { Fail $label } }
function Spec([string[]]$a) {
    $ErrorActionPreference = 'Continue'
    $out = & $Exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $proj '.olaf\scripts\olaf-spec.ps1') @a 2>&1 | Out-String
    return @{ out = $out; rc = $LASTEXITCODE }
}
function Put([string]$rel, [string[]]$lines) { [System.IO.File]::WriteAllText((Join-Path $proj $rel), (($lines -join "`n") + "`n"), $utf8) }

$base = Join-Path ([System.IO.Path]::GetTempPath()) ("olaf-spec-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$proj = Join-Path $base 'proje'
foreach ($d in @('.olaf\scripts', '.olaf\templates', '.olaf\memory')) { New-Item -ItemType Directory -Force -Path (Join-Path $proj $d) | Out-Null }
Copy-Item (Join-Path $repoDir 'scripts\olaf-spec.ps1'), (Join-Path $repoDir 'scripts\olaf-board.ps1') (Join-Path $proj '.olaf\scripts')
Copy-Item (Join-Path $repoDir 'templates\spec-*-template.md') (Join-Path $proj '.olaf\templates')
Put '.olaf\memory\active-sprint.md' @('# ACTIVE SPRINT - Test', '', '## KEY: task-board', '| Kulvar / Faz | Görev ID | Açıklama | Ajan | Bağımlılık | Mod | Durum | Çıktı |', '| :--- | :--- | :--- | :--- | :--- | :--- | :---: | :--- |', '', '## KEY: communication-notes', '- -')

Write-Host "== olaf-spec =="
$r = Spec @('status', '--hook'); Check "spec yokken kanca sessiz (rc=$($r.rc))" ($r.rc -eq 0 -and $r.out.Trim() -eq '')
$r = Spec @('new', 'etiket', '--goal', 'Görevlere etiket'); Check "new (rc=$($r.rc))" ($r.rc -eq 0)
$r = Spec @('check'); Check "şablon metni hata verir (rc=$($r.rc))" ($r.rc -eq 1 -and $r.out.Contains('şablon metni duruyor'))
$sd = '.olaf\specs\etiket\'
Put ($sd + 'requirements.md') @('# GEREKSİNİMLER', '', '### R-01: Etiket ekle', '- R-01.1: Etiket gönderildiği OLDUĞUNDA sistem eklemeyi YAPMALI', '', '### R-02: Etiket sil', '- R-02.1: Etiket silindiği OLDUĞUNDA sistem kaldırmayı YAPMALI')
Put ($sd + 'design.md') @('# TASARIM', '', '### D-api: Uç noktalar', 'Karşılar: R-01, R-02')
Put ($sd + 'tasks.md') @('# GÖREVLER', '', '### T-01: Ekleme', '- Durum: Bekliyor', '- Ajan: @backend', '- Bağlı: R-01, D-api', '- Bağımlılık: -', '- Doğrulama: echo ok', '', '### T-02: Silme', '- Durum: Bekliyor', '- Ajan: @backend', '- Bağlı: R-02, D-api', '- Bağımlılık: T-01', '- Doğrulama: manuel')
Put ($sd + 'decisions.md') @('# KARARLAR', '- K-01: Silme kalıcı (R-02, 2026-12-17)')
$r = Spec @('check'); Check "dolu spec temiz (rc=$($r.rc))" ($r.rc -eq 0)
$r = Spec @('start', 'T-01'); Check "onaysız görev başlamaz (rc=$($r.rc))" ($r.rc -eq 5)
$r = Spec @('approve', 'tasks'); Check "sıra korunur (rc=$($r.rc))" ($r.rc -eq 4)
$r = Spec @('approve', 'all'); Check "approve all (rc=$($r.rc))" ($r.rc -eq 0 -and $r.out.Contains('görevler onaylandı'))
$r = Spec @('board'); Check "panoya eklendi (rc=$($r.rc))" ($r.rc -eq 0 -and ([System.IO.File]::ReadAllText((Join-Path $proj '.olaf\memory\active-sprint.md'), $utf8)).Contains('ETIKET-T-02'))
$r = Spec @('start', 'T-02'); Check "bağımlılık beklenir (rc=$($r.rc))" ($r.rc -eq 4)
$r = Spec @('start', 'T-01'); Check "start (rc=$($r.rc))" ($r.rc -eq 0)
$r = Spec @('show', '--task', 'T-02'); Check "show --task yalnızca bağlı bölümler" ($r.out.Contains('## R-02') -and -not $r.out.Contains('## R-01') -and $r.out.Contains('K-01') -and $r.out.Contains('okunmadı: R-01'))
$r = Spec @('verify', 'T-01'); Check "verify (cmd ile) (rc=$($r.rc))" ($r.rc -eq 0 -and $r.out.Contains('T-01 tamamlandı'))
$t = [System.IO.File]::ReadAllText((Join-Path $proj ($sd + 'tasks.md')), $utf8)
[System.IO.File]::WriteAllText((Join-Path $proj ($sd + 'tasks.md')), $t.Replace('- Doğrulama: manuel', '- Doğrulama: echo kirik& exit /b 3'), $utf8)
$r = Spec @('gate'); Check "onay sonrası değişiklik kapıyı kapatır (rc=$($r.rc))" ($r.rc -eq 5 -and $r.out.Contains('T-02 değişti'))
$r = Spec @('approve'); Check "değişiklik onaylanır (rc=$($r.rc))" ($r.rc -eq 0)
$r = Spec @('start', 'T-02'); $r = Spec @('verify', 'T-02'); Check "başarısız doğrulama 6 ve çıktı (rc=$($r.rc))" ($r.rc -eq 6 -and $r.out.Contains('kirik'))
$t = [System.IO.File]::ReadAllText((Join-Path $proj ($sd + 'tasks.md')), $utf8)
[System.IO.File]::WriteAllText((Join-Path $proj ($sd + 'tasks.md')), $t.Replace('- Doğrulama: echo kirik& exit /b 3', '- Doğrulama: manuel'), $utf8)
$r = Spec @('approve'); $r = Spec @('done', 'T-02', '--note', 'elle denendi'); Check "manuel done (rc=$($r.rc))" ($r.rc -eq 0)
$r = Spec @('close'); Check "kriterler doğrulanmadan kapanmaz (rc=$($r.rc))" ($r.rc -eq 4)
Put ($sd + 'dogrulama.md') @('- R-01.1: ✓ test', '- R-02.1: ✓ elle')
$r = Spec @('close'); Check "close (rc=$($r.rc))" ($r.rc -eq 0)
$r = Spec @('archive'); Check "archive (rc=$($r.rc))" ($r.rc -eq 0 -and (Test-Path (Join-Path $proj '.olaf\specs\archive')))

Remove-Item -Recurse -Force $base -ErrorAction SilentlyContinue
if ($script:fails -gt 0) { Write-Host "$($script:fails) kontrol başarısız"; exit 1 }
Write-Host "olaf-spec smoke: tümü geçti"
