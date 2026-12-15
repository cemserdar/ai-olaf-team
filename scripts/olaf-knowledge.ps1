# ==============================================================================
# AI OLAF TEAM - Projeler Arası Ortak Bilgi (olaf-knowledge)
# ==============================================================================
# Bir projede öğrenilen ve başka projelerde de işe yarayacak dersleri proje
# dışında, kullanıcının ana klasöründe saklar: ~\.olaf\knowledge\<konu>.md
# (OLAF_HOME ile değiştirilebilir). Proje kapansa da bilgi kalır.
# Dosyalar "## KEY: <anahtar>" bölümlerinden oluşur; ajan tam dosyayı değil
# yalnızca aradığı bölümü okur (az token).
#
# Kullanım:  olaf-knowledge <komut> ...
#   search  <kelime...>                 bölümlerde ara (tüm kelimeler; en çok 10 sonuç)
#   get     <konu> [anahtar]            bölümü yazdır (anahtar yoksa anahtar listesi)
#   add     <konu> <anahtar> --text "…" [--tags a,b]   ekle / güncelle
#   promote <ajan> <bölüm> [--topic konu] [--key anahtar]
#           projedeki .olaf\learned-skills\<ajan>-skills.md bölümünü ortak bilgiye kopyalar
#   list                                konular ve bölüm sayıları
#   rm      <konu> <anahtar>            bölümü sil
#   Ortak: [--root <proje>] (promote ve kaynak etiketi için)
# ==============================================================================
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$utf8 = New-Object System.Text.UTF8Encoding($false)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$olafHome = if ($env:OLAF_HOME) { $env:OLAF_HOME } else { Join-Path $HOME ".olaf" }
$kdir = Join-Path $olafHome "knowledge"
$cmd = ""; if ($args.Count -gt 0) { $cmd = [string]$args[0] }
$pos = @(); $text = ""; $textSet = $false; $tags = ""; $topicOpt = ""; $keyOpt = ""; $root = ""
$i = 1
while ($i -lt $args.Count) {
    $a = [string]$args[$i]
    switch -CaseSensitive ($a) {
        "--text" { $text = [string]$args[$i + 1]; $textSet = $true; $i += 2; continue }
        "--tags" { $tags = [string]$args[$i + 1]; $i += 2; continue }
        "--topic" { $topicOpt = [string]$args[$i + 1]; $i += 2; continue }
        "--key" { $keyOpt = [string]$args[$i + 1]; $i += 2; continue }
        "--root" { $root = [string]$args[$i + 1]; $i += 2; continue }
        default {
            if ($a -eq "-h" -or $a -eq "--help") { $cmd = "help"; $i += 1; continue }
            if ($a.StartsWith("-")) { [Console]::Error.WriteLine("Bilinmeyen parametre: $a"); exit 2 }
            $pos += $a; $i += 1
        }
    }
}

function Get-Slug([string]$s) { $s = $s.ToLowerInvariant() -replace '@', '' -replace '\s+', '-'; return ($s -replace '[^a-z0-9._-]', '') }
function Need([string]$v, [string]$what) { if ($v -eq "") { [Console]::Error.WriteLine("HATA: $what gerekli."); exit 2 } }
function Read-Lines([string]$f) {
    $raw = [System.IO.File]::ReadAllText($f, $utf8)
    $l = [System.Collections.Generic.List[string]]::new()
    foreach ($x in ($raw -split "`r?`n")) { $l.Add($x) }
    if ($raw.EndsWith("`n")) { $l.RemoveAt($l.Count - 1) }
    return ,$l
}
function Trim-Blank($list) {
    $n = $list.Count
    while ($n -gt 0 -and $list[$n - 1] -match '^[ \t]*$') { $n-- }
    $s = 0
    return @($list | Select-Object -First $n)
}
function Remove-Section([string]$f, [string]$key) {
    $out = [System.Collections.Generic.List[string]]::new(); $skip = $false
    foreach ($l in (Read-Lines $f)) { if ($l -match '^## KEY: ') { $skip = ($l -ceq "## KEY: $key") }; if (-not $skip) { $out.Add($l) } }
    return @(Trim-Blank $out)
}
function Get-SectionBody([string]$f, [string]$key) {
    $on = $false; $found = $false; $body = [System.Collections.Generic.List[string]]::new()
    foreach ($l in (Read-Lines $f)) {
        if ($l -match '^## KEY: ') { $on = ($l -ceq "## KEY: $key"); if ($on) { $found = $true }; continue }
        if ($on -and $l -match '^<!-- (kaynak|updated):') { continue }
        if ($on) { $body.Add($l) }
    }
    if (-not $found) { return $null }
    $b = @(Trim-Blank $body)
    $s = 0; while ($s -lt $b.Count -and $b[$s] -match '^[ \t]*$') { $s++ }
    return ,@($b | Select-Object -Skip $s)
}

if ($root -eq "") {
    if ((Split-Path -Leaf (Split-Path -Parent $scriptDir)) -eq ".olaf") {
        $root = (Resolve-Path (Join-Path $scriptDir "..\..")).Path
    } else {
        $d = (Get-Location).Path
        while ($d -and -not (Test-Path (Join-Path $d ".olaf"))) { $p = Split-Path -Parent $d; if ($p -eq $d -or -not $p) { $d = ""; break }; $d = $p }
        $root = $d
    }
}
$project = if ($root) { Split-Path -Leaf $root } else { "-" }

function Write-Section([string]$topic, [string]$key, [string]$body) {
    New-Item -ItemType Directory -Force -Path $kdir | Out-Null
    $f = Join-Path $kdir "$topic.md"
    if (-not (Test-Path -LiteralPath $f)) { [System.IO.File]::WriteAllText($f, "# $topic`n", $utf8) }
    $kept = Remove-Section $f $key
    $tagPart = if ($tags) { " · etiket: $tags" } else { "" }
    $bodyLines = [System.Collections.Generic.List[string]]::new()
    foreach ($x in ($body -split "`r?`n")) { $bodyLines.Add($x) }
    $all = @($kept) + @("", "## KEY: $key", "<!-- kaynak: $project · $(Get-Date -Format 'yyyy-MM-dd')$tagPart -->") + @(Trim-Blank $bodyLines)
    [System.IO.File]::WriteAllText($f, (($all -join "`n") + "`n"), $utf8)
    Write-Output "✓ $topic/$key kaydedildi ($f)"
}

switch ($cmd) {
    "search" {
        Need ($pos -join " ") "Arama kelimesi"
        $files = @()
        if (Test-Path $kdir) { $files = @(Get-ChildItem -Path $kdir -Filter *.md -File | Sort-Object Name) }
        if ($files.Count -eq 0) { Write-Output "Ortak bilgi yok ($kdir)."; exit 0 }
        $words = @((($pos -join " ").ToLowerInvariant()) -split '[ \t]+' | Where-Object { $_ -ne "" })
        $hits = 0
        foreach ($fi in $files) {
            $topic = $fi.BaseName
            $secs = [System.Collections.Generic.List[object]]::new(); $cur = $null
            foreach ($l in (Read-Lines $fi.FullName)) {
                if ($l -match '^## KEY: ') { $cur = @{ key = $l.Substring(8); buf = ("$topic " + $l.Substring(8)).ToLowerInvariant(); summary = "" }; $secs.Add($cur); continue }
                if ($null -ne $cur) {
                    $cur.buf += " " + $l.ToLowerInvariant()
                    if ($cur.summary -eq "" -and $l -notmatch '^<!--' -and $l -notmatch '^[ \t]*$') { $cur.summary = $l -replace '^[-*] +', '' }
                }
            }
            foreach ($s in $secs) {
                $ok = $true; foreach ($w in $words) { if (-not $s.buf.Contains($w)) { $ok = $false } }
                if ($ok) { $hits++; if ($hits -le 10) {
                    $first = $s.summary; if ($first.Length -gt 120) { $first = $first.Substring(0, 117) + "..." }
                    Write-Output ("{0}/{1}: {2}" -f $topic, $s.key, $first) } }
            }
        }
        if ($hits -eq 0) { Write-Output "Sonuç yok." } elseif ($hits -gt 10) { Write-Output ("(+{0} sonuç daha; aramayı daraltın)" -f ($hits - 10)) }
    }
    "get" {
        Need ([string]$pos[0]) "Konu"
        $topic = Get-Slug $pos[0]; $f = Join-Path $kdir "$topic.md"
        if (-not (Test-Path -LiteralPath $f)) { [Console]::Error.WriteLine("HATA: '$topic' konusu yok."); exit 1 }
        if ($pos.Count -gt 1) {
            $b = Get-SectionBody $f (Get-Slug $pos[1])
            if ($null -eq $b) { [Console]::Error.WriteLine("HATA: '$topic/$($pos[1])' bölümü yok."); exit 1 }
            foreach ($x in $b) { Write-Output $x }
        } else {
            $keys = @((Read-Lines $f) | Where-Object { $_ -match '^## KEY: ' } | ForEach-Object { $_.Substring(8) })
            Write-Output ("{0}: {1}" -f $topic, ($keys -join " "))
        }
    }
    "add" {
        Need ([string]$pos[0]) "Konu"; Need ([string]$pos[1]) "Anahtar"
        if (-not $textSet) { [Console]::Error.WriteLine("HATA: --text gerekli."); exit 2 }
        Need $text "--text"
        Write-Section (Get-Slug $pos[0]) (Get-Slug $pos[1]) $text
    }
    "promote" {
        Need ([string]$pos[0]) "Ajan"; Need ([string]$pos[1]) "Bölüm"
        if (-not $root) { [Console]::Error.WriteLine("HATA: proje bulunamadı (--root verin)."); exit 2 }
        $agent = Get-Slug $pos[0]; $sec = Get-Slug $pos[1]
        $src = Join-Path $root ".olaf/learned-skills/$agent-skills.md"
        if (-not (Test-Path -LiteralPath $src)) { [Console]::Error.WriteLine("HATA: $src yok."); exit 1 }
        $b = Get-SectionBody $src $sec
        if ($null -eq $b) { [Console]::Error.WriteLine("HATA: $src içinde '$sec' bölümü yok."); exit 1 }
        if ($b.Count -eq 0) { [Console]::Error.WriteLine("HATA: '$sec' bölümü boş."); exit 1 }
        $t = if ($topicOpt) { $topicOpt } else { $agent }
        $k = if ($keyOpt) { $keyOpt } else { "$project-$sec" }
        Write-Section (Get-Slug $t) (Get-Slug $k) ($b -join "`n")
    }
    "list" {
        $files = @()
        if (Test-Path $kdir) { $files = @(Get-ChildItem -Path $kdir -Filter *.md -File | Sort-Object Name) }
        if ($files.Count -eq 0) { Write-Output "Ortak bilgi yok ($kdir)."; exit 0 }
        foreach ($fi in $files) { $n = @((Read-Lines $fi.FullName) | Where-Object { $_ -match '^## KEY: ' }).Count; Write-Output ("{0} ({1} bölüm)" -f $fi.BaseName, $n) }
    }
    "rm" {
        Need ([string]$pos[0]) "Konu"; Need ([string]$pos[1]) "Anahtar"
        $topic = Get-Slug $pos[0]; $key = Get-Slug $pos[1]; $f = Join-Path $kdir "$topic.md"
        if (-not (Test-Path -LiteralPath $f) -or -not ((Read-Lines $f) -ccontains "## KEY: $key")) { [Console]::Error.WriteLine("HATA: '$topic/$key' yok."); exit 1 }
        $kept = Remove-Section $f $key
        if (@($kept | Where-Object { $_ -match '^## KEY: ' }).Count -eq 0) { Remove-Item -LiteralPath $f -Force }
        else { [System.IO.File]::WriteAllText($f, ((@($kept) -join "`n") + "`n"), $utf8) }
        Write-Output "✓ $topic/$key silindi"
    }
    { $_ -eq "" -or $_ -eq "help" } { Get-Content -LiteralPath $MyInvocation.MyCommand.Path -Encoding UTF8 | Select-Object -Skip 1 -First 21 }
    default { [Console]::Error.WriteLine("Bilinmeyen komut: $cmd"); exit 2 }
}
