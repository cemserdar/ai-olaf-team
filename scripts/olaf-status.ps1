# ==============================================================================
# AI OLAF TEAM - Kurulum Durumu (olaf-status)
# ==============================================================================
# Projedeki Olaf kurulumunu özetler: sürüm (ve güncelleme olup olmadığı), profil
# ve kurulu ajanlar, model katmanları, IDE köprüleri, eğitim durumu, elle
# değiştirilmiş dosyalar, özelleştirmeler ve hafıza boyutu. Hiçbir dosyayı değiştirmez.
#
# Kullanım:  olaf-status [-Root <proje>] [-Fetch]   (--root / --fetch da olur)
#   -Fetch : merkezi repoda 'git fetch' çalıştırıp uzak sürümle de karşılaştırır
# ==============================================================================
param(
    [string]$Root = "",
    [switch]$Fetch,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$RemainingArgs
)
$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

if ($RemainingArgs) {
    for ($i = 0; $i -lt $RemainingArgs.Count; $i++) {
        $a = $RemainingArgs[$i]
        if ($a -eq "--fetch") { $Fetch = $true }
        elseif ($a -eq "--root" -and ($i + 1) -lt $RemainingArgs.Count) { $Root = $RemainingArgs[$i + 1]; $i++ }
        elseif ($a -eq "--help" -or $a -eq "-h") { Write-Host "Kullanım: olaf-status [--root <proje>] [--fetch]"; exit 0 }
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
$o = Join-Path $Root ".olaf"
if (-not (Test-Path -LiteralPath $o)) {
    Write-Host "Bu klasörde AI Olaf Team kurulu değil ($Root). Kurmak için: olaf-init"
    exit 1
}

function Read-Lines([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return @() }
    return @(([System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8) -replace "`r`n", "`n").TrimEnd("`n") -split "`n")
}
function Get-Kv([string]$path, [string]$key) {
    foreach ($line in (Read-Lines $path)) { if ($line.StartsWith("$key=")) { return $line.Substring($key.Length + 1).Trim() } }
    return ""
}
function Get-Sha256([string]$path) { return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() }
$hasGit = [bool](Get-Command git -ErrorAction SilentlyContinue)

# Merkezi repo: AI_OLAF_TEAM_DIR > ~/ai-olaf-team > bu betiğin repo kökü
$central = $null
foreach ($c in @($env:AI_OLAF_TEAM_DIR, [Environment]::GetEnvironmentVariable("AI_OLAF_TEAM_DIR", "User"), (Join-Path $HOME "ai-olaf-team"), (Split-Path -Parent $scriptDir))) {
    if ($c -and (Test-Path -LiteralPath (Join-Path $c "VERSION")) -and (Test-Path -LiteralPath (Join-Path $c "base-agents"))) {
        $central = (Resolve-Path -LiteralPath $c).Path; break
    }
}

Write-Host "== AI Olaf Team durumu: $(Split-Path -Leaf $Root) =="

# --- Sürüm
$versionFile = Join-Path $o "version"
$instVer = Get-Kv $versionFile "version"
$instCommit = Get-Kv $versionFile "commit"
if (-not $instVer) {
    Write-Host "Sürüm        : bilinmiyor (sürüm takibinden önceki kurulum; 'olaf-update' ile yenileyin)"
} else {
    Write-Host "Sürüm        : $instVer ($instCommit), kurulum $(Get-Kv $versionFile 'installed_at'), son güncelleme $(Get-Kv $versionFile 'updated_at')"
}
if ($central) {
    $cVer = ([System.IO.File]::ReadAllText((Join-Path $central "VERSION"))).Trim()
    $cCommit = "-"
    if ($hasGit) {
        $r = git -C "$central" rev-parse --short HEAD 2>$null
        if ($LASTEXITCODE -eq 0 -and $r) { $cCommit = "$r".Trim() }
    }
    if ($cVer -ne $instVer -or ($cCommit -ne "-" -and $cCommit -ne $instCommit)) {
        Write-Host "Merkezi repo : $cVer ($cCommit) → GÜNCELLEME VAR, uygulamak için: olaf-update"
    } else {
        Write-Host "Merkezi repo : $cVer ($cCommit) → güncel"
    }
    if ($Fetch -and $hasGit) {
        git -C "$central" rev-parse --abbrev-ref '@{u}' 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) {
            git -C "$central" fetch -q 2>$null
            if ($LASTEXITCODE -eq 0) {
                $behind = [int]("$(git -C "$central" rev-list --count 'HEAD..@{u}' 2>$null)".Trim())
                if ($behind -gt 0) { Write-Host "Uzak repo    : $behind yeni commit var → olaf-update --pull" }
                else { Write-Host "Uzak repo    : merkezi repo uzaktakiyle aynı" }
            } else {
                Write-Host "Uzak repo    : git fetch başarısız (ağ?)"
            }
        }
    }
} else {
    Write-Host "Merkezi repo : bulunamadı (AI_OLAF_TEAM_DIR ayarlayın)"
}

# --- Ajanlar ve model katmanları
$profileName = Get-Kv (Join-Path $o "config") "profile"
if (-not $profileName) { $profileName = "full" }
$agentKeys = @()
$tsvFile = Join-Path $o "agents.tsv"
if (Test-Path -LiteralPath $tsvFile) {
    $tiers = @()
    foreach ($line in (Read-Lines $tsvFile)) {
        if (-not $line -or $line.StartsWith("#")) { continue }
        $f = $line.Split("`t")
        $agentKeys += $f[0]; $tiers += "$($f[0])=$($f[2])"
    }
    Write-Host "Ajanlar      : $($agentKeys.Count) kurulu (profil: $profileName): $(@($agentKeys | ForEach-Object { "@$_" }) -join ' ')"
    Write-Host "Model katmanı: $($tiers -join ' ')"
} else {
    $n = @(Get-ChildItem -LiteralPath (Join-Path $o "base-agents") -Filter "*-agent.md" -File -ErrorAction SilentlyContinue).Count
    Write-Host "Ajanlar      : $n ajan dosyası (profil bilgisi yok)"
}

# --- Teknoloji paketleri
$stackCsv = Get-Kv (Join-Path $o "config") "stack"
$stackMode = Get-Kv (Join-Path $o "config") "stack.mode"
if (-not $stackMode) { $stackMode = "auto" }
if ($stackCsv) {
    Write-Host "Teknoloji    : $($stackCsv -replace ',', ', ') ($stackMode)"
} else {
    Write-Host "Teknoloji    : henüz seçilmedi (sohbette /stack veya olaf-init --stack <liste>)"
}

# --- Köprüler
$ide = Get-Kv (Join-Path $o "config") "ide"
if (-not $ide) { $ide = "agents" }
$bridges = @()
foreach ($p in (Read-Lines (Join-Path $o "managed-paths"))) {
    if (-not $p) { continue }
    $label = $p
    if ($p -like "*/SKILL.md") { $label = ($p -replace '/[^/]+/SKILL\.md$', '') + "/" }
    elseif ($p -like ".claude/agents/*") { $label = ".claude/agents/" }
    elseif ($p -like ".agents/workflows/*") { $label = ".agents/workflows/" }
    if (-not (Test-Path -LiteralPath (Join-Path $Root $p))) { $label = "$label(EKSİK)" }
    if ($bridges -notcontains $label) { $bridges += $label }
}
$bridgeText = if ($bridges.Count -gt 0) { $bridges -join " " } else { "yok" }
Write-Host "Köprüler     : $bridgeText (ide=$ide)"

# --- Eğitim
if (Test-Path -LiteralPath (Join-Path $o "memory\TRAINING_REQUIRED.flag")) {
    Write-Host "Eğitim       : BEKLİYOR → sohbette /olaf-train çalıştırın"
} else {
    $pending = 0
    foreach ($k in $agentKeys) {
        $f = Join-Path $o "learned-skills\$k-skills.md"
        if ((Test-Path -LiteralPath $f) -and ([System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)).Contains("EĞİTİM BEKLİYOR")) { $pending++ }
    }
    if ($pending -gt 0) { Write-Host "Eğitim       : tamam ($pending ajanın hafızası henüz boş şablon)" }
    else { Write-Host "Eğitim       : tamam" }
}

# --- Elle değiştirilen / eksik dosyalar
$manifest = Join-Path $o "manifest.sha256"
if (Test-Path -LiteralPath $manifest) {
    $modified = @(); $missing = @()
    foreach ($line in (Read-Lines $manifest)) {
        $idx = $line.IndexOf("  ")
        if ($idx -lt 1) { continue }
        $h = $line.Substring(0, $idx); $rel = $line.Substring($idx + 2)
        $f = Join-Path $o $rel
        if (-not (Test-Path -LiteralPath $f)) { $missing += $rel }
        elseif ((Get-Sha256 $f) -ne $h) { $modified += $rel }
    }
    if ($modified.Count -eq 0 -and $missing.Count -eq 0) {
        Write-Host "Değişiklik   : Olaf dosyalarında elle değişiklik yok"
    } else {
        foreach ($f in $modified) { Write-Host "Değişiklik   : .olaf/$f elle değiştirilmiş (olaf-update yedekleyip yeniler; kalıcı ek için .olaf/custom/)" }
        foreach ($f in $missing) { Write-Host "Değişiklik   : .olaf/$f eksik (olaf-update geri yükler)" }
    }
}

# --- Özelleştirmeler ve yedekler
$customDir = Join-Path $o "custom"
$custom = @(Get-ChildItem -LiteralPath $customDir -Filter "*.md" -File -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object { $_.Name }) -join " "
$backups = @(Get-ChildItem -LiteralPath (Join-Path $customDir "backup") -Directory -ErrorAction SilentlyContinue).Count
if (-not $custom) { $custom = "yok" }
if ($backups -gt 0) { $custom = "$custom (yedek: $backups klasör, .olaf/custom/backup/)" }
Write-Host "Özelleştirme : $custom"

# --- Aktif spec (olaf-spec)
$specScript = Join-Path $o "scripts/olaf-spec.ps1"
if ((Test-Path -LiteralPath (Join-Path $o "specs/.active")) -and (Test-Path -LiteralPath $specScript)) {
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try { $specLine = (@(& (Get-Process -Id $PID).Path -NoProfile -ExecutionPolicy Bypass -File $specScript status --hook --root $Root 2> $null) -join "").Trim() } catch { $specLine = "" } finally { $ErrorActionPreference = $prevEap }
    if ($specLine -ne "") { Write-Host ("Spec         : " + ($specLine -replace '^\[olaf-spec\] ', '')) }
}

# --- Hafıza boyutu
$memBytes = [int64]0
foreach ($d in @("memory", "learned-skills")) {
    Get-ChildItem -LiteralPath (Join-Path $o $d) -Filter "*.md" -File -ErrorAction SilentlyContinue | ForEach-Object { $memBytes += $_.Length }
}
Write-Host "Hafıza       : $([math]::Floor($memBytes / 1024)) KB (~$([math]::Floor($memBytes * 10 / 32)) token toplam; ayrıntı: .olaf\scripts\olaf-token-report.ps1)"
