# ==============================================================================
# AI OLAF TEAM - Kurulum Doktoru (olaf-doctor)
# ==============================================================================
# Ortamı (merkezi repo, araçlar, global komutlar) ve projedeki .olaf kurulumunu
# denetler: eksik/bozuk dosyalar, geçersiz .olaf/config satırları, kayıp IDE
# köprüleri, git koruması, yarım kalmış kilit ve geçici dosyalar.
# --fix ile onarılabilenleri onarır (hafıza ve .olaf/custom asla silinmez;
# değiştirilen config önce .olaf/custom/backup/ altına yedeklenir).
#
# Kullanım:  olaf-doctor [--fix] [--root <proje>]   (-Fix / -Root da olur)
# Çıkış kodu: 0 = hata yok (uyarı olabilir), 1 = en az bir hata var
# ==============================================================================
param(
    [string]$Root = "",
    [switch]$Fix,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$RemainingArgs
)
$ErrorActionPreference = "Continue"
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

if ($RemainingArgs) {
    for ($i = 0; $i -lt $RemainingArgs.Count; $i++) {
        $a = $RemainingArgs[$i]
        if ($a -eq "--fix") { $Fix = $true }
        elseif ($a -eq "--root" -and ($i + 1) -lt $RemainingArgs.Count) { $Root = $RemainingArgs[$i + 1]; $i++ }
        elseif ($a -eq "--help" -or $a -eq "-h") { Write-Host "Kullanım: olaf-doctor [--fix] [--root <proje>]"; exit 0 }
        else { Write-Host "Bilinmeyen parametre: $a (yardım için --help)"; exit 2 }
    }
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($Root)) {
    if ((Split-Path -Leaf (Split-Path -Parent $scriptDir)) -eq ".olaf") {
        $Root = (Resolve-Path (Join-Path $scriptDir "..\..")).Path
    } else {
        $Root = (Get-Location).Path
    }
}
if (-not (Test-Path -LiteralPath $Root)) { Write-Host "Klasör bulunamadı: $Root"; exit 2 }
$Root = (Resolve-Path -LiteralPath $Root).Path
Set-Location -LiteralPath $Root
[Environment]::CurrentDirectory = $Root
$o = ".olaf"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$onWindows = ($PSVersionTable.PSEdition -ne "Core") -or $IsWindows
$psExe = (Get-Process -Id $PID).Path

$script:errors = 0; $script:warnings = 0; $script:fixable = 0; $script:manual = 0
$script:needInit = $false; $script:needAlias = $false; $script:needConfig = $false
function Ok([string]$m) { Write-Host "[ OK  ] $m" }
function Warn([string]$m) { $script:warnings++; Write-Host "[UYARI] $m" }
function Err([string]$m) { $script:errors++; Write-Host "[HATA ] $m" }
function Fixed([string]$m) { Write-Host "[ONAR ] $m" }
# Sorun türü: init = olaf-init ile yenilenir, alias = global komutlar yeniden kurulur,
# direct = doktor kendisi düzeltir, manual = elle düzeltilmeli
function Mark([string]$kind) {
    switch ($kind) {
        "init" { $script:needInit = $true; $script:fixable++ }
        "alias" { $script:needAlias = $true; $script:fixable++ }
        "direct" { $script:fixable++ }
        "manual" { $script:manual++ }
    }
}
function Read-Lines([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return @() }
    $t = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) -replace "`r`n", "`n"
    if ($t.Length -eq 0) { return @() }
    return @($t.TrimEnd("`n") -split "`n")
}
function Get-Kv([string]$path, [string]$key) {
    foreach ($line in (Read-Lines $path)) { if ($line.StartsWith("$key=")) { return $line.Substring($key.Length + 1).Trim() } }
    return ""
}
function In-List([string]$item, [string]$csv) { return (",$csv,").Contains(",$item,") }
function Get-Sha256([string]$path) { return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() }
function First5([string[]]$items) {
    $s = ($items | Select-Object -First 5) -join " "
    if ($items.Count -gt 5) { $s += " ... (+$($items.Count - 5))" }
    return $s
}
function Get-CatalogKeys([string]$path) {
    $keys = @()
    foreach ($line in (Read-Lines $path)) {
        $k = ($line -split "`t")[0]
        if ($k -and -not $k.StartsWith("#")) { $keys += $k }
    }
    return ($keys -join ",")
}
function Test-Central([string]$c) {
    if (-not $c) { return $false }
    foreach ($p in @("VERSION", "base-agents", "core/agents.tsv", "scripts/olaf-init.ps1")) {
        if (-not (Test-Path -LiteralPath (Join-Path $c $p))) { return $false }
    }
    return $true
}

Write-Host "== AI Olaf Team doktoru: $(Split-Path -Leaf $Root) =="
Write-Host "-- Ortam"

# --- Merkezi repo: AI_OLAF_TEAM_DIR > ~/ai-olaf-team > bu betiğin repo kökü
$hasGit = [bool](Get-Command git -ErrorAction SilentlyContinue)
if ($env:AI_OLAF_TEAM_DIR -and -not (Test-Central $env:AI_OLAF_TEAM_DIR)) {
    Err "AI_OLAF_TEAM_DIR geçersiz bir klasörü gösteriyor: $($env:AI_OLAF_TEAM_DIR) (değişkeni düzeltin veya kurulum komutunu yeniden çalıştırın)"
    Mark "manual"
}
$central = $null
foreach ($c in @($env:AI_OLAF_TEAM_DIR, (Join-Path $HOME "ai-olaf-team"), (Split-Path -Parent $scriptDir))) {
    if (Test-Central $c) { $central = (Resolve-Path -LiteralPath $c).Path; break }
}
$cVer = ""
if (-not $central) {
    Err "Merkezi ai-olaf-team reposu bulunamadı veya eksik (VERSION, base-agents/, core/agents.tsv, scripts/olaf-init). Yeniden kurmak için: curl -fsSL https://raw.githubusercontent.com/cemserdar/ai-olaf-team/main/install.sh | bash"
    Mark "manual"
} else {
    $cVer = ([System.IO.File]::ReadAllText((Join-Path $central "VERSION"))).Trim()
    Ok "Merkezi repo: $cVer"
    if ($hasGit -and (Test-Path -LiteralPath (Join-Path $central ".git"))) {
        $dirty = git -C "$central" status --porcelain 2>$null
        if ($dirty) {
            Warn "Merkezi repoda commit edilmemiş değişiklik var; 'olaf-update --pull' güncellemeyi atlar (git -C <repo> status)"
            Mark "manual"
        }
    }
}

# --- Araçlar (PowerShell sürümü jq kullanmaz; JSON'u kendisi okur)
if ($hasGit) { Ok "git kurulu" } else { Err "git bulunamadı (Olaf git ile kurulur ve güncellenir)"; Mark "manual" }

# --- Global komutlar (~/.local/bin)
$localBin = Join-Path $HOME ".local/bin"
$cmdsMissing = @(); $cmdsBroken = @()
foreach ($cmd in @("olaf-init", "olaf-update", "olaf-status", "olaf-doctor")) {
    $w = if ($onWindows) { Join-Path $localBin "$cmd.cmd" } else { Join-Path $localBin $cmd }
    if (-not (Test-Path -LiteralPath $w)) { $cmdsMissing += $cmd; continue }
    $p = ""
    foreach ($line in (Read-Lines $w)) {
        if ($line -match '^set "AI_OLAF_TEAM_DIR=(.*)"$' -or $line -match '^export AI_OLAF_TEAM_DIR="(.*)"$') { $p = $Matches[1]; break }
    }
    if ($p -and -not (Test-Central $p)) { $cmdsBroken += $cmd }
}
if ($cmdsBroken.Count -gt 0) { Err "Global komutlar silinmiş veya taşınmış bir repoyu gösteriyor: $(First5 $cmdsBroken)"; Mark "alias" }
if ($cmdsMissing.Count -gt 0) { Warn "Global komut eksik: $(First5 $cmdsMissing) (~/.local/bin)"; Mark "alias" }
if ($cmdsBroken.Count -eq 0 -and $cmdsMissing.Count -eq 0) {
    Ok "Global komutlar kurulu (olaf-init, olaf-update, olaf-status, olaf-doctor)"
}

# ------------------------------------------------------------------------------
Write-Host "-- Proje: $Root"
if (-not (Test-Path -LiteralPath $o)) {
    Err "Bu klasörde AI Olaf Team kurulu değil. Kurmak için: olaf-init"
    Write-Host ""
    Write-Host "Özet: $($script:errors) hata, $($script:warnings) uyarı."
    exit 1
}

# --- Katalog ve profiller (önce merkezi repodan, yoksa projedeki kopyadan)
$catalog = if ($central) { Join-Path $central "core/agents.tsv" } else { Join-Path $o "agents.tsv" }
$catKeys = Get-CatalogKeys $catalog
$profiles = "custom"
if ($central) {
    $names = @(Read-Lines (Join-Path $central "core/profiles.conf") | Where-Object { $_ -and -not $_.StartsWith("#") } | ForEach-Object { ($_ -split "=")[0] })
    if ($names.Count -gt 0) { $profiles += "," + ($names -join ",") }
}
$ides = "agents,antigravity,claude,skills,gemini,copilot,cursor,codex,vscode,none,all"

# --- .olaf/config
$configFile = Join-Path $o "config"
$newConfig = New-Object System.Collections.Generic.List[string]
if (-not (Test-Path -LiteralPath $configFile)) {
    Err ".olaf/config yok (seçimler kayıp; olaf-update varsayılanlara döner)"; Mark "direct"; Mark "init"; $script:needConfig = $true
} else {
    $configBad = 0; $seen = ""
    foreach ($line in (Read-Lines $configFile)) {
        if ($line.Trim().Length -eq 0 -or $line.StartsWith("#")) { $newConfig.Add($line); continue }
        if (-not $line.Contains("=")) {
            Err ".olaf/config: geçersiz satır '$line' (anahtar=değer olmalı)"; $configBad++; continue
        }
        $idx = $line.IndexOf("=")
        $key = $line.Substring(0, $idx); $val = $line.Substring($idx + 1)
        if ($seen -and (In-List $key $seen)) {
            Warn ".olaf/config: '$key' birden fazla kez yazılmış; yalnızca ilki geçerli"; $configBad++; continue
        }
        $seen = if ($seen) { "$seen,$key" } else { $key }
        $keep = $true
        if ($key -eq "ide") {
            $good = @(); $badv = @()
            foreach ($i in ($val -split ",")) { if (-not $i) { continue }; if (In-List $i $ides) { $good += $i } else { $badv += $i } }
            if ($badv.Count -gt 0) {
                Err ".olaf/config: bilinmeyen ide değeri '$($badv -join ',')' (geçerli: $($ides -replace ',', ', '))"; $configBad++
                if ($good.Count -gt 0) { $newConfig.Add("ide=$($good -join ',')") }
                $keep = $false
            }
        } elseif ($key -eq "profile") {
            if ($val -and -not (In-List $val $profiles)) {
                Err ".olaf/config: bilinmeyen profil '$val' (geçerli: $($profiles -replace ',', ', '))"; $configBad++
                $newConfig.Add("profile=custom"); $keep = $false
            }
        } elseif ($key -eq "agents") {
            if ($catKeys) {
                $good = @(); $badv = @()
                foreach ($i in ($val -split ",")) { $i = $i.TrimStart("@"); if (-not $i) { continue }; if (In-List $i $catKeys) { $good += $i } else { $badv += $i } }
                if ($badv.Count -gt 0) {
                    Err ".olaf/config: bilinmeyen ajan '$($badv -join ',')'"; $configBad++
                    if (-not ($good -contains "pm")) { $good = @("pm") + $good }
                    $newConfig.Add("agents=$($good -join ',')"); $keep = $false
                }
            }
        } elseif ($key -eq "stack") {
        } elseif ($key -eq "stack.mode") {
            if ($val -ne "auto" -and $val -ne "manual") {
                Err ".olaf/config: stack.mode '$val' olamaz (auto veya manual)"; $configBad++; $keep = $false
            }
        } elseif ($key.StartsWith("model.")) {
            $a = $key.Substring(6)
            if (-not (In-List $a "orchestrator,default,pm,$catKeys")) {
                Err ".olaf/config: '$key' bilinmeyen ajan için model ayarı"; $configBad++; $keep = $false
            } elseif (-not ($val -cmatch '^[A-Za-z0-9._:/@-]+$')) {
                Err ".olaf/config: '$key' değeri geçersiz: '$val' (small, medium, large, inherit veya model adı)"; $configBad++; $keep = $false
            }
        } elseif ($key.StartsWith("tier.")) {
            if (-not ($key -cmatch '^tier\.(claude|gemini|cursor|copilot|codex)\.(small|medium|large)$') -or -not ($val -cmatch '^[A-Za-z0-9._:/@-]+$')) {
                Err ".olaf/config: '$key=$val' geçersiz (biçim: tier.<claude|gemini|cursor|copilot|codex>.<small|medium|large>=<model>)"; $configBad++; $keep = $false
            }
        } elseif ($key -eq "budget.limit") {
            if (-not ($val -match '^[0-9]+$')) {
                Err ".olaf/config: budget.limit sayı olmalı: '$val' (0 = kapalı)"; $configBad++; $keep = $false
            }
        } elseif ($key -eq "budget.warn") {
            if (-not ($val -match '^[0-9]+$') -or [int64]$val -lt 1 -or [int64]$val -gt 100) {
                Err ".olaf/config: budget.warn 1-100 arası olmalı: '$val'"; $configBad++; $keep = $false
            }
        } elseif ($key -eq "build.hide") {
            if ($val -cne "on" -and $val -cne "off") {
                Err ".olaf/config: build.hide '$val' olamaz (on veya off)"; $configBad++; $keep = $false
            }
        } else {
            Warn ".olaf/config: bilinmeyen ayar '$key' (yazım hatası olabilir; Olaf bu satırı kullanmaz)"; Mark "manual"
        }
        if ($keep) { $newConfig.Add($line) }
    }
    if ($configBad -gt 0) { Mark "direct"; Mark "init"; $script:needConfig = $true }
    else { Ok ".olaf/config geçerli" }
}

# --- Sürüm ve dosya özeti
$instVer = Get-Kv (Join-Path $o "version") "version"
if (-not $instVer) {
    Warn ".olaf/version yok veya boş (sürüm bilinmiyor)"; Mark "init"
} elseif ($cVer -and $instVer -ne $cVer) {
    Warn "Kurulu sürüm $instVer, merkezi repo ${cVer}: güncellemek için olaf-update"; Mark "manual"
} else {
    Ok "Kurulu sürüm: $instVer"
}

$missing = @(); $modified = @()
$manifest = Join-Path $o "manifest.sha256"
if (Test-Path -LiteralPath $manifest) {
    foreach ($line in (Read-Lines $manifest)) {
        $idx = $line.IndexOf("  ")
        if ($idx -lt 1) { continue }
        $h = $line.Substring(0, $idx); $rel = $line.Substring($idx + 2)
        if (-not $rel) { continue }
        $f = Join-Path $o $rel
        if (-not (Test-Path -LiteralPath $f -PathType Leaf)) { $missing += $rel }
        elseif ((Get-Sha256 $f) -ne $h) { $modified += $rel }
    }
} else {
    Warn ".olaf/manifest.sha256 yok (elle değişiklikler izlenemiyor)"; Mark "init"
    foreach ($rel in @("OLAF.md", "agents.tsv", "workflows/pm.md", "scripts/olaf-pre-commit-guard.sh")) {
        if (-not (Test-Path -LiteralPath (Join-Path $o $rel))) { $missing += $rel }
    }
}
if ($missing.Count -gt 0) { Err "$($missing.Count) Olaf dosyası eksik: $(First5 $missing)"; Mark "init" }
if ($modified.Count -gt 0) {
    Warn "$($modified.Count) Olaf dosyası elle değiştirilmiş: $(First5 $modified) (olaf-update yedekleyip yeniler; kalıcı ek için .olaf/custom/<ajan>.md)"; Mark "manual"
}
if ($missing.Count -eq 0 -and $modified.Count -eq 0 -and (Test-Path -LiteralPath $manifest)) { Ok "Olaf dosyaları tam ve değişmemiş" }

# --- Hafıza dosyaları
$memMissing = @()
foreach ($f in @("memory/project-brain.md", "memory/active-sprint.md")) { if (-not (Test-Path -LiteralPath (Join-Path $o $f))) { $memMissing += $f } }
$installedTsv = Join-Path $o "agents.tsv"
if (Test-Path -LiteralPath $installedTsv) {
    foreach ($k in ((Get-CatalogKeys $installedTsv) -split ",")) {
        if ($k -and -not (Test-Path -LiteralPath (Join-Path $o "learned-skills/$k-skills.md"))) { $memMissing += "learned-skills/$k-skills.md" }
    }
}
if ($memMissing.Count -gt 0) { Warn "Hafıza dosyası eksik: $(First5 $memMissing) (boş şablonla yeniden oluşturulur)"; Mark "init" }
else { Ok "Hafıza dosyaları yerinde" }

# --- IDE köprüleri
$markBegin = "<!-- >>> AI OLAF TEAM (olaf-init tarafından yönetilir) >>> -->"
$managed = Join-Path $o "managed-paths"
$bridgeBad = @()
if (Test-Path -LiteralPath $managed) {
    foreach ($p in (Read-Lines $managed)) {
        if (-not $p) { continue }
        if (-not (Test-Path -LiteralPath $p)) { $bridgeBad += "$p (yok)"; continue }
        if (@("AGENTS.md", "CLAUDE.md", "CLAUDE.local.md", "GEMINI.md", ".github/copilot-instructions.md") -contains $p) {
            if (-not ([System.IO.File]::ReadAllText((Join-Path $Root $p), [System.Text.Encoding]::UTF8)).Contains($markBegin)) { $bridgeBad += "$p (Olaf bloğu silinmiş)" }
        }
    }
    if ($bridgeBad.Count -gt 0) { Err "IDE köprüsü bozuk: $(First5 $bridgeBad)"; Mark "init" }
    else { Ok "IDE köprüleri yerinde (ide=$(Get-Kv $configFile 'ide'))" }
} else {
    Warn ".olaf/managed-paths yok (köprüler denetlenemiyor)"; Mark "init"
}

# --- Claude Code: projede CLAUDE.md varsa AGENTS.md okunmaz
if (In-List "agents" (Get-Kv $configFile "ide")) {
    $markEnd = "<!-- <<< AI OLAF TEAM <<< -->"
    $ownClaude = $false
    foreach ($rel in @("CLAUDE.md", ".claude/CLAUDE.md")) {
        $f = Join-Path $Root $rel
        if (-not (Test-Path -LiteralPath $f)) { continue }
        $t = [System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)
        $bi = $t.IndexOf($markBegin)
        if ($bi -ge 0) {
            $ei = $t.IndexOf($markEnd, $bi)
            if ($ei -ge 0) { $t = $t.Substring(0, $bi) + $t.Substring($ei + $markEnd.Length) } else { $t = $t.Substring(0, $bi) }
        }
        if ($t.Trim() -ne "") { $ownClaude = $true }
    }
    $hasBlock = $false
    foreach ($rel in @("CLAUDE.md", "CLAUDE.local.md")) {
        $f = Join-Path $Root $rel
        if ((Test-Path -LiteralPath $f) -and ([System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)).Contains($markBegin)) { $hasBlock = $true }
    }
    if ($ownClaude -and -not $hasBlock) {
        Warn "Projede CLAUDE.md var: Claude Code AGENTS.md'yi okumaz, Olaf görünmez (onarım CLAUDE.local.md'ye işaretçi yazar)"; Mark "init"
    }
}

# --- Claude Code ayar dosyası (yalnızca --ide claude)
$ideVal = Get-Kv $configFile "ide"
$settings = ".claude/settings.local.json"
$budgetLimit = Get-Kv $configFile "budget.limit"
if ((In-List "claude" $ideVal) -or (In-List "all" $ideVal)) {
    if (Test-Path -LiteralPath $settings) {
        $raw = [System.IO.File]::ReadAllText((Join-Path $Root $settings), [System.Text.Encoding]::UTF8)
        $jsonOk = $true
        try { $null = $raw | ConvertFrom-Json -ErrorAction Stop } catch { $jsonOk = $false }
        if (-not $jsonOk) {
            Err "$settings geçersiz JSON: Claude Code ayarları ve Olaf kancaları okunmuyor (dosyayı elle düzeltin)"; Mark "manual"
        } elseif ($budgetLimit -ne "0" -and -not $raw.Contains("olaf-budget.sh")) {
            Warn "$settings içinde Olaf token bütçesi kancası yok"; Mark "init"
        } else {
            Ok "$settings geçerli"
        }
    } elseif ($budgetLimit -ne "0") {
        Warn "$settings yok: token bütçesi kancası kurulu değil"; Mark "init"
    }
}

# --- Git koruması
$hook = ".git/hooks/pre-commit"
$hookNotExec = $false
if ((Test-Path -LiteralPath ".git" -PathType Container) -and $hasGit) {
    if ((Read-Lines ".git/info/exclude") -contains "/.olaf/") { Ok ".git/info/exclude .olaf/ klasörünü gizliyor" }
    else { Warn ".git/info/exclude içinde Olaf bloğu yok (.olaf/ git'te görünebilir)"; Mark "init" }
    if ((Test-Path -LiteralPath $hook) -and ((Read-Lines $hook) -match "AI OLAF TEAM PRE-COMMIT GUARD")) {
        if (-not $onWindows) {
            & test -x $hook
            if ($LASTEXITCODE -ne 0) { $hookNotExec = $true }
        }
        if ($hookNotExec) { Warn "pre-commit kancası çalıştırılabilir değil (git onu atlıyor)"; Mark "direct" }
        else { Ok "pre-commit koruma kancası kurulu" }
    } else {
        Warn "pre-commit koruma kancası yok (Olaf dosyaları yanlışlıkla commit edilebilir)"; Mark "init"
    }
    $tracked = @(git ls-files -- .olaf 2>$null | Select-Object -First 50)
    if ($tracked.Count -gt 0) { Err "$($tracked.Count) .olaf dosyası git takibinde (commit'e girer; --fix takipten çıkarır, ardından commit edin)"; Mark "init" }
}

# --- Build çıktıları (Docker imajı, npm paketi)
if ((Test-Path -LiteralPath (Join-Path $o "scripts/olaf-build-hide.sh")) -and $hasGit) {
    $buildBad = @(git -c "alias.olaf-build-hide=!bash .olaf/scripts/olaf-build-hide.sh" olaf-build-hide --check 2>$null)
    $buildFiles = @($buildBad | Where-Object { $_ -like "eksik *" } | ForEach-Object { $_.Substring(6) }) -join " "
    if ($buildFiles) { Warn "Olaf dosyaları build çıktısına girebilir: $buildFiles güncel değil"; Mark "init" }
    elseif ($buildBad.Count -eq 0) { Ok "Olaf build çıktılarından gizli" }
    $buildClean = @($buildBad | Where-Object { $_ -like "temizle *" } | ForEach-Object { $_.Substring(8) }) -join " "
    $buildCopy = @($buildBad | Where-Object { $_ -like "kopya *" } | ForEach-Object { $_.Substring(6) }) -join " "
    $buildScript = @($buildBad | Where-Object { $_ -like "betik *" } | ForEach-Object { $_.Substring(6) }) -join " "
    if ($buildClean) { Warn "Build çıktısına kopyalanmış Olaf dosyaları var: $buildClean"; Mark "init" }
    if ($buildCopy) { Warn "Olaf'ın kopyası var, build çıktısı olduğu anlaşılamadı: $buildCopy"; Mark "manual" }
    if ($buildScript) { Warn "Proje klasörünü toptan kopyalayan betik: $buildScript (.olaf ve köprü dosyalarını hariç tutun)"; Mark "manual" }
}

# --- Yarım kalmış kilit ve geçici dosyalar
$lock = Join-Path $o "memory/.board.lock"
$staleLock = $false
if ((Test-Path -LiteralPath $lock -PathType Container) -and (Get-Item -LiteralPath $lock -Force).LastWriteTime -lt (Get-Date).AddMinutes(-10)) {
    $staleLock = $true; Warn "Görev panosu kilidi 10 dakikadan eski (yarım kalmış işlem; olaf-board 'meşgul' der)"; Mark "direct"
}
$tmps = @()
$memDir = (Join-Path $Root ".olaf/memory")
$tmpFiles = @(Get-ChildItem -LiteralPath $o -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object {
    $_.Name.EndsWith(".olaf-tmp") -or ($_.Name.EndsWith(".tmp") -and $_.DirectoryName -eq $memDir)
})
$tmps += @($tmpFiles | ForEach-Object { ".olaf/" + $_.FullName.Substring((Join-Path $Root ".olaf").Length + 1).Replace("\", "/") } | Sort-Object -CaseSensitive)
foreach ($f in @("AGENTS.md", "CLAUDE.md", "GEMINI.md", ".git/info/exclude")) { if (Test-Path -LiteralPath "$f.olaf-tmp") { $tmps += "$f.olaf-tmp" } }
if ($tmps.Count -gt 0) { Warn "Yarım kalmış işlemden geçici dosya: $(First5 $tmps)"; Mark "direct" }

# ------------------------------------------------------------------------------
Write-Host ""
if (-not $Fix) {
    Write-Host "Özet: $($script:errors) hata, $($script:warnings) uyarı."
    if ($script:fixable -gt 0) { Write-Host "Otomatik onarılabilir: $($script:fixable) sorun → olaf-doctor --fix" }
    if ($script:errors -eq 0 -and $script:warnings -eq 0) { Write-Host "Her şey yolunda." }
    if ($script:errors -eq 0) { exit 0 } else { exit 1 }
}
if ($script:fixable -eq 0) {
    Write-Host "Özet: $($script:errors) hata, $($script:warnings) uyarı. Otomatik onarılacak bir şey yok."
    if ($script:errors -eq 0) { exit 0 } else { exit 1 }
}

Write-Host "-- Onarım"
$stamp = (Get-Date -Format "yyyyMMdd-HHmmss") + "-doctor"
if ($script:needConfig) {
    $bk = ".olaf/custom/backup/$stamp"
    if (Test-Path -LiteralPath $configFile) {
        New-Item -ItemType Directory -Force -Path $bk | Out-Null
        Copy-Item -LiteralPath $configFile -Destination "$bk/config" -Force
        $text = if ($newConfig.Count -gt 0) { ($newConfig -join "`n") + "`n" } else { "" }
        [System.IO.File]::WriteAllText((Join-Path $Root $configFile), $text, $utf8NoBom)
        Fixed ".olaf/config düzeltildi (eskisi: $bk/config)"
    } else {
        # Kayıp config'i kurulu ajanlardan ve köprülerden yeniden kur
        $ag = if (Test-Path -LiteralPath $installedTsv) { Get-CatalogKeys $installedTsv } else { "" }
        $ideG = @()
        if (Test-Path -LiteralPath $managed) {
            foreach ($p in (Read-Lines $managed)) {
                $id = $null
                if ($p -eq "AGENTS.md") { $id = "agents" }
                elseif ($p.StartsWith(".agents/workflows/")) { $id = "antigravity" }
                elseif ($p -eq "CLAUDE.md" -or $p.StartsWith(".claude/")) { $id = "claude" }
                elseif ($p.StartsWith(".agents/skills/")) { $id = "skills" }
                elseif ($p -eq "GEMINI.md" -or $p.StartsWith(".gemini/")) { $id = "gemini" }
                elseif ($p -eq ".github/copilot-instructions.md" -or $p.StartsWith(".github/agents/")) { $id = "copilot" }
                elseif ($p.StartsWith(".cursor/")) { $id = "cursor" }
                elseif ($p.StartsWith(".codex/")) { $id = "codex" }
                elseif ($p.StartsWith(".vscode/")) { $id = "vscode" }
                if ($id -and -not ($ideG -contains $id)) { $ideG += $id }
            }
            if ($ideG.Count -eq 0) { $ideG = @("none") }
        }
        $lines = @()
        if ($ideG.Count -gt 0) { $lines += "ide=$($ideG -join ',')" }
        if ($ag) { $lines += "profile=custom"; $lines += "agents=$ag" }
        $text = if ($lines.Count -gt 0) { ($lines -join "`n") + "`n" } else { "" }
        [System.IO.File]::WriteAllText((Join-Path $Root $configFile), $text, $utf8NoBom)
        $ideNote = if ($ideG.Count -gt 0) { " ve köprüler: $($ideG -join ',')" } else { "" }
        Fixed ".olaf/config yeniden oluşturuldu (kurulu ajanlar$ideNote; model ayarlarını yeniden yapın: olaf-init --models)"
    }
}
if ($staleLock) { Remove-Item -LiteralPath $lock -Recurse -Force; Fixed "Eski görev panosu kilidi kaldırıldı" }
if ($tmps.Count -gt 0) {
    foreach ($f in $tmps) { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }
    Fixed "$($tmps.Count) geçici dosya silindi"
}
if ($hookNotExec) { & chmod +x $hook; Fixed "pre-commit kancası çalıştırılabilir yapıldı" }

if ($script:needAlias) {
    $aliasOk = $false
    if ($central) {
        $null = & $psExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $central "scripts/install-global-alias.ps1") 2>&1
        $aliasOk = ($LASTEXITCODE -eq 0)
    }
    if ($aliasOk) { Fixed "Global komutlar yeniden kuruldu (~/.local/bin)" }
    else { Write-Host "[HATA ] Global komutlar kurulamadı (merkezi repo bulunamadı)" }
}
if ($script:needInit) {
    if (-not $central) {
        Write-Host "[HATA ] Kurulum yenilenemedi: merkezi repo yok"
    } else {
        $env:AI_OLAF_TEAM_DIR = $central
        $log = @(& $psExe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $central "scripts/olaf-init.ps1") 2>&1)
        if ($LASTEXITCODE -eq 0) {
            Fixed "Kurulum kayıtlı seçimlerle yenilendi (eksik dosyalar, köprüler, git koruması; hafıza ve .olaf/custom korunur)"
        } else {
            Write-Host "[HATA ] olaf-init başarısız; son satırlar:"
            $log | Select-Object -Last 8 | ForEach-Object { Write-Host "        $_" }
        }
    }
}

Write-Host ""
Write-Host "== Onarım sonrası kontrol =="
$after = @(& $psExe -NoProfile -ExecutionPolicy Bypass -File $MyInvocation.MyCommand.Path --root $Root 2>&1)
$rc = $LASTEXITCODE
$after | Select-Object -Skip 1 | ForEach-Object { Write-Host "$_" }
exit $rc
