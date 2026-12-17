# ==============================================================================
# AI OLAF TEAM - Ortak Görev Panosu (olaf-board)
# ==============================================================================
# Paralel çalışan ajanların aynı görevi iki kez almasını engeller ve işi birbirine
# devretmesini sağlar. Ayrı bir dosya yoktur: .olaf\memory\active-sprint.md içindeki
# "## KEY: task-board" tablosu tek doğru kaynaktır. Çıktı kısadır (az token).
#
# Kullanım:  .olaf\scripts\olaf-board.ps1 <komut> [seçenekler]
#   list    [--agent X] [--all]          açık görevler (--all: bitenler dahil)
#   next    --agent X                    X'in şimdi başlayabileceği görevler
#   claim   TASK-ID --agent X [--force]  görevi al (başkası aldıysa hata 3)
#   done    TASK-ID [--output yol]       bitir; kilidi açılan görevleri yazar
#   handoff TASK-ID --to Y [--note "…"]  görevi Y'ye devret (Bekliyor)
#   block   TASK-ID --note "…"           görevi Bloke işaretle
#   add     TASK-ID --agent X --desc "…" [--deps "TASK-01,TASK-02"] [--lane "Faz 1"] [--mode Paralel]
#   Ortak: [--root <proje>]
# Çıkış kodları: 0 tamam, 2 kullanım hatası, 3 görev başkasında/bitmiş, 4 bağımlılık bitmemiş
# ==============================================================================
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
function Show-Help { Get-Content -LiteralPath $MyInvocation.ScriptName -Encoding UTF8 | Select-Object -Skip 1 -First 19 | ForEach-Object { $_ }; }
$cmd = ""; $id = ""; $agent = ""; $to = ""; $note = ""; $output = ""; $desc = ""; $deps = "-"; $lane = "-"; $mode = "Paralel"; $root = ""; $all = $false; $force = $false
if ($args.Count -gt 0) { $cmd = [string]$args[0] }
$i = 1
while ($i -lt $args.Count) {
    $a = [string]$args[$i]
    switch -CaseSensitive ($a) {
        "--agent" { $agent = [string]$args[$i + 1]; $i += 2; continue }
        "--to" { $to = [string]$args[$i + 1]; $i += 2; continue }
        "--note" { $note = [string]$args[$i + 1]; $i += 2; continue }
        "--output" { $output = [string]$args[$i + 1]; $i += 2; continue }
        "--desc" { $desc = [string]$args[$i + 1]; $i += 2; continue }
        "--deps" { $deps = [string]$args[$i + 1]; $i += 2; continue }
        "--lane" { $lane = [string]$args[$i + 1]; $i += 2; continue }
        "--mode" { $mode = [string]$args[$i + 1]; $i += 2; continue }
        "--root" { $root = [string]$args[$i + 1]; $i += 2; continue }
        "--all" { $all = $true; $i += 1; continue }
        "--force" { $force = $true; $i += 1; continue }
        default {
            if ($a.StartsWith("-")) { [Console]::Error.WriteLine("Bilinmeyen parametre: $a"); exit 2 }
            if ($id -eq "") { $id = $a; $i += 1 } else { [Console]::Error.WriteLine("Fazla argüman: $a"); exit 2 }
        }
    }
}
$cmds = @("list", "next", "claim", "done", "handoff", "block", "add")
if ($cmd -eq "" -or $cmd -eq "-h" -or $cmd -eq "--help" -or $cmd -eq "help") { Show-Help; exit 0 }
if ($cmds -notcontains $cmd) { [Console]::Error.WriteLine("Bilinmeyen komut: $cmd"); exit 2 }

if ($root -eq "") {
    if ((Split-Path -Leaf (Split-Path -Parent $scriptDir)) -eq ".olaf") {
        $root = (Resolve-Path (Join-Path $scriptDir "..\..")).Path
    } else {
        $d = (Get-Location).Path
        while ($d -and -not (Test-Path (Join-Path $d ".olaf/memory"))) { $p = Split-Path -Parent $d; if ($p -eq $d) { break }; $d = $p }
        $root = $d
    }
}
$sprint = Join-Path $root ".olaf/memory/active-sprint.md"
if (-not (Test-Path -LiteralPath $sprint)) { [Console]::Error.WriteLine("HATA: $sprint bulunamadı (önce olaf-init / @pm planı)."); exit 2 }

function Clean([string]$s) { return ($s -replace '[`@|]', '').Trim() }
$id = (Clean $id).ToUpperInvariant()
$agent = Clean $agent; $to = Clean $to
$note = $note -replace '\|', '/' -replace "`r?`n", ' '
$desc = $desc -replace '\|', '/' -replace "`r?`n", ' '
$deps = (Clean $deps).ToUpperInvariant(); if ($deps -eq "") { $deps = "-" }
$today = Get-Date -Format "yyyy-MM-dd"

function Need([string]$v, [string]$what) { if ($v -eq "") { [Console]::Error.WriteLine("HATA: $what gerekli."); exit 2 } }
function Bare([string]$s) { return ($s.Trim() -replace '[`@]', '').Trim() }
function Get-Class([string]$s) {
    if ($s -cmatch 'Tamamland|TAMAMLAND|Bitti|BİTTİ|✅|[Dd]one') { return "done" }
    if ($s -cmatch 'S(ü|u)r(ü|u)yor|SÜRÜYOR|Devam|DEVAM|[Ii]n ?[Pp]rogress') { return "doing" }
    if ($s -cmatch 'Bloke|BLOKE|[Bb]locked') { return "blocked" }
    return "wait"
}
function Test-Row([string]$l) { return ($l -match '^\|') -and ($l -notmatch '^\|[ :|-]+\|?[ \t]*$') -and ($l -notmatch 'Görev ID') }

$locked = $false
if ($cmd -ne "list" -and $cmd -ne "next") {
    Need $id "Görev kimliği (TASK-ID)"
    switch ($cmd) {
        "claim" { Need $agent "--agent" }
        "handoff" { Need $to "--to" }
        "block" { Need $note "--note" }
        "add" { Need $agent "--agent"; Need $desc "--desc" }
    }
    if ($cmd -eq "done" -and $output -eq "" -and (Test-Path -LiteralPath (Join-Path $root ".olaf/outputs/$id-output.md"))) { $output = ".olaf/outputs/$id-output.md" }
    # Kilit (bash sürümüyle ortak): .olaf/memory/.board.lock
    $lock = Join-Path $root ".olaf/memory/.board.lock"
    $tries = 0
    while ($true) {
        # New-Item önce "var mı" diye bakıp sonra oluşturur; iki süreç aynı anda girerse ikisi de başarılı
        # sayılabilir. Kilidi asıl veren, klasörün içindeki 'owner' dosyasının CreateNew ile (atomik) açılmasıdır.
        try {
            New-Item -ItemType Directory -Path $lock -ErrorAction Stop | Out-Null
            ([System.IO.File]::Open((Join-Path $lock "owner"), [System.IO.FileMode]::CreateNew)).Dispose()
            break
        } catch {
            $tries++
            if ($tries -ge 50) {
                if ((Test-Path $lock) -and ((Get-Date) - (Get-Item $lock).LastWriteTime).TotalSeconds -gt 30) { Remove-Item -LiteralPath $lock -Force -Recurse -ErrorAction SilentlyContinue; $tries = 0; continue }
                [Console]::Error.WriteLine("HATA: pano kilitli ($lock). Biraz sonra tekrar deneyin."); exit 5
            }
            Start-Sleep -Milliseconds 100
        }
    }
    $locked = $true
}
try {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $raw = [System.IO.File]::ReadAllText($sprint, $utf8)
    $hadFinalNl = $raw.EndsWith("`n")
    $lines = [System.Collections.Generic.List[string]]::new()
    foreach ($l in ($raw -split "`r?`n")) { $lines.Add($l) }
    if ($hadFinalNl) { $lines.RemoveAt($lines.Count - 1) }

    # Tablo okuma
    $order = [System.Collections.Generic.List[string]]::new()
    $Board = @{}
    $inb = $false
    foreach ($l in $lines) {
        if ($l -match '^## KEY: ') { $inb = ($l -match '^## KEY: task-board') }
        if ($inb -and (Test-Row $l)) {
            $c = $l.Split('|')
            $tid = if ($c.Count -gt 2) { (Bare $c[2]).ToUpperInvariant() } else { "" }
            if ($tid -ne "" -and -not $Board.ContainsKey($tid)) {
                $get = { param($n) if ($c.Count -gt $n) { $c[$n].Trim() } else { "" } }
                $order.Add($tid)
                $Board[$tid] = @{ lane = (& $get 1); desc = (& $get 3); agent = (Bare (& $get 4)); dep = (Bare (& $get 5)).ToUpperInvariant(); mode = (& $get 6); st = (& $get 7); out = (& $get 8); cl = (Get-Class (& $get 7)) }
            }
        }
    }
    function Get-DepList([string]$dep) { if ($dep -eq "" -or $dep -eq "-") { return @() }; return @($dep -split '[ ,;]+' | Where-Object { $_ -ne "" -and $_ -ne "-" }) }
    function Get-Unmet([string]$tid) {
        $r = @()
        foreach ($d in (Get-DepList $Board[$tid].dep)) { if ($Board.ContainsKey($d) -and $Board[$d].cl -ne "done") { $r += $d } }
        return ($r -join ",")
    }
    function Show-Task([string]$tid) { $t = $Board[$tid]; $dp = if ($t.dep -eq "") { "-" } else { $t.dep }; return ("{0} | {1} | @{2} | dep: {3} | {4}" -f $tid, $t.st, $t.agent, $dp, $t.desc) }
    if ($cmd -eq "list" -or $cmd -eq "next") {
        if ($cmd -eq "next") { Need $agent "--agent" }
        $shown = 0
        foreach ($tid in $order) {
            $t = $Board[$tid]
            if ($agent -ne "" -and $t.agent -ne $agent) { continue }
            if ($cmd -eq "list") { if (-not $all -and $t.cl -eq "done") { continue }; Write-Output (Show-Task $tid); $shown++ }
            elseif ($t.cl -eq "wait" -and (Get-Unmet $tid) -eq "") { Write-Output (Show-Task $tid); $shown++ }
        }
        if ($shown -eq 0) { if ($cmd -eq "next") { Write-Output "Hazır görev yok." } else { Write-Output "Görev yok." } }
        exit 0
    }

    $err = ""; $code = 0
    if ($cmd -eq "add") { if ($Board.ContainsKey($id)) { $err = "$id zaten panoda."; $code = 2 } }
    elseif (-not $Board.ContainsKey($id)) { $err = "$id panoda yok."; $code = 2 }
    elseif ($cmd -eq "claim") {
        $t = $Board[$id]
        if ($t.cl -eq "done") { $err = "$id zaten tamamlanmış."; $code = 3 }
        elseif ($t.cl -eq "doing" -and $t.agent -ne $agent -and -not $force) { $err = "$id zaten @$($t.agent) tarafından alınmış."; $code = 3 }
        elseif ((Get-Unmet $id) -ne "" -and -not $force) { $err = "$id bekliyor, bitmemiş bağımlılık: $(Get-Unmet $id)"; $code = 4 }
    }
    if ($code -ne 0) { [Console]::Error.WriteLine("HATA: $err"); exit $code }

    function Format-Row($l, $i2, $d, $a2, $dp, $m, $s, $o) { return "| $l | ``$i2`` | $d | ``@$a2`` | $dp | $m | $s | $o |" }
    function Format-Deps([string]$s) { if ($s -eq "" -or $s -eq "-") { return "-" }; return ((@($s -split '[ ,;]+' | Where-Object { $_ -ne "" }) | ForEach-Object { "``$_``" }) -join ", ") }

    $inb = $false; $inn = $false; $lastrow = -1; $lastnote = -1; $ph = -1
    for ($k = 0; $k -lt $lines.Count; $k++) {
        $l = $lines[$k]
        if ($l -match '^## KEY: ') { $inb = ($l -match '^## KEY: task-board'); $inn = ($l -match '^## KEY: communication-notes'); if ($inn) { $lastnote = $k } }
        if ($inb -and $l -match '^\|') { $lastrow = $k }
        if ($inn -and $l -match '^- ') { $lastnote = $k; if ($l -match '^- *-? *$') { $ph = $k } }
    }
    $notes = ($cmd -eq "handoff" -or $cmd -eq "block") -and $note -ne ""
    $noteline = ""
    if ($cmd -eq "handoff") { $noteline = "- $today ${id}: @$($Board[$id].agent) → @$to" + $(if ($note -ne "") { ": $note" } else { "" }) }
    if ($cmd -eq "block") { $noteline = "- $today $id BLOKE (@$($Board[$id].agent)): $note" }

    $outL = [System.Collections.Generic.List[string]]::new()
    $inb = $false; $noted = $false; $added = $false
    for ($k = 0; $k -lt $lines.Count; $k++) {
        $l = $lines[$k]
        if ($l -match '^## KEY: ') { $inb = ($l -match '^## KEY: task-board') }
        if ($inb -and (Test-Row $l)) {
            $c = $l.Split('|')
            if ($c.Count -gt 2 -and (Bare $c[2]).ToUpperInvariant() -eq $id) {
                $t = $Board[$id]; $a2 = $t.agent; $s = $t.st; $o = $t.out; $dp = if ($c.Count -gt 5) { $c[5].Trim() } else { "" }
                switch ($cmd) {
                    "claim" { $a2 = $agent; $s = "Sürüyor" }
                    "done" { $s = "Tamamlandı"; if ($output -ne "") { $o = "``$output``" } }
                    "handoff" { $a2 = $to; $s = "Bekliyor" }
                    "block" { $s = "Bloke" }
                }
                $l = Format-Row $t.lane $id $t.desc $a2 $dp $t.mode $s $o
            }
        }
        if ($notes -and $ph -eq $k) { $outL.Add($noteline); $noted = $true; continue }
        $outL.Add($l)
        if ($notes -and -not $noted -and $ph -lt 0 -and $k -eq $lastnote) { $outL.Add($noteline); $noted = $true }
        if ($cmd -eq "add" -and $k -eq $lastrow) { $outL.Add((Format-Row $lane $id $desc $agent (Format-Deps $deps) $mode "Bekliyor" "-")); $added = $true }
    }
    if ($notes -and -not $noted) { $outL.Add(""); $outL.Add("## KEY: communication-notes"); $outL.Add($noteline) }
    if ($cmd -eq "add" -and -not $added) {
        $outL.Add(""); $outL.Add("## KEY: task-board")
        $outL.Add("| Kulvar / Faz | Görev ID | Açıklama | Ajan | Bağımlılık | Mod | Durum | Çıktı |")
        $outL.Add("| :--- | :--- | :--- | :--- | :--- | :--- | :---: | :--- |")
        $outL.Add((Format-Row $lane $id $desc $agent (Format-Deps $deps) $mode "Bekliyor" "-"))
    }
    $text = ($outL -join "`n") + "`n"
    [System.IO.File]::WriteAllText($sprint, $text, $utf8)

    switch ($cmd) {
        "claim" { Write-Output "$id → @$agent (Sürüyor)" }
        "handoff" { Write-Output "$id → @$to (Bekliyor)" }
        "block" { Write-Output "$id → Bloke" }
        "add" { Write-Output "$id eklendi (@$agent, Bekliyor)" }
        "done" {
            Write-Output "$id → Tamamlandı"
            $Board[$id].cl = "done"
            foreach ($tid in $order) {
                $t = $Board[$tid]
                if ($t.cl -ne "wait" -or (Get-Unmet $tid) -ne "") { continue }
                if ((Get-DepList $t.dep) -notcontains $id) { continue }
                Write-Output "Kilidi açıldı: $tid @$($t.agent) | $($t.desc)"
            }
        }
    }
} finally {
    if ($locked) { Remove-Item -LiteralPath $lock -Force -Recurse -ErrorAction SilentlyContinue }
}
