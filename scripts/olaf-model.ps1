# ==============================================================================
# AI OLAF TEAM - Hata Geçmişine Göre Model Seçimi (olaf-model)
# ==============================================================================
# Review bulgularını işi yapan modele göre sayar ve göreve uygun modeli seçer.
# Kayıt: .olaf\memory\model-log.tsv (yalnızca bu projede; silinirse geçmiş sıfırlanır).
#
# Kullanım:  .olaf\scripts\olaf-model.ps1 <komut> [seçenekler]
#   pick    TASK-ID --agent X [--level easy|normal|hard]   görevin modelini seçer ve kaydeder
#   review  TASK-ID [--high N] [--medium N] [--low N] [--agent X] [--model M] [--note "…"]
#           review sonucunu yazar (bulgu yoksa da). Model verilmezse son pick kaydındaki model
#   report  model ve ajan başına hata tablosu
#   Ortak: [--ide claude|gemini|cursor|copilot|codex|none] [--root <proje>]
# Kural: son 60 günde en az 3 işi incelenen ve iş başına 3+ puan alan model o ajana verilmez,
# bir üst katman seçilir. Puan: yüksek = 3, orta = 1, düşük = 0. Elle seçilen model değiştirilmez.
# Çıkış kodları: 0 tamam, 2 kullanım hatası
# ==============================================================================
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$scriptFile = $MyInvocation.MyCommand.Path
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Die([string]$msg) { [Console]::Error.WriteLine("HATA: $msg"); exit 2 }
function Show-Help { Get-Content -LiteralPath $scriptFile -Encoding UTF8 | Select-Object -First 16 }
$opt = @{ agent = ""; level = "normal"; high = "0"; medium = "0"; low = "0"; model = ""; note = ""; ide = ""; root = ""; catalog = "" }
$cmd = ""; $id = ""
if ($args.Count -gt 0) { $cmd = [string]$args[0] }
$i = 1
while ($i -lt $args.Count) {
    $a = [string]$args[$i]
    if ($a -ceq "-h" -or $a -ceq "--help") { Show-Help; exit 0 }
    if ($a.StartsWith("--") -and $opt.ContainsKey($a.Substring(2))) {
        if ($i + 1 -ge $args.Count) { Die "$a bir değer ister." }
        $opt[$a.Substring(2)] = [string]$args[$i + 1]; $i += 2; continue
    }
    if ($a.StartsWith("-")) { Die "Bilinmeyen parametre: $a" }
    if ($id -ne "") { Die "Fazla argüman: $a" }
    $id = $a; $i++
}
if (@("", "-h", "--help", "help") -contains $cmd) { Show-Help; exit 0 }
# tiers: olaf-init'in iç komutu; geçmişin değiştirdiği katmanları "ajan<TAB>katman" olarak basar
if (@("pick", "review", "report", "tiers") -cnotcontains $cmd) { Die "Bilinmeyen komut: $cmd" }

$root = $opt.root
if ($root -eq "") {
    if ((Split-Path -Leaf (Split-Path -Parent $scriptDir)) -eq ".olaf") {
        $root = (Resolve-Path (Join-Path $scriptDir "../..")).Path
    } else {
        $root = (Get-Location).Path
        while ($root -and -not (Test-Path -LiteralPath (Join-Path $root ".olaf/memory"))) { $p = Split-Path -Parent $root; if (-not $p -or $p -eq $root) { break }; $root = $p }
    }
}
if (-not (Test-Path -LiteralPath (Join-Path $root ".olaf/memory"))) { Die "$root/.olaf/memory bulunamadı (önce olaf-init)." }
$logFile = [System.IO.Path]::GetFullPath((Join-Path (Resolve-Path -LiteralPath $root).Path ".olaf/memory/model-log.tsv"))
$catalogFile = if ($opt.catalog) { $opt.catalog } else { Join-Path $root ".olaf/agents.tsv" }
$modelsFile = Join-Path $scriptDir "../models.conf"
if (-not (Test-Path -LiteralPath $modelsFile)) { $modelsFile = Join-Path $scriptDir "../core/models.conf" }

function Get-Lines([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return @() }
    return @([System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $path).Path, $utf8) -split "`r?`n" | Where-Object { $_ -ne "" })
}
function Clean([string]$s) { return ($s -replace '[`@|\r]', '' -replace '[\t\n]', ' ').Trim(' ') }
$id = (Clean $id).ToUpperInvariant()
$agent = Clean $opt.agent; $model = Clean $opt.model; $note = Clean $opt.note
$configLines = @(Get-Lines (Join-Path $root ".olaf/config"))
function Get-Conf([string]$key) {
    foreach ($l in $configLines) { if ($l.StartsWith("$key=", [StringComparison]::Ordinal)) { return $l.Substring($key.Length + 1) } }
    return ""
}
$ide = $opt.ide
if ($ide -eq "" -and $cmd -eq "pick") {
    $ides = (Get-Conf "ide") -split ','
    $tools = @(@("claude", "gemini", "cursor", "copilot", "codex") | Where-Object { $ides -ccontains $_ })
    if ($tools.Count -eq 1) { $ide = $tools[0] }
    elseif ($tools.Count -gt 1) {
        # Birden çok araç kurulu: çalışan araç kendini belli etmiyorsa tahmin edilmez
        if ($env:CLAUDECODE -and $tools -ccontains "claude") { $ide = "claude" }
        else { Die "birden çok araç kurulu ($($tools -join ', ')); şu an çalıştığın aracı --ide ile yaz." }
    }
}
if ($ide -eq "") { $ide = "none" }
if (@("claude", "gemini", "cursor", "copilot", "codex", "none") -cnotcontains $ide) { Die "--ide claude, gemini, cursor, copilot, codex veya none olmalı." }
$level = switch -CaseSensitive ($opt.level) { "easy" { "easy" } "kolay" { "easy" } "normal" { "normal" } "hard" { "hard" } "zor" { "hard" } default { "" } }
if (-not $level) { Die "--level easy, normal veya hard olmalı." }

# Katmanın bu araçtaki model adı (none: katmanın kendisi)
$modelLines = @(Get-Lines $modelsFile)
function Get-TierModel([string]$tier) {
    if ($ide -ne "none") {
        $own = Get-Conf "tier.$ide.$tier"; if ($own) { return $own }
        foreach ($l in $modelLines) { if ($l.StartsWith("$ide.$tier=", [StringComparison]::Ordinal)) { return $l.Substring("$ide.$tier=".Length) } }
    }
    return $tier
}
# Kurulu ajanlar: anahtar, katman ya da elle yazılmış model adı
$catalogRows = @(Get-Lines $catalogFile | Where-Object { -not $_.StartsWith("#") } | ForEach-Object { , ($_ -split "`t") })
# Kullanıcının elle seçtiği model (auto = seçilmemiş)
function Get-Pinned([string]$key) {
    if ($key -ceq "pm") {
        $v = Get-Conf "model.pm"; if (-not $v) { $v = Get-Conf "model.orchestrator" }
    } else {
        $v = Get-Conf "model.$key"; if (-not $v) { $v = Get-Conf "model.default" }
    }
    if ($v -ceq "auto") { return "" }
    return $v
}
function Get-Canon([string]$name) {
    $s = $name.ToLowerInvariant()
    foreach ($f in @("haiku", "sonnet", "opus", "fable")) { if ($s.Contains($f)) { return $f } }
    if ($s -eq "best") { return "opus" }
    if ($s.Contains("composer")) { return "composer" }
    if ($s.StartsWith("grok")) { return "grok" }
    if ($s.StartsWith("gpt")) { foreach ($f in @("luna", "terra", "sol", "astra")) { if ($s.Contains($f)) { return "gpt-$f" } } }
    if ($s.StartsWith("gemini")) { foreach ($f in @("flash-lite", "flash", "pro")) { if ($s.Contains($f)) { return $f } } }
    return $s
}

# Geçmiş: aynı ailenin adları birleşir (claude-sonnet-5-6 = sonnet).
# Aynı göreve yeni pick yapılırsa yeni iş sayılır; aynı işin birden fazla review'ü tek iştir.
$stats = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::Ordinal)
function Read-Stats {
    $gen = New-Object 'System.Collections.Generic.Dictionary[string,int]' ([StringComparer]::Ordinal)
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $now = (Get-Date).Date
    foreach ($line in (Get-Lines $logFile)) {
        if ($line.StartsWith("#")) { continue }
        $f = $line -split "`t"
        if ($f.Count -lt 8) { continue }
        if (-not $gen.ContainsKey($f[2])) { $gen[$f[2]] = 0 }
        if ($f[1] -ceq "pick") { $gen[$f[2]]++; continue }
        if ($f[1] -cne "review") { continue }
        if (($now - [datetime]::ParseExact($f[0], "yyyy-MM-dd", $inv)).Days -gt 60) { continue }
        $m = Get-Canon $f[4]
        $job = "$($f[2])|$($gen[$f[2]])|$($f[3])|$m"
        foreach ($who in @("*", $f[3])) {
            $k = "$who`t$m"
            if (-not $stats.ContainsKey($k)) { $stats[$k] = @{ agent = $who; model = $m; n = 0; h = 0; o = 0; l = 0 } }
            if ($seen.Add("$k`t$job")) { $stats[$k].n++ }
            $stats[$k].h += [int]$f[5]; $stats[$k].o += [int]$f[6]; $stats[$k].l += [int]$f[7]
        }
    }
    foreach ($s in $stats.Values) {
        $s.t = [int][Math]::Floor((30 * $s.h + 10 * $s.o) / $s.n)
        $s.v = if ($s.n -lt 3) { "veri az" } elseif ($s.t -ge 30) { "kullanma" } else { "uygun" }
    }
}
function Get-SortedStats {
    $keys = [string[]]@($stats.Keys | ForEach-Object { "{0:D9}`t{1}" -f (999999999 - $stats[$_].t), $_ })
    [Array]::Sort($keys, [StringComparer]::Ordinal)
    return @($keys | ForEach-Object { $stats[$_.Substring(10)] })
}

# Temel katmandan yukarı doğru, geçmişi kötü olmayan ilk katman
function Resolve-Tier([string]$key, [string]$base) {
    $order = @("small", "medium", "large")
    $from = [Math]::Max(0, [Array]::IndexOf($order, $base))
    $skipped = @(); $best = $null; $pickTier = ""
    foreach ($t in $order[$from..2]) {
        $m = Get-TierModel $t
        $k = "$key`t$(Get-Canon $m)"
        if (-not $stats.ContainsKey($k) -or $stats[$k].v -ne "kullanma") { return @{ tier = $t; skipped = $skipped; allbad = $false } }
        $skipped += $m
        if ($null -eq $best -or $stats[$k].t -le $best) { $best = $stats[$k].t; $pickTier = $t }
    }
    return @{ tier = $pickTier; skipped = $skipped; allbad = $true }
}

# Alt ajan dosyası ve içindeki model satırı. Claude Code modeli başlatma parametresiyle alır;
# diğer araçlarda seçilen model alt ajan başlatılmadan hemen önce dosyaya yazılır.
function Get-AgentRel([string]$key) {
    if ($ide -eq "copilot") { return ".github/agents/olaf-$key.agent.md" }
    if ($ide -eq "codex") { return ".codex/agents/olaf-$key.toml" }
    return ".$ide/agents/olaf-$key.md"
}
function Get-FileModel([string]$path) {
    $n = 0
    foreach ($l in (Get-Lines $path)) {
        if ($l -ceq "---") { $n++; if ($n -eq 2) { break }; continue }
        if ($l.StartsWith("developer_instructions")) { break }
        if ($l -cmatch '^model(:| =) *(.*)$') { return $Matches[2].Replace('"', '') }
    }
    return "inherit"
}
function Set-FileModel([string]$path, [string]$name) {
    $full = (Resolve-Path -LiteralPath $path).Path
    $row = if ($ide -eq "codex") { "model = `"$name`"" } else { "model: $name" }
    $n = 0; $done = $false
    $out = New-Object 'System.Collections.Generic.List[string]'
    foreach ($l in ([System.IO.File]::ReadAllText($full, $utf8) -split "`n")) {
        if (-not $done) {
            if ($l.StartsWith("---")) { $n++ }
            if ($n -eq 2 -or $l.StartsWith("developer_instructions")) { $out.Add($row); $done = $true }
            elseif ($l -cmatch '^model(:| =)') { $out.Add($row); $done = $true; continue }
        }
        $out.Add($l)
    }
    [System.IO.File]::WriteAllText($full, ($out -join "`n"), $utf8)
}

function Add-LogRow([string[]]$fields) {
    if (-not (Test-Path -LiteralPath $logFile)) {
        [System.IO.File]::WriteAllText($logFile, "# tarih`ttür`tgörev`tajan`tmodel`tyüksek`torta`tdüşük`tnot`n", $utf8)
    }
    $day = (Get-Date).ToString("yyyy-MM-dd", [System.Globalization.CultureInfo]::InvariantCulture)
    [System.IO.File]::AppendAllText($logFile, ((@($day) + $fields) -join "`t") + "`n", $utf8)
}

switch ($cmd) {
    "tiers" {
        Read-Stats
        if ($stats.Count -eq 0) { exit 0 }
        foreach ($r in $catalogRows) {
            if (@("small", "medium", "large") -cnotcontains $r[2]) { continue }   # elle yazılmış model adı
            $res = Resolve-Tier $r[0] $r[2]
            if ($res.tier -ne $r[2]) { Write-Output "$($r[0])`t$($res.tier)" }
        }
    }
    "pick" {
        if (-not $id) { Die "Görev kimliği (TASK-ID) gerekli." }
        if (-not $agent) { Die "--agent gerekli." }
        $base = ""
        foreach ($r in $catalogRows) { if ($r[0] -ceq $agent) { $base = $r[2]; break } }
        if (-not $base) { Die "@$agent kurulu değil (.olaf/agents.tsv)." }
        Read-Stats
        $pin = Get-Pinned $agent
        if ($pin) {
            $file = Join-Path $root (Get-AgentRel $agent)
            if ($ide -ne "none" -and (Test-Path -LiteralPath $file)) { $choice = Get-FileModel $file }   # olaf-init araca göre çevirdi
            else { $choice = if (@("small", "medium", "large") -ccontains $pin) { Get-TierModel $pin } else { $pin } }
            $why = "elle seçili; alt ajanı model parametresi vermeden başlat"
        } else {
            $start = switch ("${level}:$base") {
                "easy:medium" { "small" } "normal:small" { "small" } "easy:small" { "small" }
                "normal:medium" { "medium" } "hard:small" { "medium" } default { "large" }
            }
            $res = Resolve-Tier $agent $start
            $choice = Get-TierModel $res.tier; $why = "$($res.tier) katmanı"
            if ($res.allbad) { $why += "; uygun model kalmadı, en az hatalısı seçildi: görevi böl veya kullanıcıya elle model seçmesini öner" }
            elseif ($res.skipped.Count -gt 0) { $why += "; hata geçmişi yüzünden atlandı: $($res.skipped -join ', ')" }
        }
        $avoid = @(Get-SortedStats | Where-Object { $_.agent -ceq $agent -and $_.v -eq "kullanma" } | ForEach-Object { $_.model }) -join ", "
        $rec = $choice
        if (-not $pin -and @("none", "claude") -cnotcontains $ide) {
            $rel = Get-AgentRel $agent; $file = Join-Path $root $rel
            if (Test-Path -LiteralPath $file) { Set-FileModel $file $choice; $why += "; $rel içine yazıldı" }
            else { $rec = "?"; $why += "; alt ajan dosyası yok, model uygulanamaz (olaf-init --ide ile ekle)" }
        }
        if ($ide -eq "none") {
            # Bu araçlarda alt ajana model verilemez: gerçekte çalışan modeli review --model bildirir
            $rec = "?"; $why += "; gerçekte çalışan modeli review --model ile yaz"
        } elseif ($choice -ceq "inherit") { $rec = "?"; $why += "; review --model gerekli" }
        Add-LogRow @("pick", $id, $agent, $rec, "-", "-", "-", $level)
        $tail = if ($avoid) { " | @$agent için kullanma: $avoid" } else { "" }
        Write-Output "$choice | $id @$agent | $why$tail"
    }
    "review" {
        if (-not $id) { Die "Görev kimliği (TASK-ID) gerekli." }
        foreach ($v in @($opt.high, $opt.medium, $opt.low)) {
            if ($v -notmatch '^[0-9]{1,5}\z') { Die "Bulgu sayıları 0 veya pozitif tam sayı olmalı: '$v'" }
        }
        $lastAgent = ""; $lastModel = ""
        foreach ($line in (Get-Lines $logFile)) {
            $f = $line -split "`t"
            if ($f.Count -ge 8 -and $f[1] -ceq "pick" -and $f[2] -ceq $id -and (-not $agent -or $f[3] -ceq $agent)) { $lastAgent = $f[3]; $lastModel = $f[4] }
        }
        if (-not $agent) { $agent = $lastAgent }
        if (-not $model) { $model = $lastModel }
        if (-not $agent) { Die "$id için pick kaydı yok; --agent ve --model verin." }
        if (@("", "?", "inherit") -ccontains $model) { Die "$id işini hangi modelin yaptığı bilinmiyor; --model <ad> verin." }
        $h = [int]$opt.high; $o = [int]$opt.medium; $l = [int]$opt.low
        Add-LogRow @("review", $id, $agent, $model, "$h", "$o", "$l", $note)
        Write-Output "$id @$agent ${model}: $h yüksek, $o orta, $l düşük kaydedildi"
    }
    "report" {
        Read-Stats
        if ($stats.Count -eq 0) { Write-Output "Son 60 günde review kaydı yok."; exit 0 }
        $rows = @(Get-SortedStats)
        Write-Output "== Model başına hata (son 60 gün) =="
        Write-Output ("  {0,-28} {1,4} {2,6} {3,5} {4,5} {5,8}" -f "model", "is", "yuksek", "orta", "dusuk", "puan/is")
        foreach ($s in $rows) {
            if ($s.agent -ne "*") { continue }
            Write-Output ("  {0,-28} {1,4} {2,6} {3,5} {4,5} {5,8}" -f $s.model, $s.n, $s.h, $s.o, $s.l, "$([Math]::Floor($s.t / 10)).$($s.t % 10)")
        }
        Write-Output "== Ajan ve model =="
        foreach ($s in $rows) {
            if ($s.agent -eq "*") { continue }
            Write-Output ("  {0,-28} {1,4} {2,6} {3,5} {4,5} {5,8}  {6}" -f "@$($s.agent) $($s.model)", $s.n, $s.h, $s.o, $s.l, "$([Math]::Floor($s.t / 10)).$($s.t % 10)", $s.v)
        }
        Write-Output "Puan: yüksek 3, orta 1. En az 3 işte ortalama 3 ve üstü: o ajana verilmez."
    }
}
exit 0
