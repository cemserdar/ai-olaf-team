# CI smoke test (Windows PowerShell 5.1): olaf-board, olaf-knowledge, olaf-budget ve olaf-stats
# betiklerini geçici klasörlerde çalıştırır. Linux'taki ayrıntılı test: scripts/olaf-features-test.sh
#   -Exe powershell  -> Windows PowerShell 5.1 (varsayılan)
#   -Exe pwsh        -> PowerShell 7
param([ValidateSet('powershell', 'pwsh')][string]$Exe = 'powershell')

$ErrorActionPreference = 'Stop'
# Alt süreçlerin UTF-8 çıktısı doğru okunsun (PS 5.1 varsayılanı OEM kod sayfasıdır)
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
$repoDir = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$utf8 = New-Object System.Text.UTF8Encoding($false)
$script:fails = 0
function Fail($msg) { Write-Host "::error::[$Exe] $msg"; $script:fails++ }
function Ok($msg) { Write-Host "  ok  $msg" }
function Check($label, [bool]$cond) { if ($cond) { Ok $label } else { Fail $label } }
function Run([string]$name, [string[]]$a) {
    # PS 5.1: Stop modunda alt sürecin stderr satırı (beklenen HATA mesajı) betiği durdurur
    $ErrorActionPreference = 'Continue'
    $out = & $Exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoDir "scripts\$name.ps1") @a 2>&1 | Out-String
    return @{ out = $out; rc = $LASTEXITCODE }
}

$base = Join-Path ([System.IO.Path]::GetTempPath()) ("olaf-feat-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$proj = Join-Path $base 'proje'
New-Item -ItemType Directory -Force -Path (Join-Path $proj '.olaf\memory') | Out-Null
$sprint = @(
    '# ACTIVE SPRINT - Test', '', '## KEY: task-board',
    '| Kulvar / Faz | Görev ID | Açıklama | Ajan | Bağımlılık | Mod | Durum | Çıktı |',
    '| :--- | :--- | :--- | :--- | :--- | :--- | :---: | :--- |',
    '| T1 | `TASK-01` | API | `@backend` | - | Paralel | Bekliyor | - |',
    '| T2 | `TASK-02` | Test | `@qa` | `TASK-01` | Sıralı | Bekliyor | - |',
    '', '## KEY: communication-notes', '- -', ''
) -join "`n"
[System.IO.File]::WriteAllText((Join-Path $proj '.olaf\memory\active-sprint.md'), $sprint, $utf8)

Write-Host "== olaf-board =="
$r = Run 'olaf-board' @('claim', 'TASK-02', '--agent', 'qa', '--root', $proj)
Check "bağımlılık bitmeden claim reddedilir (rc=$($r.rc))" ($r.rc -eq 4)
$r = Run 'olaf-board' @('claim', 'TASK-01', '--agent', 'backend', '--root', $proj)
Check "claim (rc=$($r.rc))" ($r.rc -eq 0 -and $r.out.Contains('Sürüyor'))
$r = Run 'olaf-board' @('claim', 'TASK-01', '--agent', 'db', '--root', $proj)
Check "başkasının görevi alınamaz (rc=$($r.rc))" ($r.rc -eq 3)
$r = Run 'olaf-board' @('done', 'TASK-01', '--root', $proj)
Check "done kilidi açar" ($r.out.Contains('Kilidi açıldı: TASK-02 @qa'))
$r = Run 'olaf-board' @('handoff', 'TASK-02', '--to', 'docs', '--note', 'not', '--root', $proj)
$txt = [System.IO.File]::ReadAllText((Join-Path $proj '.olaf\memory\active-sprint.md'), $utf8)
Check "handoff notu yazıldı" ($txt.Contains('TASK-02: @qa → @docs: not'))
Check "kilit bırakıldı" (-not (Test-Path (Join-Path $proj '.olaf\memory\.board.lock')))

Write-Host "== olaf-knowledge =="
$env:OLAF_HOME = Join-Path $base 'home'
Push-Location $proj
$r = Run 'olaf-knowledge' @('add', 'dotnet', 'ef-core', '--text', '- Migration adları tarih önekli.', '--tags', 'db')
Check "add" ($r.rc -eq 0 -and (Test-Path (Join-Path $env:OLAF_HOME 'knowledge\dotnet.md')))
$r = Run 'olaf-knowledge' @('search', 'migration')
Check "search" ($r.out.Trim() -eq 'dotnet/ef-core: Migration adları tarih önekli.')
$r = Run 'olaf-knowledge' @('get', 'dotnet', 'ef-core')
Check "get" ($r.out.Trim() -eq '- Migration adları tarih önekli.')
Pop-Location
Remove-Item Env:OLAF_HOME

Write-Host "== olaf-budget =="
[System.IO.File]::WriteAllText((Join-Path $proj '.olaf\config'), "budget.limit=100000`n", $utf8)
$t = Join-Path $base 't.jsonl'
[System.IO.File]::WriteAllText($t, '{"type":"assistant","isSidechain":false,"message":{"id":"m","usage":{"input_tokens":5,"cache_creation_input_tokens":1000,"cache_read_input_tokens":101000,"output_tokens":100}}}' + "`n", $utf8)
$hookInput = '{"session_id":"S1","transcript_path":"' + ($t -replace '\\', '\\') + '"}'
$ErrorActionPreference = 'Continue'
$out = $hookInput | & $Exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoDir 'scripts\olaf-budget.ps1') -Root $proj -Hook prompt 2>&1 | Out-String
$ErrorActionPreference = 'Stop'
Check "sınır aşımı kanca mesajı" ($out.Contains('handover.md yaz'))
$r = Run 'olaf-budget' @('-Root', $proj, '-Transcript', $t)
Check "rapor modu" ($r.out.Contains('Bağlam: 102105 token'))

Write-Host "== olaf-stats =="
$cd = Join-Path $base 'claude'
New-Item -ItemType Directory -Force -Path $cd | Out-Null
$lines = @(
    '{"type":"assistant","isSidechain":false,"message":{"id":"a","content":[{"type":"tool_use","id":"tu1","name":"Task","input":{"subagent_type":"olaf-backend"}}],"usage":{"input_tokens":10,"cache_creation_input_tokens":0,"cache_read_input_tokens":1000,"output_tokens":5}}}',
    '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"tu1","content":"ok"}]},"toolUseResult":{"totalTokens":3000,"usage":{"output_tokens":200}}}'
) -join "`n"
[System.IO.File]::WriteAllText((Join-Path $cd 'S1.jsonl'), $lines + "`n", $utf8)
$r = Run 'olaf-stats' @('-Root', $proj, '-ClaudeDir', $cd)
Check "alt ajan kullanımı" ($r.out -match '@backend\s+1\s+2800\s+0\s+200\s+3000')
Check "pano istatistiği" ($r.out -match '@backend\s+1\s+0')

Write-Host "== olaf-model =="
[System.IO.File]::WriteAllText((Join-Path $proj '.olaf\config'), "ide=claude`n", $utf8)
[System.IO.File]::WriteAllText((Join-Path $proj '.olaf\agents.tsv'), "backend`t04`tmedium`tr`n", $utf8)
foreach ($n in 1..3) {
    $r = Run 'olaf-model' @('pick', "TASK-0$n", '--agent', 'backend', '--root', $proj)
    Check "pick $n sonnet" ($r.rc -eq 0 -and $r.out.StartsWith('sonnet |'))
    $r = Run 'olaf-model' @('review', "TASK-0$n", '--high', '1', '--note', 'ş', '--root', $proj)
    Check "review $n (rc=$($r.rc))" ($r.rc -eq 0)
}
$r = Run 'olaf-model' @('pick', 'TASK-04', '--agent', 'backend', '--root', $proj)
Check "çok hatalı model atlanır" ($r.out.StartsWith('opus |') -and $r.out.Contains('kullanma: sonnet'))
New-Item -ItemType Directory -Force -Path (Join-Path $proj '.codex\agents') | Out-Null
$toml = Join-Path $proj '.codex\agents\olaf-backend.toml'
[System.IO.File]::WriteAllText($toml, "name = `"olaf-backend`"`nmodel = `"x`"`ndeveloper_instructions = `"ş`"`n", $utf8)
$r = Run 'olaf-model' @('pick', 'TASK-05', '--agent', 'backend', '--ide', 'codex', '--root', $proj)
Check "Codex dosyasına yazılır" ([System.IO.File]::ReadAllText($toml, $utf8) -ceq "name = `"olaf-backend`"`nmodel = `"gpt-6.2-sol`"`ndeveloper_instructions = `"ş`"`n")
$r = Run 'olaf-model' @('report', '--root', $proj)
Check "report" ($r.out -match '@backend sonnet\s+3\s+3\s+0\s+0\s+3\.0\s+kullanma')

Remove-Item -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue
if ($script:fails -gt 0) { Write-Host "$($script:fails) kontrol başarısız"; exit 1 }
Write-Host "Tüm kontroller geçti."
