# ==============================================================================
# AI OLAF TEAM - Oturum Token Bütçesi (olaf-budget)
# ==============================================================================
# Sohbetin o anki bağlam boyutunu (token) ölçer ve .olaf\config içindeki sınırla
# karşılaştırır. Claude Code'da kanca olarak çalışır: eşiğin altında hiçbir şey
# yazmaz (0 token); uyarı eşiğinde bir kez haber verir; sınır aşılınca ajana
# oturum devrini (.olaf\memory\handover.md) yazdırıp yeni sohbet önerir.
# Yeni oturum başında okunmamış devri otomatik olarak bağlama ekler.
#
# Kullanım:  .olaf\scripts\olaf-budget.ps1 [-Transcript <jsonl>] [-Root <proje>]
#            .olaf\scripts\olaf-budget.ps1 -Hook prompt   (UserPromptSubmit kancası)
#            .olaf\scripts\olaf-budget.ps1 -Hook start    (SessionStart kancası)
# Ayarlar (.olaf\config):  budget.limit=100000   (0 = kapalı)
#                          budget.warn=80         (sınırın yüzdesi)
# ==============================================================================
param(
    [string]$Hook = "",
    [string]$Transcript = "",
    [string]$Root = ""
)
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$utf8 = New-Object System.Text.UTF8Encoding($false)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($Root)) {
    if ((Split-Path -Leaf (Split-Path -Parent $scriptDir)) -eq ".olaf") { $Root = (Resolve-Path (Join-Path $scriptDir "..\..")).Path }
    elseif ($env:CLAUDE_PROJECT_DIR) { $Root = $env:CLAUDE_PROJECT_DIR }
    else { $Root = (Get-Location).Path }
}
$mem = Join-Path $Root ".olaf/memory"
$config = Join-Path $Root ".olaf/config"
function Get-Cfg([string]$key) {
    if (-not (Test-Path -LiteralPath $config)) { return "" }
    foreach ($l in [System.IO.File]::ReadAllLines($config, $utf8)) { if ($l.StartsWith("$key=")) { return $l.Substring($key.Length + 1).Trim() } }
    return ""
}
$limit = 100000; $v = Get-Cfg "budget.limit"; if ($v -match '^[0-9]+$') { $limit = [int64]$v }
$warnPct = 80; $v = Get-Cfg "budget.warn"; if ($v -match '^[0-9]+$') { $warnPct = [int64]$v }
$warn = [int64][math]::Floor($limit * $warnPct / 100)

# Claude Code oturum kaydındaki son ana sohbet yanıtının bağlam boyutu
function Get-ContextTokens([string]$file) {
    $last = $null
    foreach ($l in [System.IO.File]::ReadLines($file)) {
        if ($l.Contains('"type":"assistant"') -and -not $l.Contains('"isSidechain":true') -and $l.Contains('"usage":')) { $last = $l }
    }
    if (-not $last) { return [int64]0 }
    $u = $last.Substring($last.IndexOf('"usage":') + 8)
    $total = [int64]0
    foreach ($k in @("input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens", "output_tokens")) {
        $m = [regex]::Match($u, '"' + $k + '":([0-9]+)')
        if ($m.Success) { $total += [int64]$m.Groups[1].Value }
    }
    return $total
}
function Get-ClaudeDir {
    $base = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME ".claude" }
    $p = (Resolve-Path $Root).Path
    return (Join-Path (Join-Path $base "projects") ($p -replace '[^A-Za-z0-9]', '-'))
}
function Format-K([int64]$n) { return "$([math]::Floor(($n + 500) / 1000))k" }

if ($Hook -eq "start") {
    $h = Join-Path $mem "handover.md"
    if (Test-Path -LiteralPath $h) {
        $txt = [System.IO.File]::ReadAllText($h, $utf8)
        $first = ($txt -split "`r?`n")[0]
        if (-not $first.Contains("okundu:")) {
            Write-Output "[olaf] Önceki oturumun devri (.olaf/memory/handover.md). Buradan devam et, dosyayı yeniden okuma:"
            Write-Output ($txt.TrimEnd("`r", "`n"))
            [System.IO.File]::WriteAllText($h, "<!-- okundu: $(Get-Date -Format 'yyyy-MM-dd') -->`n" + $txt, $utf8)
        }
    }
    # Aktif spec varsa tek satırlık işaret (spec'in kendisi değil): bağlam koptuğunda nereden okunacağı
    $sp = Join-Path $root ".olaf/scripts/olaf-spec.ps1"; if (-not (Test-Path -LiteralPath $sp)) { $sp = Join-Path $PSScriptRoot "olaf-spec.ps1" }
    if ((Test-Path -LiteralPath (Join-Path $root ".olaf/specs/.active")) -and (Test-Path -LiteralPath $sp)) {
        $old = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        try { $l = & (Get-Process -Id $PID).Path -NoProfile -ExecutionPolicy Bypass -File $sp status --hook --root $root 2> $null } catch { $l = "" } finally { $ErrorActionPreference = $old }
        $l = ([string]($l -join "")).Trim()
        if ($l -ne "") { Write-Output "$l (betik: .olaf/scripts/olaf-spec.sh; spec'i tam okuma)" }
    }
    exit 0
}

if ($Hook -eq "prompt") {
    if ($limit -le 0) { exit 0 }
    $inputText = [Console]::In.ReadToEnd()
    $tp = ""; $sid = "x"
    $m = [regex]::Match($inputText, '"transcript_path"\s*:\s*"([^"]*)"'); if ($m.Success) { $tp = $m.Groups[1].Value -replace '\\\\', '\' }
    $m = [regex]::Match($inputText, '"session_id"\s*:\s*"([^"]*)"'); if ($m.Success -and $m.Groups[1].Value) { $sid = $m.Groups[1].Value }
    if (-not $tp -or -not (Test-Path -LiteralPath $tp)) { exit 0 }
    $tok = Get-ContextTokens $tp
    $state = Join-Path $mem ".budget-state"
    $level = 0; $lastTok = [int64]0
    if (Test-Path -LiteralPath $state) {
        $p = ([System.IO.File]::ReadAllText($state, $utf8).Trim()) -split ' '
        if ($p.Count -ge 3 -and $p[0] -eq $sid) { $level = [int]$p[1]; $lastTok = [int64]$p[2] }
    }
    $new = $level
    if ($tok -lt $warn) { $new = 0 }
    elseif ($tok -lt $limit) {
        if ($level -lt 1) {
            Write-Output "[olaf-budget] Bu sohbetin bağlamı ~$(Format-K $tok) token (sınır $(Format-K $limit)). Yeni büyük bir işe başlamadan önce mevcut işi toparla; sınırda oturum devri yapılacak."
            $new = 1; $lastTok = $tok
        }
    } else {
        if ($level -lt 2 -or $tok -ge ($lastTok + 25000)) {
            Write-Output "[olaf-budget] Bağlam ~$(Format-K $tok) token, sınır $(Format-K $limit) aşıldı. Kullanıcının bu mesajını yanıtla, ardından oturum devrini yap: .olaf/rules/context-budget.md 'Oturum devri' adımlarıyla .olaf/memory/handover.md yaz (en fazla 300 kelime) ve kullanıcıya yeni sohbet açmasını öner (Claude Code: /clear). Devir yeni oturumda otomatik yüklenir."
            $new = 2; $lastTok = $tok
        }
    }
    if ((Test-Path $mem) -and ($new -ne $level -or $new -gt 0)) { [System.IO.File]::WriteAllText($state, "$sid $new $lastTok`n", $utf8) }
    exit 0
}

if (-not $Transcript) {
    $d = Get-ClaudeDir
    if (Test-Path $d) { $f = Get-ChildItem -Path $d -Filter *.jsonl -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1; if ($f) { $Transcript = $f.FullName } }
}
if ($limit -gt 0) { Write-Output "Bütçe: sınır $limit token, uyarı %$warnPct ($warn token)  [.olaf/config: budget.limit / budget.warn]" }
else { Write-Output "Bütçe: kapalı (budget.limit=0)" }
if (-not $Transcript -or -not (Test-Path -LiteralPath $Transcript)) {
    Write-Output "Claude Code oturum kaydı bulunamadı. Diğer IDE'lerde bağlam uyarısını IDE gösterir; yaklaşık 40 mesajda /context-handover yapın."
    exit 0
}
$tok = Get-ContextTokens $Transcript
Write-Output "Son oturum: $([System.IO.Path]::GetFileNameWithoutExtension($Transcript))"
if ($limit -gt 0) {
    $pct = [math]::Floor($tok * 100 / $limit)
    $status = "✓ bütçe içinde"
    if ($tok -ge $warn) { $status = "⚠️  uyarı eşiği geçildi" }
    if ($tok -ge $limit) { $status = "⚠️  sınır aşıldı: /context-handover ve yeni sohbet" }
    Write-Output "Bağlam: $tok token (%$pct)  $status"
} else { Write-Output "Bağlam: $tok token" }
exit 0
