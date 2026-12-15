# ==============================================================================
# AI OLAF TEAM - Gerçek Kullanım İstatistiği (olaf-stats)
# ==============================================================================
# Hangi ajanın ne kadar token harcadığını gösterir.
#  1. Gerçek kullanım: Claude Code oturum kayıtlarından (~\.claude\projects\...)
#     ana sohbetin ve her alt ajan çağrısının (olaf-<ajan>) token sayıları.
#  2. Görev panosu: biten görevlerin ajanlara dağılımı ve çağrı başına tahmini yük
#     (her IDE'de çalışır; sprint tablosu + .olaf\memory\archive\).
#
# Kullanım:  .olaf\scripts\olaf-stats.ps1 [-Days N] [-ClaudeDir <klasör>] [-Root <proje>]
#   -Days N        yalnızca son N günde değişen oturum kayıtları
#   -ClaudeDir     Claude Code kayıt klasörü (varsayılan: projeye göre bulunur)
# ==============================================================================
param(
    [int]$Days = 0,
    [string]$ClaudeDir = "",
    [string]$Root = ""
)
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$utf8 = New-Object System.Text.UTF8Encoding($false)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($Root)) {
    if ((Split-Path -Leaf (Split-Path -Parent $scriptDir)) -eq ".olaf") { $Root = (Resolve-Path (Join-Path $scriptDir "..\..")).Path } else { $Root = (Get-Location).Path }
}
if (-not (Test-Path (Join-Path $Root ".olaf"))) { [Console]::Error.WriteLine("HATA: $Root içinde .olaf/ yok. Proje kökünde çalıştırın veya -Root verin."); exit 2 }
if (-not $ClaudeDir) {
    $base = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME ".claude" }
    $ClaudeDir = Join-Path (Join-Path $base "projects") ((Resolve-Path $Root).Path -replace '[^A-Za-z0-9]', '-')
}
function N($v) { if ($null -eq $v) { return [int64]0 }; return [int64]$v }
function Read-Json([string]$line) { try { return ($line | ConvertFrom-Json) } catch { return $null } }

Write-Output "== Gerçek kullanım (Claude Code oturum kayıtları) =="
$files = @()
if (Test-Path -LiteralPath $ClaudeDir) {
    $files = @(Get-ChildItem -LiteralPath $ClaudeDir -Filter *.jsonl -File | Where-Object { $Days -le 0 -or $_.LastWriteTime -gt (Get-Date).AddDays(-$Days) })
    $files = @($files | Sort-Object -Property @{ Expression = { $_.Name } })
}
if ($files.Count -eq 0) {
    Write-Output "  Bu proje için Claude Code kaydı yok ($ClaudeDir)."
} else {
    $agg = @{}
    function Add-Row([string]$name, [int64]$calls, [int64]$in, [int64]$cache, [int64]$out) {
        if (-not $agg.ContainsKey($name)) { $agg[$name] = @{ calls = [int64]0; in = [int64]0; cache = [int64]0; out = [int64]0 } }
        $r = $agg[$name]; $r.calls += $calls; $r.in += $in; $r.cache += $cache; $r.out += $out
    }
    foreach ($f in $files) {
        $sid = $f.BaseName
        $seen = @{}; $types = @{}; $mi = [int64]0; $mc = [int64]0; $mo = [int64]0
        foreach ($line in [System.IO.File]::ReadLines($f.FullName)) {
            if (-not ($line.Contains('"usage"') -or $line.Contains('toolUseResult'))) { continue }
            $j = Read-Json $line
            if ($null -eq $j) { continue }
            if ($j.type -eq "assistant" -and -not $j.isSidechain -and $null -ne $j.message -and $null -ne $j.message.usage) {
                $u = $j.message.usage
                $mid = if ($j.message.id) { $j.message.id } elseif ($j.uuid) { $j.uuid } else { "-" }
                if (-not $seen.ContainsKey($mid)) { $seen[$mid] = 1; $mi += (N $u.input_tokens) + (N $u.cache_creation_input_tokens); $mc += (N $u.cache_read_input_tokens); $mo += (N $u.output_tokens) }
                foreach ($c in @($j.message.content)) {
                    if ($c -is [psobject] -and $c.type -eq "tool_use" -and ($c.name -eq "Task" -or $c.name -eq "Agent")) {
                        $types[$c.id] = if ($c.input.subagent_type) { $c.input.subagent_type } else { "general-purpose" }
                    }
                }
            } elseif ($j.type -eq "user" -and $j.toolUseResult -is [psobject] -and $null -ne $j.toolUseResult.totalTokens) {
                $r = $j.toolUseResult
                foreach ($c in @($j.message.content)) {
                    if (-not ($c -is [psobject] -and $c.type -eq "tool_result")) { continue }
                    if (-not $types.ContainsKey($c.tool_use_id)) { continue }
                    $name = $types[$c.tool_use_id]; if ($name.StartsWith("olaf-")) { $name = "@" + $name.Substring(5) }
                    $sub = Join-Path $ClaudeDir "$sid/subagents/agent-$($r.agentId).jsonl"
                    if ($r.agentId -and (Test-Path -LiteralPath $sub)) {
                        $s2 = @{}; $si = [int64]0; $sc = [int64]0; $so = [int64]0
                        foreach ($l2 in [System.IO.File]::ReadLines($sub)) {
                            if (-not $l2.Contains('"usage"')) { continue }
                            $k = Read-Json $l2
                            if ($null -eq $k -or $k.type -ne "assistant" -or $null -eq $k.message.usage) { continue }
                            $kid = if ($k.message.id) { $k.message.id } elseif ($k.uuid) { $k.uuid } else { "-" }
                            if ($s2.ContainsKey($kid)) { continue }; $s2[$kid] = 1
                            $u = $k.message.usage
                            $si += (N $u.input_tokens) + (N $u.cache_creation_input_tokens); $sc += (N $u.cache_read_input_tokens); $so += (N $u.output_tokens)
                        }
                        Add-Row $name 1 $si $sc $so
                    } else {
                        $o = N $r.usage.output_tokens
                        Add-Row $name 1 ((N $r.totalTokens) - $o) 0 $o
                    }
                }
            }
        }
        Add-Row "ana sohbet" 1 $mi $mc $mo
    }
    $rows = @($agg.Keys | ForEach-Object { $r = $agg[$_]; [pscustomobject]@{ name = $_; calls = $r.calls; in = $r.in; cache = $r.cache; out = $r.out; total = $r.in + $r.cache + $r.out } })
    $rows = [System.Collections.Generic.List[object]]::new([object[]]$rows)
    $rows.Sort([System.Comparison[object]] { param($a, $b) if ($a.total -ne $b.total) { return $b.total.CompareTo($a.total) }; return [string]::CompareOrdinal($a.name, $b.name) })
    Write-Output "  $($files.Count) oturum · $ClaudeDir"
    Write-Output '  kim                     çağrı        girdi    önbellekten      çıktı       toplam'
    $fmt = "  {0,-22} {1,6} {2,12} {3,14} {4,10} {5,12}"
    foreach ($r in $rows) { if ($r.name -eq "ana sohbet") { Write-Output ($fmt -f "ana sohbet (oturum)", $r.calls, $r.in, $r.cache, $r.out, $r.total) } }
    foreach ($r in $rows) { if ($r.name -ne "ana sohbet") { Write-Output ($fmt -f $r.name, $r.calls, $r.in, $r.cache, $r.out, $r.total) } }
    $t = [int64]0; $c = [int64]0; foreach ($r in $rows) { $t += $r.total; $c += $r.cache }
    if ($t -gt 0) { Write-Output ("  Toplam {0} token; %{1} önbellekten okundu (daha ucuz)." -f $t, [math]::Floor($c * 100 / $t)) }
}

Write-Output ""
Write-Output "== Görev panosu (biten görevler ve çağrı başına tahmini yük) =="
$src = @()
$sp = Join-Path $Root ".olaf/memory/active-sprint.md"; if (Test-Path -LiteralPath $sp) { $src += $sp }
$ad = Join-Path $Root ".olaf/memory/archive"
if (Test-Path $ad) { $src += @(Get-ChildItem -Path $ad -Filter *.md -File | Sort-Object -Property @{ Expression = { $_.Name } } | ForEach-Object { $_.FullName }) }
if ($src.Count -eq 0) { Write-Output "  Sprint tablosu yok."; exit 0 }
$seenId = @{}; $count = @{}
foreach ($f in $src) {
    foreach ($l in [System.IO.File]::ReadAllLines($f, $utf8)) {
        if ($l -notmatch '^\|' -or $l -match 'Görev ID' -or $l -match '^\|[ :|-]+\|?[ \t]*$') { continue }
        $c = $l.Split('|'); if ($c.Count -lt 9) { continue }
        if ($c[7] -notmatch 'Tamamland|TAMAMLAND|Bitti|✅|[Dd]one') { continue }
        $tid = $c[2] -replace '[`@ \t]', ''; $a = $c[4] -replace '[`@ \t]', ''
        if ($tid -eq "" -or $a -eq "" -or $seenId.ContainsKey($tid)) { continue }
        $seenId[$tid] = 1; if ($count.ContainsKey($a)) { $count[$a]++ } else { $count[$a] = 1 }
    }
}
if ($count.Count -eq 0) { Write-Output "  Henüz biten görev yok."; exit 0 }
$list = [System.Collections.Generic.List[object]]::new()
foreach ($k in $count.Keys) { $list.Add([pscustomobject]@{ a = $k; n = $count[$k] }) }
$list.Sort([System.Comparison[object]] { param($x, $y) if ($x.n -ne $y.n) { return $y.n.CompareTo($x.n) }; return [string]::CompareOrdinal($x.a, $y.a) })
Write-Output '  ajan            görev ~Olaf yükü/çağrı'
foreach ($e in $list) {
    $dna = [int64]0
    $agentFiles = @(Get-ChildItem -Path (Join-Path $Root ".olaf/base-agents") -Filter "??-$($e.a)-agent.md" -File -ErrorAction SilentlyContinue)
    foreach ($af in $agentFiles) { $dna = $af.Length }
    $sk = [int64]0; $skf = Join-Path $Root ".olaf/learned-skills/$($e.a)-skills.md"; if (Test-Path -LiteralPath $skf) { $sk = (Get-Item -LiteralPath $skf).Length }
    Write-Output ("  {0,-14} {1,6} {2,16}" -f "@$($e.a)", $e.n, [math]::Floor(($dna + $sk) * 10 / 32))
}
Write-Output "  (~Olaf yükü: yalnızca ajan DNA + skills, ~3,2 bayt = 1 token. Gerçek çağrı IDE sistem istemi, araçlar, brief ve kodla çok daha büyüktür; Claude Code'da yukarıdaki gerçek kullanıma bakın.)"
exit 0
