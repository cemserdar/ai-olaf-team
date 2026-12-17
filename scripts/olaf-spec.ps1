# ==============================================================================
# AI OLAF TEAM - Spec ile geliştirme (olaf-spec)
# ==============================================================================
# Her iş .olaf\specs\<ad>\ altında requirements.md, design.md, tasks.md ve
# decisions.md ile yazılır. Bölümlerin kimliği vardır (R-01, D-api, T-03, K-01);
# ajan bağlamı koptuğunda spec'in tamamını değil yalnızca görevini okur.
#
# Kullanım:  .olaf\scripts\olaf-spec.ps1 <komut> [seçenekler]
#   new <ad> [--goal "…"]          yeni spec (şablonlar) ve aktif yap
#   use <ad>                       aktif spec'i değiştir
#   status [--all] [--hook]        tek satır durum (--hook: spec yoksa sessiz)
#   show --task T-03               görev + bağlı R/D bölümleri + ilgili kararlar
#   show <R-02|R-02.1|D-api|T-03>  tek bölüm;  show --criteria  kabul kriterleri
#   show --full <requirements|design|tasks|decisions>   tam dosya (yalnızca yazarken)
#   check                          izlenebilirlik, kırık referans, boyut, onay sonrası değişiklik
#   approve [requirements|design|tasks|all]   aşamayı onayla (varsayılan: sıradaki)
#   gate                           kod yazılabilir mi (görevler onaylı ve değişiklik yok)
#   start T-03 | verify T-03 | done T-03 --note "…"   görev akışı
#   amend <R-02|D-api> [--note "…"]   değişiklik: bağlı görevler "Gözden geçir"
#   board                          görevleri active-sprint görev panosuna ekler
#   close                          tüm görevler bitti ve kriterler doğrulandıysa kapatır
#   archive                        kapatılan spec'leri .olaf\specs\archive\ altına taşır
#   export                         aktif spec'i docs\specs\<ad>\ altına kopyalar (git'e girer)
#   Ortak: [--spec <ad>] [--root <proje>]
# Çıkış kodları: 0 tamam, 1 check sorunu, 2 kullanım hatası, 4 sıra/koşul hatası,
#                5 kapı kapalı (koda geçme), 6 doğrulama komutu başarısız
# ==============================================================================
$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
$utf8 = New-Object System.Text.UTF8Encoding($false)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$scriptPath = $MyInvocation.MyCommand.Path
function Show-Help { Get-Content -LiteralPath $scriptPath -Encoding UTF8 | Select-Object -Skip 1 -First 26 | ForEach-Object { $_ } }

$cmd = ""; $arg = ""; $goal = ""; $note = ""; $root = ""; $spec = ""; $task = ""; $full = ""; $all = $false; $hook = $false; $crit = $false
if ($args.Count -gt 0) { $cmd = [string]$args[0] }
$i = 1
while ($i -lt $args.Count) {
    $a = [string]$args[$i]
    switch -CaseSensitive ($a) {
        "--goal" { $goal = [string]$args[$i + 1]; $i += 2; continue }
        "--note" { $note = [string]$args[$i + 1]; $i += 2; continue }
        "--root" { $root = [string]$args[$i + 1]; $i += 2; continue }
        "--spec" { $spec = [string]$args[$i + 1]; $i += 2; continue }
        "--task" { $task = [string]$args[$i + 1]; $i += 2; continue }
        "--full" { $full = [string]$args[$i + 1]; $i += 2; continue }
        "--criteria" { $crit = $true; $i += 1; continue }
        "--all" { $all = $true; $i += 1; continue }
        "--hook" { $hook = $true; $i += 1; continue }
        "-h" { Show-Help; exit 0 }
        "--help" { Show-Help; exit 0 }
        default {
            if ($a.StartsWith("-")) { [Console]::Error.WriteLine("Bilinmeyen parametre: $a"); exit 2 }
            if ($arg -eq "") { $arg = $a; $i += 1 } else { [Console]::Error.WriteLine("Fazla argüman: $a"); exit 2 }
        }
    }
}
$cmds = @("new", "use", "status", "show", "check", "approve", "gate", "start", "verify", "done", "amend", "board", "close", "archive", "export")
if ($cmd -eq "" -or $cmd -eq "-h" -or $cmd -eq "--help" -or $cmd -eq "help") { Show-Help; exit 0 }
if ($cmds -cnotcontains $cmd) { [Console]::Error.WriteLine("Bilinmeyen komut: $cmd"); exit 2 }

if ($root -eq "") {
    if ((Split-Path -Leaf (Split-Path -Parent $scriptDir)) -eq ".olaf") {
        $root = (Resolve-Path (Join-Path $scriptDir "..\..")).Path
    } else {
        $d = (Get-Location).Path
        while ($d -and -not (Test-Path (Join-Path $d ".olaf"))) { $p = Split-Path -Parent $d; if ($p -eq $d -or -not $p) { break }; $d = $p }
        $root = $d
    }
}
if (-not (Test-Path -LiteralPath (Join-Path $root ".olaf"))) {
    if ($hook) { exit 0 }
    [Console]::Error.WriteLine("HATA: $root/.olaf bulunamadı (önce olaf-init)."); exit 2
}
$specs = Join-Path $root ".olaf/specs"
$today = Get-Date -Format "yyyy-MM-dd"
$stages = @("taslak", "gereksinim-onaylı", "tasarım-onaylı", "görev-onaylı", "uygulamada", "doğrulandı")
$placeholder = '<(kullanıcının yapabildiği şey|ne|neden|koşul|davranış|tablo/entity[^>]*|yapılacak iş|yazılabilecek dosyalar|test komutu ya da manuel|ne olunca bitmiş sayılır)>'

function Out-Line([string]$s) { [Console]::Out.Write($s + "`n") }
function Die([int]$code, [string]$msg) { [Console]::Error.WriteLine("HATA: $msg"); exit $code }
function Stage-No([string]$s) { $n = [array]::IndexOf($stages, $s); if ($n -lt 0) { return 0 }; return $n }
function Upper-Id([string]$s) { $s = ($s -replace '[`\s]', ''); if ($s.Length -eq 0) { return "" }; return $s.Substring(0, 1).ToUpperInvariant() + $s.Substring(1) }
function Read-Lines([string]$f) {
    if (-not (Test-Path -LiteralPath $f)) { return @() }
    $raw = [System.IO.File]::ReadAllText($f, $utf8)
    if ($raw.Length -eq 0) { return @() }
    $ls = @($raw -split "`n" | ForEach-Object { $_.TrimEnd("`r") })
    if ($raw.EndsWith("`n")) { if ($ls.Count -le 1) { return @() }; $ls = @($ls[0..($ls.Count - 2)]) }
    return $ls
}
function Write-Lines([string]$f, $lines) {
    $t = ""; if ($lines.Count -gt 0) { $t = ($lines -join "`n") + "`n" }
    [System.IO.File]::WriteAllText($f, $t, $utf8)
}
function Read-Active { $f = Join-Path $specs ".active"; if (-not (Test-Path -LiteralPath $f)) { return "" }; $l = @(Read-Lines $f); if ($l.Count -eq 0) { return "" }; return ($l[0] -replace '\s', '') }

# ---------------------------------------------------------------- aktif spec
if ($spec -eq "" -and $cmd -ne "new" -and $cmd -ne "use" -and $cmd -ne "archive") { $spec = Read-Active }
function Need-Spec {
    if ($script:spec -eq "") {
        if ($hook) { exit 0 }
        Die 2 "aktif spec yok. Yeni: olaf-spec new <ad>  ·  var olanlar: olaf-spec status --all"
    }
    $script:dir = Join-Path $specs $script:spec
    if (-not (Test-Path -LiteralPath $script:dir -PathType Container)) { if ($hook) { exit 0 }; Die 2 "spec bulunamadı: $($script:spec)" }
    $script:REQ = Join-Path $script:dir "requirements.md"; $script:DES = Join-Path $script:dir "design.md"
    $script:TSK = Join-Path $script:dir "tasks.md"; $script:DEC = Join-Path $script:dir "decisions.md"; $script:IDX = Join-Path $script:dir "_index.md"
}

# --------------------------------------------------------------- dosya yardımcıları
function Sec-List([string]$f) {
    $out = New-Object System.Collections.ArrayList
    $ls = @(Read-Lines $f)
    $id = ""; $s = 0
    for ($n = 1; $n -le $ls.Count; $n++) {
        $l = $ls[$n - 1]
        if ($l -cmatch '^#{1,3}[ \t]') {
            if ($id -ne "") { [void]$out.Add(@{ Id = $id; S = $s; E = $n - 1 }) }
            $id = ""
            if ($l -cmatch '^###[ \t]+(R-[0-9]+|D-[A-Za-z0-9_-]+|T-[0-9]+)([: \t]|$)') { $id = $Matches[1]; $s = $n }
        }
    }
    if ($id -ne "") { [void]$out.Add(@{ Id = $id; S = $s; E = $ls.Count }) }
    return $out
}
function File-Of([string]$id) {
    if ($id.StartsWith("R-")) { return $script:REQ }; if ($id.StartsWith("D-")) { return $script:DES }
    if ($id.StartsWith("T-")) { return $script:TSK }; if ($id.StartsWith("K-")) { return $script:DEC }; return ""
}
function Ids-Of([string]$f) { return @(@(Sec-List $f) | ForEach-Object { $_.Id }) }
# Bölüm metni (sondaki boş satırlar olmadan); yoksa $null
function Sec-Text([string]$id) {
    $f = File-Of $id; if ($f -eq "" -or -not (Test-Path -LiteralPath $f)) { return }
    $row = @(Sec-List $f) | Where-Object { $_.Id -ceq $id } | Select-Object -First 1
    if (-not $row) { return }
    $ls = @(Read-Lines $f)
    $e = $row.E
    while ($e -ge $row.S -and $ls[$e - 1] -match '^[ \t]*$') { $e-- }
    return @($ls[($row.S - 1)..($e - 1)])
}
function Field([string]$id, [string]$k) {
    $t = @(Sec-Text $id); if ($t.Count -eq 0) { return "" }
    foreach ($l in $t) { if ($l.StartsWith("- " + $k + ":")) { return $l.Substring($k.Length + 3).Trim(" ", "`t") } }
    return ""
}
function Title-Of([string]$id) { $t = @(Sec-Text $id); if ($t.Count -eq 0) { return "" }; return ($t[0] -replace '^###[ \t]+[^: \t]+:?[ \t]*', '') }
function Refs-Of([string]$id, [string]$k) {
    return @((Field $id $k) -split '[,;]' | ForEach-Object { $_ -replace '[`\s]', '' } | Where-Object { $_ -cmatch '^[RDT]-' })
}
function Set-Field([string]$id, [string]$k, [string]$v) {
    $row = @(Sec-List $script:TSK) | Where-Object { $_.Id -ceq $id } | Select-Object -First 1
    if (-not $row) { Die 2 "görev bulunamadı: $id" }
    $ls = @(Read-Lines $script:TSK)
    $hit = $false; $last = 0
    for ($n = $row.S; $n -le $row.E; $n++) {
        if ($ls[$n - 1].StartsWith("- " + $k + ":")) { $ls[$n - 1] = "- " + $k + ": " + $v; $hit = $true }
        if ($ls[$n - 1] -cmatch '^- [^:]+:') { $last = $n }
    }
    $out = New-Object System.Collections.Generic.List[string]
    $at = if ($last -gt 0) { $last } else { $row.S }
    for ($n = 1; $n -le $ls.Count; $n++) { $out.Add($ls[$n - 1]); if (-not $hit -and $n -eq $at) { $out.Add("- " + $k + ": " + $v) } }
    Write-Lines $script:TSK $out
}
function Idx-Get([string]$k) {
    foreach ($l in @(Read-Lines $script:IDX)) { if ($l.StartsWith("- " + $k + ":")) { return $l.Substring($k.Length + 3).TrimStart(" ", "`t") } }
    return ""
}
function Idx-Set([string]$k, [string]$v) {
    $ls = @(Read-Lines $script:IDX); $hit = $false
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($l in $ls) { if ($l.StartsWith("- " + $k + ":")) { $out.Add("- " + $k + ": " + $v); $hit = $true } else { $out.Add($l) } }
    if (-not $hit) { $out.Add("- " + $k + ": " + $v) }
    Write-Lines $script:IDX $out
}
function Sha12([string]$text) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $h = $sha.ComputeHash($utf8.GetBytes($text))
    return (($h | ForEach-Object { $_.ToString("x2") }) -join "").Substring(0, 12)
}
# Bölüm parmak izi (görevlerde Durum ve Sonuç satırları hariç)
function Sec-Hash([string]$id) {
    $t = @(@(Sec-Text $id) | ForEach-Object { $_ -replace '[ \t]*$', '' } | Where-Object { $_ -notmatch '^- (Durum|Sonuç):' })
    $s = ""; if ($t.Count -gt 0) { $s = ($t -join "`n") + "`n" }
    return Sha12 $s
}
function Approved-File([string]$name) { return (Join-Path $script:dir ".approved-$name") }
function Write-Approved([string]$f, [string]$name) {
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($id in @(Ids-Of $f)) { $out.Add("$id $(Sec-Hash $id)") }
    Write-Lines (Approved-File $name) $out
}
function Drift([string]$f, [string]$name) {
    $r = New-Object System.Collections.Generic.List[string]
    $af = Approved-File $name; if (-not (Test-Path -LiteralPath $af)) { return $r }
    $old = @{}; $order = @()
    foreach ($l in @(Read-Lines $af)) { $p = $l -split ' '; if ($p[0] -ne "") { $old[$p[0]] = $p[1]; $order += $p[0] } }
    $ids = @(Ids-Of $f)
    foreach ($id in $ids) {
        if (-not $old.ContainsKey($id)) { $r.Add("$id yeni") }
        elseif ((Sec-Hash $id) -ne $old[$id]) { $r.Add("$id değişti") }
    }
    foreach ($id in $order) { if ($ids -cnotcontains $id) { $r.Add("$id silindi") } }
    return $r
}
function All-Drift { return ((@(Drift $script:REQ "requirements") + @(Drift $script:DES "design") + @(Drift $script:TSK "tasks")) -join ", ") }
function Words([string]$id) { $n = 0; foreach ($l in @(Sec-Text $id)) { $n += @($l -split '[ \t]+' | Where-Object { $_ -ne "" }).Count }; return $n }
function Is-Done([string]$s) { return ($s -cmatch '^(Tamamland|Bitti|BİTTİ|Done|done)') }

function Next-Task {
    $act = Idx-Get "Aktif görev"
    if ($act -ne "" -and $act -ne "-") { if ((Field $act "Durum") -cmatch '^Sür') { return $act } }
    foreach ($t in @(Ids-Of $script:TSK)) {
        $st = Field $t "Durum"
        if (Is-Done $st) { continue }
        if ($st -cmatch '^(Bloke|Gözden)') { continue }
        $ok = $true
        foreach ($dep in @(Refs-Of $t "Bağımlılık")) { if (-not (Is-Done (Field $dep "Durum"))) { $ok = $false } }
        if ($ok) { return $t }
    }
    return ""
}
function Count-Tasks { $n = 0; $d = 0; foreach ($t in @(Ids-Of $script:TSK)) { $n++; if (Is-Done (Field $t "Durum")) { $d++ } }; return "$d/$n" }
function Has-Review { foreach ($t in @(Ids-Of $script:TSK)) { if ((Field $t "Durum") -cmatch '^Gözden') { return $true } }; return $false }

function Status-Line {
    $st = Idx-Get "Aşama"; if ($st -eq "") { $st = "taslak" }
    $line = "[olaf-spec] $($script:spec) · $st"
    switch -CaseSensitive ($st) {
        "taslak" { $line += " · sıradaki: gereksinimler (@ba) ve onay · koda geçme" }
        "gereksinim-onaylı" { $line += " · sıradaki: tasarım (@architect) ve onay · koda geçme" }
        "tasarım-onaylı" { $line += " · sıradaki: görevler (@pm) ve onay · koda geçme" }
        "doğrulandı" { $line += " · kapatıldı (arşiv: /olaf-compact)" }
        default {
            $nt = Next-Task
            $line += " · görevler $(Count-Tasks)"
            if ($nt -ne "") {
                $ag = Field $nt "Ajan"; $agp = ""; if ($ag -ne "") { $agp = " ($ag)" }
                $line += " · sıradaki $nt$agp · oku: olaf-spec show --task $nt"
            } elseif (Has-Review) { $line += " · görevler değişiklik onayı bekliyor (olaf-spec check)" }
            else { $line += " · açık görev yok (kapanış: olaf-spec close)" }
        }
    }
    $dr = All-Drift
    if ($dr -ne "") { $line += " · ⚠ onaydan sonra: $dr" }
    $pend = Idx-Get "Bekleyen değişiklik"
    if ($pend -ne "" -and $pend -ne "-") { $line += " · bekleyen değişiklik: $pend" }
    return $line
}

# ---------------------------------------------------------------------- komutlar
function Cmd-New {
    if ($arg -eq "") { Die 2 "spec adı gerekli: olaf-spec new <ad>" }
    if ($arg -cnotmatch '^[a-z0-9][a-z0-9-]{0,40}$') { Die 2 "spec adı küçük harf, rakam ve '-' olmalı (ör. sifre-sifirlama)." }
    $script:spec = $arg; $script:dir = Join-Path $specs $arg
    if (Test-Path -LiteralPath $script:dir) { Die 4 "spec zaten var: $arg (aktif yapmak için: olaf-spec use $arg)" }
    $tpl = Join-Path $root ".olaf/templates"
    if (-not (Test-Path -LiteralPath (Join-Path $tpl "spec-tasks-template.md"))) { $tpl = Join-Path $scriptDir "../templates" }
    if (-not (Test-Path -LiteralPath (Join-Path $tpl "spec-tasks-template.md"))) { Die 2 "spec şablonları bulunamadı (olaf-update çalıştırın)." }
    New-Item -ItemType Directory -Force -Path $script:dir | Out-Null
    $g = if ($goal -ne "") { $goal } else { "-" }
    foreach ($n in @("requirements", "design", "tasks", "decisions")) {
        $ls = @(Read-Lines (Join-Path $tpl "spec-$n-template.md") | ForEach-Object { $_.Replace("{{SPEC_NAME}}", $arg).Replace("{{SPEC_GOAL}}", $g) })
        Write-Lines (Join-Path $script:dir "$n.md") $ls
    }
    Write-Lines (Join-Path $script:dir "_index.md") @("# SPEC: $arg", "- Amaç: $g", "- Aşama: taslak", "- Aktif görev: -", "- Onay gereksinim: -", "- Onay tasarım: -", "- Onay görevler: -", "- Bekleyen değişiklik: -", "- Oluşturuldu: $today")
    Write-Lines (Join-Path $specs ".active") @($arg)
    Out-Line "✓ spec oluşturuldu: .olaf/specs/$arg/ (aktif). Sıradaki: @ba requirements.md yazar, sonra kullanıcı onayı."
}

function Cmd-Use {
    if ($arg -eq "") { Die 2 "spec adı gerekli." }
    if (-not (Test-Path -LiteralPath (Join-Path $specs $arg) -PathType Container)) { Die 2 "spec bulunamadı: $arg" }
    Write-Lines (Join-Path $specs ".active") @($arg); $script:spec = $arg; Need-Spec; Out-Line (Status-Line)
}

function Cmd-Status {
    if ($all) {
        $act = Read-Active; $n = 0
        if (Test-Path -LiteralPath $specs) {
            foreach ($d in (Get-ChildItem -LiteralPath $specs -Directory | Sort-Object Name)) {
                if (-not (Test-Path -LiteralPath (Join-Path $d.FullName "_index.md"))) { continue }
                $script:spec = $d.Name; Need-Spec; $n++
                $pre = if ($d.Name -eq $act) { "* " } else { "  " }
                Out-Line ($pre + ((Status-Line) -replace '^\[olaf-spec\] ', ''))
            }
        }
        if ($n -eq 0) { Out-Line "Spec yok. Yeni: olaf-spec new <ad>" }
        return
    }
    Need-Spec
    if ($hook -and (Idx-Get "Aşama") -eq "doğrulandı") { exit 0 }
    Out-Line (Status-Line)
}

function Print-Sec([string]$id) {
    Out-Line ""
    $t = @(Sec-Text $id)
    Out-Line ($t[0] -replace '^###', '##')
    for ($n = 1; $n -lt $t.Count; $n++) { Out-Line $t[$n] }
}

function Cmd-Show {
    Need-Spec
    if ($full -ne "") {
        if (@("requirements", "design", "tasks", "decisions") -cnotcontains $full) { Die 2 "--full requirements|design|tasks|decisions" }
        foreach ($l in @(Read-Lines (Join-Path $script:dir "$full.md"))) { Out-Line $l }
        return
    }
    if ($crit) {
        foreach ($id in @(Ids-Of $script:REQ)) {
            $t = @(Sec-Text $id)
            Out-Line ($t[0] -replace '^###', '##')
            $c = @($t | Where-Object { $_ -cmatch ('^- ' + [regex]::Escape($id) + '\.[0-9]+:') })
            if ($c.Count -eq 0) { Out-Line "(kabul kriteri yok)" } else { foreach ($l in $c) { Out-Line $l } }
        }
        return
    }
    if ($task -eq "" -and $arg -eq "") { Die 2 "show --task T-03 | show <R-02|R-02.1|D-api|T-03|K-01> | show --criteria | show --full <dosya>" }
    if ($task -eq "") {
        $id = Upper-Id $arg
        if ($id.StartsWith("K-")) {
            $k = @(@(Read-Lines $script:DEC) | Where-Object { $_ -cmatch ('^- ' + [regex]::Escape($id) + ':') })
            if ($k.Count -eq 0) { Die 2 "karar bulunamadı: $id" }
            foreach ($l in $k) { Out-Line $l }
        } elseif ($id -cmatch '^R-.*\.') {
            $base = $id.Substring(0, $id.IndexOf('.'))
            $t = @(Sec-Text $base); if ($t.Count -eq 0) { Die 2 "bulunamadı: $id" }
            Out-Line ($t[0] -replace '^###', '##')
            $c = @($t | Where-Object { $_ -cmatch ('^- ' + [regex]::Escape($id) + ':') })
            if ($c.Count -eq 0) { Die 2 "kriter bulunamadı: $id" }
            foreach ($l in $c) { Out-Line $l }
        } else {
            $t = @(Sec-Text $id); if ($t.Count -eq 0) { Die 2 "bölüm bulunamadı: $id" }
            Out-Line ($t[0] -replace '^###', '##')
            for ($n = 1; $n -lt $t.Count; $n++) { Out-Line $t[$n] }
        }
        return
    }
    $t = Upper-Id $task
    if (@(Sec-Text $t).Count -eq 0) { Die 2 "görev bulunamadı: $t" }
    $st = Idx-Get "Aşama"; if ($st -eq "") { $st = "taslak" }
    Out-Line "# $($script:spec) / $t (aşama: $st)"
    Print-Sec $t
    $refs = @()
    $short = @()
    foreach ($r in @(Refs-Of $t "Bağlı")) {
        $rt = @(Sec-Text $r)
        if ($rt.Count -eq 0) { Out-Line ""; Out-Line "## ${r}: (bulunamadı: olaf-spec check)"; continue }
        $refs += $r
        if ($r.StartsWith("R-")) {
            # Gereksinimde yalnızca başlık ve kabul kriterleri; açıklama metni istenirse ayrıca okunur
            $cp = '^- ' + [regex]::Escape($r) + '\.[0-9]+:'
            Out-Line ""; Out-Line ($rt[0] -replace '^###', '##')
            foreach ($l in $rt) { if ($l -cmatch $cp) { Out-Line $l } }
            $other = @($rt | Select-Object -Skip 1 | Where-Object { $_ -cnotmatch $cp -and $_ -notmatch '^\s*$' })
            if ($other.Count -gt 0) { $short += $r }
        } else { Print-Sec $r }
    }
    if (Test-Path -LiteralPath $script:DEC) {
        $k = @()
        foreach ($line in @(Read-Lines $script:DEC)) {
            if ($line -cnotmatch '^- K-[0-9]+:') { continue }
            foreach ($r in (@($t) + $refs)) {
                if ($line -cmatch ('(^|[^A-Za-z0-9_-])' + [regex]::Escape($r) + '([^A-Za-z0-9_.-]|$)')) { $k += $line; break }
            }
        }
        if ($k.Count -gt 0) { Out-Line ""; Out-Line "## Kararlar"; foreach ($l in $k) { Out-Line $l } }
    }
    $rest = @(@(Ids-Of $script:REQ) + @(Ids-Of $script:DES) | Where-Object { $refs -cnotcontains $_ })
    Out-Line ""
    if ($rest.Count -gt 0) { Out-Line "(okunmadı: $($rest -join ', ') · gerekirse yalnızca birini: olaf-spec show <ID>)" }
    if ($short.Count -gt 0) { Out-Line "(yalnızca kriterler gösterildi: $($short -join ', ') · açıklaması: olaf-spec show <R>)" }
}

# check: hataları ve uyarıları döndürür
function Get-Check {
    $errs = New-Object System.Collections.Generic.List[string]; $warns = New-Object System.Collections.Generic.List[string]
    foreach ($f in @($script:REQ, $script:DES, $script:TSK)) {
        foreach ($id in @(Ids-Of $f)) {
            if (@(@(Sec-Text $id) | Where-Object { $_ -cmatch $placeholder }).Count -gt 0) { $errs.Add("${id}: şablon metni duruyor (<…> alanlarını doldur)") }
        }
        $dup = @(@(Ids-Of $f) | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name } | Sort-Object)
        if ($dup.Count -gt 0) { $errs.Add("$(Split-Path -Leaf $f): aynı kimlik birden fazla: $($dup -join ',')") }
    }
    $st = Stage-No (Idx-Get "Aşama")
    if (@(Ids-Of $script:REQ).Count -eq 0) { $errs.Add("requirements.md: hiç R bölümü yok") }
    foreach ($id in @(Ids-Of $script:REQ)) {
        if (@(@(Sec-Text $id) | Where-Object { $_ -cmatch ('^- ' + [regex]::Escape($id) + '\.[0-9]+:') }).Count -eq 0) { $errs.Add("${id}: kabul kriteri yok (- $id.1: … OLDUĞUNDA … YAPMALI)") }
        $n = Words $id; if ($n -gt 150) { $warns.Add("${id}: $n kelime (sınır 150)") }
    }
    if ($st -ge 1 -and @(Ids-Of $script:DES).Count -eq 0) { $errs.Add("design.md: hiç D bölümü yok") }
    foreach ($id in @(Ids-Of $script:DES)) { $n = Words $id; if ($n -gt 400) { $warns.Add("${id}: $n kelime (sınır 400)") } }
    if ($st -ge 2 -and @(Ids-Of $script:TSK).Count -eq 0) { $errs.Add("tasks.md: hiç T bölümü yok") }
    foreach ($t in @(Ids-Of $script:TSK)) {
        if (@(@(Refs-Of $t "Bağlı") | Where-Object { $_ -cmatch '^R-' }).Count -eq 0) { $errs.Add("${t}: hiçbir gereksinime bağlı değil (- Bağlı: R-…)") }
        foreach ($r in (@(Refs-Of $t "Bağlı") + @(Refs-Of $t "Bağımlılık"))) { if (@(Sec-Text $r).Count -eq 0) { $errs.Add("${t}: kırık referans $r") } }
        if ((Field $t "Doğrulama") -eq "") { $warns.Add("${t}: Doğrulama alanı yok (komut ya da manuel)") }
        $n = Words $t; if ($n -gt 120) { $warns.Add("${t}: $n kelime (sınır 120)") }
        # show --task maliyeti (görev + bağlı bölümler, ~3,2 bayt = 1 token)
        $b = 0; foreach ($r in (@($t) + @(Refs-Of $t "Bağlı"))) { $x = @(Sec-Text $r); if ($x.Count -gt 0) { $b += $utf8.GetByteCount(($x -join "`n") + "`n") } }
        $n = [math]::Floor(($b * 10 + 16) / 32); if ($n -gt 800) { $warns.Add("${t}: show --task ~$n token (hedef 800): görevi böl ya da daha az bölüme bağla") }
    }
    if (@(Ids-Of $script:TSK).Count -gt 0) {
        $cov = @(); foreach ($t in @(Ids-Of $script:TSK)) { $cov += @(Refs-Of $t "Bağlı") }
        foreach ($id in @(Ids-Of $script:REQ)) { if ($cov -cnotcontains $id) { $errs.Add("${id}: hiçbir görev karşılamıyor") } }
    }
    $d = All-Drift
    if ($d -ne "") { $errs.Add("onaydan sonra değişti: $d (yalnızca bunları kullanıcıya göster, sonra olaf-spec approve)") }
    return @{ Errs = $errs; Warns = $warns }
}
function Cmd-Check {
    Need-Spec
    $c = Get-Check
    if ($c.Errs.Count -gt 0) {
        Out-Line "check $($script:spec): $($c.Errs.Count) sorun"
        foreach ($e in $c.Errs) { Out-Line "  ✗ $e" }; foreach ($w in $c.Warns) { Out-Line "  ⚠ $w" }
        exit 1
    }
    Out-Line "✓ check $($script:spec): sorun yok ($(@(Ids-Of $script:REQ).Count) R, $(@(Ids-Of $script:DES).Count) D, $(@(Ids-Of $script:TSK).Count) T)"
    foreach ($w in $c.Warns) { Out-Line "  ⚠ $w" }
}

function Approve-One([string]$what) {
    $st = Stage-No (Idx-Get "Aşama")
    switch ($what) {
        "requirements" {
            Write-Approved $script:REQ "requirements"; Idx-Set "Onay gereksinim" $today
            if ($st -lt 1) { Idx-Set "Aşama" "gereksinim-onaylı" }
            Out-Line "✓ gereksinimler onaylandı ($(@(Ids-Of $script:REQ) -join ', '))"
        }
        "design" {
            if (@(Ids-Of $script:DES).Count -eq 0) { Die 1 "design.md: hiç D bölümü yok." }
            Write-Approved $script:DES "design"; Idx-Set "Onay tasarım" $today
            if ($st -lt 2) { Idx-Set "Aşama" "tasarım-onaylı" }
            Out-Line "✓ tasarım onaylandı ($(@(Ids-Of $script:DES) -join ', '))"
        }
        "tasks" {
            Write-Approved $script:TSK "tasks"; Idx-Set "Onay görevler" $today
            if ($st -lt 3) { Idx-Set "Aşama" "görev-onaylı" }
            Out-Line "✓ görevler onaylandı ($(@(Ids-Of $script:TSK).Count) görev). Ajanlar koda geçebilir: olaf-spec board ve olaf-spec start <T>"
        }
    }
}

function Cmd-Approve {
    Need-Spec
    $what = @(); if ($arg -ne "") { $what = @($arg) }
    $st = Stage-No (Idx-Get "Aşama")
    if ($what.Count -eq 0) {
        if ($st -eq 0) { $what = @("requirements") } elseif ($st -eq 1) { $what = @("design") } elseif ($st -eq 2) { $what = @("tasks") }
        else {
            if (@(Drift $script:REQ "requirements").Count -gt 0) { $what += "requirements" }
            if (@(Drift $script:DES "design").Count -gt 0) { $what += "design" }
            if (@(Drift $script:TSK "tasks").Count -gt 0) { $what += "tasks" }
            if ($what.Count -eq 0) {
                $pend = Idx-Get "Bekleyen değişiklik"
                if ($pend -eq "" -or $pend -eq "-") { Out-Line "Onay bekleyen değişiklik yok."; return }
                Out-Line "✓ bekleyen değişiklik metin değişmeden onaylandı."
            }
        }
    }
    if ($what.Count -eq 1 -and $what[0] -eq "all") { $what = @("requirements", "design", "tasks") }
    foreach ($w in $what) { if (@("requirements", "design", "tasks") -cnotcontains $w) { Die 2 "approve requirements|design|tasks|all" } }
    $prev = ""
    foreach ($w in $what) {
        if ($w -eq "design" -and -not (Test-Path -LiteralPath (Approved-File "requirements")) -and $prev -ne "requirements") { Die 4 "önce gereksinimler onaylanmalı." }
        if ($w -eq "tasks" -and -not (Test-Path -LiteralPath (Approved-File "design")) -and $prev -ne "design") { Die 4 "önce tasarım onaylanmalı." }
        $prev = $w
    }
    $errs = (Get-Check).Errs
    foreach ($w in $what) {
        $pat = switch ($w) { "requirements" { '^(R-|requirements)' } "design" { '^(D-|design)' } "tasks" { '^(T-|tasks|R-[0-9]+: hiçbir görev)' } }
        $bad = @($errs | Where-Object { $_ -cmatch $pat })
        if ($bad.Count -gt 0) {
            foreach ($b in $bad) { [Console]::Error.WriteLine("  ✗ $b") }
            Die 1 "$w onaylanamadı: önce yukarıdaki sorunları düzelt."
        }
        Approve-One $w
    }
    if ((Stage-No (Idx-Get "Aşama")) -ge 3 -and (All-Drift) -eq "") {
        foreach ($t in @(Ids-Of $script:TSK)) { if ((Field $t "Durum") -cmatch '^Gözden') { Set-Field $t "Durum" "Bekliyor" } }
        Idx-Set "Bekleyen değişiklik" "-"
    }
}

function Gate-Message {
    $st = Stage-No (Idx-Get "Aşama"); $d = All-Drift
    if ($st -lt 3) { return "✗ kapı kapalı: aşama $(Idx-Get 'Aşama'). Görevler onaylanmadan kod yazılmaz." }
    if ($d -ne "") { return "✗ kapı kapalı: onaydan sonra değişti: $d. Kullanıcı onayı gerekli (olaf-spec approve)." }
    return ""
}
function Cmd-Gate { Need-Spec; $m = Gate-Message; if ($m -ne "") { Out-Line $m; exit 5 }; Out-Line "✓ kapı açık: $($script:spec) görevleri onaylı." }
function Require-Gate { $m = Gate-Message; if ($m -ne "") { Out-Line $m; exit 5 } }

function Board-Id([string]$t) { return ("$($script:spec)-$t").ToUpperInvariant() }
function Invoke-Board([string[]]$bargs) {
    $b = Join-Path $root ".olaf/scripts/olaf-board.ps1"; if (-not (Test-Path -LiteralPath $b)) { $b = Join-Path $scriptDir "olaf-board.ps1" }
    $exe = (Get-Process -Id $PID).Path
    $old = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try { & $exe -NoProfile -ExecutionPolicy Bypass -File $b @bargs --root $root *> $null; $rc = $LASTEXITCODE } finally { $ErrorActionPreference = $old }
    return $rc
}
function Board-Sync([string]$op, [string]$t, [string[]]$extra) {
    $sp = Join-Path $root ".olaf/memory/active-sprint.md"
    if (-not (Test-Path -LiteralPath $sp)) { return }
    if (-not ([System.IO.File]::ReadAllText($sp, $utf8).Contains((Board-Id $t)))) { return }
    [void](Invoke-Board (@($op, (Board-Id $t)) + $extra))
}

function Find-Task([string]$what) {
    $t = Upper-Id $arg; if ($t -eq "") { Die 2 "görev gerekli: olaf-spec $what T-03" }
    if (@(Sec-Text $t).Count -eq 0) { Die 2 "görev bulunamadı: $t" }
    return $t
}

function Cmd-Start {
    Need-Spec
    $t = Find-Task "start"
    Require-Gate
    if ((Field $t "Durum") -cmatch '^Gözden') { Die 5 "$t değişiklik onayı bekliyor ($(Idx-Get 'Bekleyen değişiklik')): önce kullanıcı onayı (olaf-spec approve)." }
    foreach ($dep in @(Refs-Of $t "Bağımlılık")) { if (-not (Is-Done (Field $dep "Durum"))) { Die 4 "$t için önce $dep bitmeli." } }
    Set-Field $t "Durum" "Sürüyor"
    Idx-Set "Aktif görev" $t; Idx-Set "Aşama" "uygulamada"
    Board-Sync "claim" $t @("--agent", ((Field $t "Ajan") -replace '[@`\s]', ''))
    Out-Line "✓ $t başladı. Bağlam: olaf-spec show --task $t"
}

function Finish-Task([string]$t, [string]$result) {
    Set-Field $t "Sonuç" $result
    Set-Field $t "Durum" "Tamamlandı"
    Board-Sync "done" $t @()
    $nt = Next-Task
    if ($nt -ne "") { Idx-Set "Aktif görev" $nt } else { Idx-Set "Aktif görev" "-" }
    if ($nt -ne "") { Out-Line "✓ $t tamamlandı. Sıradaki: $nt (olaf-spec show --task $nt)" }
    else { Out-Line "✓ $t tamamlandı."; Out-Line "Tüm görevler bitti: @qa kabul kriterlerini doğrulasın (olaf-spec show --criteria), sonra olaf-spec close." }
}

function Short-Head {
    $old = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try { $h = & git -C $root rev-parse --short HEAD 2> $null; if ($LASTEXITCODE -eq 0 -and $h) { return ([string]$h).Trim() } } catch {} finally { $ErrorActionPreference = $old }
    return "-"
}
function Is-Manual([string]$c) { return ($c -eq "" -or $c -eq "-" -or $c -cmatch '^(manuel|Manuel)') }

function Cmd-Verify {
    Need-Spec
    $t = Find-Task "verify"
    Require-Gate
    $c = Field $t "Doğrulama"
    if (Is-Manual $c) { Die 4 "$t için doğrulama komutu yok: olaf-spec done $t --note `"nasıl doğrulandı`"" }
    $old = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    Push-Location -LiteralPath $root
    try {
        if ($env:OS -eq "Windows_NT") { $out = & $env:ComSpec /d /c $c 2>&1 } else { $out = & bash -c $c 2>&1 }
        $rc = $LASTEXITCODE
    } finally { Pop-Location; $ErrorActionPreference = $old }
    if ($rc -ne 0) {
        Out-Line "✗ $t doğrulanamadı: '$c' çıkış $rc. Son satırlar:"
        $ls = @($out | ForEach-Object { "$_" })
        if ($ls.Count -gt 15) { $ls = $ls[($ls.Count - 15)..($ls.Count - 1)] }
        foreach ($l in $ls) { Out-Line $l }
        Set-Field $t "Sonuç" "✗ $today $(Short-Head) ($c)"
        exit 6
    }
    Finish-Task $t "✓ $today $(Short-Head) ($c)"
}

function Cmd-Done {
    Need-Spec
    $t = Find-Task "done"
    Require-Gate
    $c = Field $t "Doğrulama"
    if (-not (Is-Manual $c)) { Die 4 "$t doğrulama komutuyla biter: olaf-spec verify $t" }
    if ($note -eq "") { Die 2 "--note `"nasıl doğrulandı`" gerekli." }
    Finish-Task $t "✓ $today manuel: $($note -replace "`r?`n", ' ')"
}

function Cmd-Amend {
    Need-Spec
    $id = Upper-Id $arg
    if ($id -cnotmatch '^(R|D)-') { Die 2 "amend <R-02|D-api>" }
    if (@(Sec-Text $id).Count -eq 0) { Die 2 "bölüm bulunamadı: $id (yeni bölüm eklemek için doğrudan yaz; check 'yeni' olarak gösterir)" }
    $n = 0
    foreach ($t in @(Ids-Of $script:TSK)) { if (@(Refs-Of $t "Bağlı") -ccontains $id) { Set-Field $t "Durum" "Gözden geçir"; $n++ } }
    $cur = Idx-Get "Bekleyen değişiklik"
    if ($cur -eq "" -or $cur -eq "-") { $cur = $id } elseif (-not ($cur.StartsWith($id) -or $cur.Contains(" $id"))) { $cur = "$cur, $id" }
    Idx-Set "Bekleyen değişiklik" $cur
    $np = ""; if ($note -ne "") { $np = " Not: $note" }
    Out-Line "✓ $id değişikliğe açıldı; $n bağlı görev 'Gözden geçir'.$np"
    Out-Line "Sıradaki: $id bölümünü düzenle, kullanıcıya yalnızca bu bölümü göster (olaf-spec show $id), onayla: olaf-spec approve"
}

function Cmd-Board {
    Need-Spec
    Require-Gate
    $sp = Join-Path $root ".olaf/memory/active-sprint.md"
    if (-not (Test-Path -LiteralPath $sp)) { Die 2 ".olaf/memory/active-sprint.md yok." }
    $n = 0
    foreach ($t in @(Ids-Of $script:TSK)) {
        if (Is-Done (Field $t "Durum")) { continue }
        if ([System.IO.File]::ReadAllText($sp, $utf8).Contains((Board-Id $t))) { continue }
        $deps = (@(Refs-Of $t "Bağımlılık") | ForEach-Object { Board-Id $_ }) -join ","
        if ($deps -eq "") { $deps = "-" }
        $ag = (Field $t "Ajan") -replace '[@`\s]', ''; if ($ag -eq "") { $ag = "pm" }
        [void](Invoke-Board @("add", (Board-Id $t), "--agent", $ag, "--desc", "spec:$($script:spec) $t $(Title-Of $t)", "--deps", $deps, "--lane", "spec:$($script:spec)"))
        $n++
    }
    Out-Line "✓ panoya $n görev eklendi (kimlik: $(Board-Id 'T-NN')). Tek doğru kaynak tasks.md: görevleri olaf-spec start/verify/done ile ilerlet."
}

function Clear-Active-If([string]$s) {
    $f = Join-Path $specs ".active"
    if ((Read-Active) -eq $s) { Remove-Item -LiteralPath $f -Force }
}

function Cmd-Close {
    Need-Spec
    Require-Gate
    $open = @(); foreach ($t in @(Ids-Of $script:TSK)) { if (-not (Is-Done (Field $t "Durum"))) { $open += $t } }
    if ($open.Count -gt 0) { Die 4 "bitmemiş görevler: $($open -join ' ')" }
    $vf = Join-Path $script:dir "dogrulama.md"; $vl = @(Read-Lines $vf)
    $miss = @()
    foreach ($id in @(Ids-Of $script:REQ)) {
        foreach ($l in @(Sec-Text $id)) {
            if ($l -cmatch ('^- (' + [regex]::Escape($id) + '\.[0-9]+):')) {
                $c = $Matches[1]
                if (@($vl | Where-Object { $_ -cmatch ('^- ' + [regex]::Escape($c) + ':.*✓') }).Count -eq 0) { $miss += $c }
            }
        }
    }
    if ($miss.Count -gt 0) {
        Out-Line "✗ doğrulanmamış kabul kriterleri: $($miss -join ' ')"
        Out-Line "@qa .olaf/specs/$($script:spec)/dogrulama.md dosyasına her kriter için bir satır yazar: '- R-01.1: ✓ <test ya da kanıt>'"
        exit 4
    }
    Idx-Set "Aşama" "doğrulandı"; Idx-Set "Aktif görev" "-"
    Clear-Active-If $script:spec
    Out-Line "✓ $($script:spec) kapatıldı (tüm görevler bitti, tüm kriterler doğrulandı). Arşiv: /olaf-compact ya da olaf-spec archive"
}

function Cmd-Archive {
    $n = 0
    $arch = Join-Path $specs "archive"
    New-Item -ItemType Directory -Force -Path $arch | Out-Null
    foreach ($d in (Get-ChildItem -LiteralPath $specs -Directory | Sort-Object Name)) {
        if ($d.Name -eq "archive" -or -not (Test-Path -LiteralPath (Join-Path $d.FullName "_index.md"))) { continue }
        $script:spec = $d.Name; Need-Spec
        if ((Idx-Get "Aşama") -ne "doğrulandı") { continue }
        Move-Item -LiteralPath $script:dir -Destination (Join-Path $arch "$today-$($d.Name)"); $n++
        Clear-Active-If $d.Name
    }
    Out-Line "✓ $n spec arşivlendi (.olaf/specs/archive/)."
}

function Cmd-Export {
    Need-Spec
    $out = Join-Path $root "docs/specs/$($script:spec)"
    New-Item -ItemType Directory -Force -Path $out | Out-Null
    foreach ($n in @("requirements", "design", "tasks", "decisions", "dogrulama")) {
        $f = Join-Path $script:dir "$n.md"; if (Test-Path -LiteralPath $f) { Copy-Item -LiteralPath $f -Destination (Join-Path $out "$n.md") -Force }
    }
    Out-Line "✓ docs/specs/$($script:spec)/ yazıldı. Bu klasör projenin parçasıdır ve git'e girer; Olaf orayı okumaz, kaynak .olaf/specs/$($script:spec)/."
}

switch -CaseSensitive ($cmd) {
    "new" { Cmd-New }
    "use" { Cmd-Use }
    "status" { Cmd-Status }
    "show" { Cmd-Show }
    "check" { Cmd-Check }
    "approve" { Cmd-Approve }
    "gate" { Cmd-Gate }
    "start" { Cmd-Start }
    "verify" { Cmd-Verify }
    "done" { Cmd-Done }
    "amend" { Cmd-Amend }
    "board" { Cmd-Board }
    "close" { Cmd-Close }
    "archive" { Cmd-Archive }
    "export" { Cmd-Export }
}
exit 0
