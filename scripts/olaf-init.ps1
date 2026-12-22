<#
==============================================================================
AI OLAF TEAM - OTONOM YAZILIM TAKIMI PROJE ENTEGRASYON MOTORU (olaf-init.ps1)
==============================================================================
Bu PowerShell betiği, çalıştırıldığı herhangi bir projeye "AI Olaf Team" 16
kişilik otonom ekibini bağlar, projenin röntgenini çeker, hafıza ve kural
köprülerini Windows ortamında kurar.
==============================================================================
#>

# Kullanım: olaf-init [-Ide <liste>] [-AgentProfile <ad> | -Agents <liste>] [-Add <liste>] [-Remove <liste>]
#   (--ide, --profile, --agents, --add, --remove biçimi de kabul edilir.)
#   Varsayılan: tüm ajanlar ve yalnızca AGENTS.md. Diğer her şey .olaf/ içindedir.
#   Seçimler .olaf/config dosyasına kaydedilir; olaf-update aynı seçimleri kullanır.
[CmdletBinding()]
param(
    [string]$Ide = "",
    [string]$AgentProfile = "",
    [string]$Agents = "",
    [string]$Add = "",
    [string]$Remove = "",
    [string]$Model = "",
    [switch]$Models,
    [string]$Stack = "",
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$RemainingArgs
)

function Show-OlafHelp {
    Write-Host "Kullanım: olaf-init [--ide <liste>] [--profile <ad> | --agents <liste>] [--add <liste>] [--remove <liste>]"
    Write-Host ""
    Write-Host "--ide (virgülle birden fazla; all = hepsi, none = kökte dosya yok):"
    Write-Host "  agents      AGENTS.md yönlendirmesi (varsayılan; Antigravity, Cursor, Copilot, Cline, Codex okur)"
    Write-Host "  antigravity .agents/workflows/ altında /pm, /olaf-train gibi yerel slash komutları"
    Write-Host "  claude      CLAUDE.md + .claude/agents/olaf-*.md (ajan başına model) + .claude/skills/ (/pm vb.)"
    Write-Host "  skills      .agents/skills/<komut>/SKILL.md (Agent Skills standardı: Codex ve diğer araçlar)"
    Write-Host "  gemini      GEMINI.md yönlendirmesi + .gemini/agents/olaf-*.md (Gemini CLI alt ajanları, ajan başına model)"
    Write-Host "  copilot     .github/copilot-instructions.md + .github/agents/olaf-*.agent.md (VS Code ve Copilot CLI, ajan başına model)"
    Write-Host "  cursor      .cursor/agents/olaf-*.md (Cursor alt ajanları, ajan başına model) + AGENTS.md"
    Write-Host "  codex       .codex/agents/olaf-*.toml (Codex alt ajanları, ajan başına model) + AGENTS.md"
    Write-Host "  vscode      .vscode/tasks.json içinde 'olaf-init' görevi"
    Write-Host ""
    Write-Host "--profile (yalnızca gereken ajanları kur; @pm her zaman kurulur):"
    Write-Host "  full (varsayılan), web, mobile, backend, game, minimal  — tanımlar: core/profiles.conf"
    Write-Host "--agents pm,backend,qa   Ajanları tek tek seç (profil yerine)"
    Write-Host "--add legal,reporter     Mevcut seçime ajan ekle"
    Write-Host "--remove realtime        Mevcut seçimden ajan çıkar (öğrenilmiş hafızası silinmez)"
    Write-Host ""
    Write-Host ""
    Write-Host "Model seçimi (.olaf/config içine kaydedilir, sonraki güncellemelerde korunur):"
    Write-Host "--models                 Etkileşimli seçici: önce orkestratör (@pm), sonra diğer ajanlar, istersen tek tek"
    Write-Host "--model orchestrator=opus,default=sonnet,docs=haiku"
    Write-Host "                         orchestrator (= pm): /pm ve @pm; default: diğer tüm ajanlar; <ajan>: yalnızca o ajan"
    Write-Host "                         Değer: small | medium | large | inherit | auto | gerçek model adı (ör. claude-opus-5-5, gemini-3-pro-preview)"
    Write-Host "                         auto (önerilen): işe göre katman; review'da çok hata çıkaran model atlanır (olaf-model)"
    Write-Host "                         Boş değer ayarı siler (ör. --model default=)"
    Write-Host ""
    Write-Host "Teknoloji (.olaf/config içine kaydedilir):"
    Write-Host "--stack auto             Projedeki teknolojileri otomatik bul (varsayılan; her güncellemede yeniden bakar)"
    Write-Host "--stack python,vue       Teknolojileri kendin seç; yalnızca bu paketlerin kuralları kurulur"
    Write-Host "--stack none             Teknoloji paketi kurma (ajanlar genel kurallarla çalışır)"
    Write-Host "                         Paketler: dotnet java node python go php ruby rust react angular vue svelte"
    Write-Host "                                   flutter react-native android ios (listede olmayan ad da yazılabilir)"
    Write-Host "                         Yeni projede öneri için sohbette: /stack"
}

# GNU tarzı argümanları da destekle (olaf-init.cmd / bash ile aynı kullanım)
if ($RemainingArgs) {
    for ($i = 0; $i -lt $RemainingArgs.Count; $i++) {
        $a = $RemainingArgs[$i]
        $next = if (($i + 1) -lt $RemainingArgs.Count) { $RemainingArgs[$i + 1] } else { "" }
        switch -Regex ($a) {
            '^--ide$' { $Ide = $next; $i++; continue }
            '^--ide=' { $Ide = $a.Substring(6); continue }
            '^--profile$' { $AgentProfile = $next; $i++; continue }
            '^--profile=' { $AgentProfile = $a.Substring(10); continue }
            '^--agents$' { $Agents = $next; $i++; continue }
            '^--agents=' { $Agents = $a.Substring(9); continue }
            '^--add$' { $Add = $next; $i++; continue }
            '^--add=' { $Add = $a.Substring(6); continue }
            '^--remove$' { $Remove = $next; $i++; continue }
            '^--remove=' { $Remove = $a.Substring(9); continue }
            '^--model$' { $Model = if ($Model) { "$Model,$next" } else { $next }; $i++; continue }
            '^--model=' { $v = $a.Substring(8); $Model = if ($Model) { "$Model,$v" } else { $v }; continue }
            '^--models$' { $Models = [switch]$true; continue }
            '^--stack$' { $Stack = $next; $i++; continue }
            '^--stack=' { $Stack = $a.Substring(8); continue }
            '^(--help|-h)$' { Show-OlafHelp; exit 0 }
            default { Write-Host "Bilinmeyen argüman: $a (yardım için --help)"; exit 1 }
        }
    }
}
if ($AgentProfile -and $Agents) {
    Write-Host "HATA: --profile ve --agents birlikte kullanılamaz."
    exit 1
}

$ErrorActionPreference = "Stop"

# UTF-8 Konsol Çıktısı Uyumluluğu (Windows PowerShell 5.1 & PowerShell 7+)
try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
} catch {}
$OutputEncoding = [System.Text.Encoding]::UTF8

# ANSI Renk Kodları veya Düz Metin Uyumluluğu (Windows PowerShell 5.1 & Terminal)
$supportsAnsi = $false
try {
    if ($Host.UI.SupportsVirtualTerminal -or $env:WT_SESSION -or $env:TERM_PROGRAM) {
        $supportsAnsi = $true
    }
} catch {
    $supportsAnsi = $false
}

if ($supportsAnsi) {
    $esc = [char]27
    $cReset = "$esc[0m"
    $cBold = "$esc[1m"
    $cCyan = "$esc[36m"
    $cGreen = "$esc[32m"
    $cYellow = "$esc[33m"
    $cBlue = "$esc[34m"
    $cRed = "$esc[31m"
    $cMagenta = "$esc[35m"
} else {
    $cReset = ""
    $cBold = ""
    $cCyan = ""
    $cGreen = ""
    $cYellow = ""
    $cBlue = ""
    $cRed = ""
    $cMagenta = ""
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

Write-Host "$cBold$cCyan==========================================================================$cReset"
Write-Host "$cBold$cCyan    🚀 AI OLAF TEAM - OTONOM YAZILIM TAKIMI ENTEGRASYON MOTORU (WINDOWS)$cReset"
Write-Host "$cBold$cCyan==========================================================================$cReset"

# 1. AI OLAF TEAM MERKEZİ REPO DİZİNİNİ TESPİT ET
$olafCentralDir = $null

$scriptPath = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($MyInvocation.MyCommand.Path) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} elseif ($MyInvocation.MyCommand.Definition) {
    Split-Path -Parent $MyInvocation.MyCommand.Definition
} else {
    $null
}

$parentScriptDir = if ($scriptPath) { Split-Path -Parent $scriptPath } else { $null }

$candidates = @(
    $env:AI_OLAF_TEAM_DIR,
    [Environment]::GetEnvironmentVariable("AI_OLAF_TEAM_DIR", "User"),
    $parentScriptDir,
    "$HOME\ai-olaf-team",
    "$HOME\Desktop\ai-olaf-team",
    "$HOME\Masaüstü\ai-olaf-team"
)

foreach ($c in $candidates) {
    if ($c -and (Test-Path -LiteralPath (Join-Path $c "base-agents"))) {
        $olafCentralDir = (Resolve-Path -LiteralPath $c).Path
        break
    }
}

if (-not $olafCentralDir -or -not (Test-Path -LiteralPath (Join-Path $olafCentralDir "base-agents"))) {
    Write-Host "$cRed❌ HATA: AI Olaf Team merkezi repo dizini bulunamadı!$cReset"
    Write-Host "Lütfen repo dizinini şu şekilde belirtin: `$env:AI_OLAF_TEAM_DIR = 'C:\path\to\ai-olaf-team'"
    exit 1
}

Write-Host "$cGreen✓ Merkezi Ekip Dizini:$cReset $olafCentralDir"

$targetDir = (Get-Location).Path
$projectName = Split-Path -Leaf $targetDir

Write-Host "$cGreen✓ Hedef Proje Dizini:$cReset  $targetDir"
Write-Host "$cGreen✓ Hedef Proje Adı:$cReset     $projectName"

# Git deposu ve commit edilmemiş dosya kontrolü
$isGitRepo = (git rev-parse --is-inside-work-tree 2>$null) -eq "true"
if ($isGitRepo) {
    $dirtyFiles = git status --porcelain 2>$null
    if ($dirtyFiles) {
        Write-Host "`n$cBold$cYellow⚠️  UYARI: Projenizde henüz commit edilmemiş değişiklikler var!$cReset"
        Write-Host "$cYellow   Olaf entegrasyonu öncesinde mevcut kodlarınızı commit etmeniz veya stash yapmanız önerilir.$cReset"
        Write-Host "$cYellow   (Entegrasyon devam ediyor, ancak Olaf dosyaları ile kendi değişikliklerinizi ayırmaya dikkat edin)$cReset`n"
    } else {
        Write-Host "$cGreen✓ Git Durumu:$cReset Temiz çalışma alanı (Tüm mevcut kodlar commit edilmiş)"
    }
}

# 2. .olaf DİZİN YAPISINI OLUŞTUR
$olafDir = Join-Path $targetDir ".olaf"
$isUpdate = Test-Path -LiteralPath $olafDir
if ($isUpdate) {
    Write-Host "`n$cBold$cCyan🔄 MEVCUT PROJE TESPİT EDİLDİ: AI Olaf Team Güncelleme Modunda...$cReset"
    Write-Host "   ✓ Seçili ajanların DNA'ları güncelleniyor (.olaf/custom/ ve elle değişiklik yedekleri korunur)."
    Write-Host "   ✓ Kurallar (.olaf/OLAF.md), iş akışları (.olaf/workflows) ve IDE köprüleri eşitleniyor."
    Write-Host "   ✓ Projeye özel öğrenilmiş yetenekler (.olaf/learned-skills/) ve hafıza korunuyor."
} else {
    Write-Host "`n$cBlue📂 .olaf Hafıza ve Yetenek Dizinleri Oluşturuluyor...$cReset"
}
$baseAgentsDir = Join-Path $olafDir "base-agents"
$learnedSkillsDir = Join-Path $olafDir "learned-skills"
$memoryDir = Join-Path $olafDir "memory"

New-Item -ItemType Directory -Force -Path $baseAgentsDir | Out-Null
New-Item -ItemType Directory -Force -Path $learnedSkillsDir | Out-Null
New-Item -ItemType Directory -Force -Path $memoryDir | Out-Null

$contextsDir = Join-Path $olafDir "contexts"
$outputsDir = Join-Path $olafDir "outputs"
$templatesDir = Join-Path $olafDir "templates"
New-Item -ItemType Directory -Force -Path $contextsDir | Out-Null
New-Item -ItemType Directory -Force -Path $outputsDir | Out-Null
New-Item -ItemType Directory -Force -Path $templatesDir | Out-Null

# 2a. SÜRÜM, AJAN KATALOĞU VE KAYITLI AYARLAR
function Read-TextFile([string]$path) {
    return [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
}
function Read-Lines([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return @() }
    return @(((Read-TextFile $path) -replace "`r`n", "`n").TrimEnd("`n") -split "`n")
}

$versionSource = Join-Path $olafCentralDir "VERSION"
$olafVersion = if (Test-Path -LiteralPath $versionSource) { (Read-TextFile $versionSource).Trim() } else { "" }
if (-not $olafVersion) { $olafVersion = "0.0.0" }
$olafCommit = "-"
if (Get-Command git -ErrorAction SilentlyContinue) {
    $c = git -C "$olafCentralDir" rev-parse --short HEAD 2>$null
    if ($LASTEXITCODE -eq 0 -and $c) { $olafCommit = "$c".Trim() }
}
$configFile = Join-Path $olafDir "config"
$profilesFile = Join-Path $olafCentralDir "core\profiles.conf"
$modelsFile = Join-Path $olafCentralDir "core\models.conf"

# Katalog: anahtar, no, model, rol, açıklama
$catalog = New-Object System.Collections.Generic.List[object]
foreach ($line in (Read-Lines (Join-Path $olafCentralDir "core\agents.tsv"))) {
    if (-not $line -or $line.StartsWith("#")) { continue }
    $f = $line.Split("`t")
    $catalog.Add([pscustomobject]@{ Key = $f[0]; Num = $f[1]; Tier = $f[2]; Role = $f[3]; Desc = $f[4] })
}
$catalogKeys = @($catalog | ForEach-Object { $_.Key })
function Get-CatalogEntry([string]$key) { return ($catalog | Where-Object { $_.Key -eq $key } | Select-Object -First 1) }

function Get-ConfigValue([string]$key) {
    foreach ($line in (Read-Lines $configFile)) {
        if ($line.StartsWith("$key=")) { return $line.Substring($key.Length + 1).Trim() }
    }
    return ""
}
# Anahtarı günceller; dosyadaki diğer satırlar (model.* gibi kullanıcı ayarları) korunur
function Set-ConfigValue([string]$key, [string]$value) {
    $lines = @(Read-Lines $configFile | Where-Object { $_ -and -not $_.StartsWith("$key=") })
    $lines += "$key=$value"
    [System.IO.File]::WriteAllText($configFile, (($lines -join "`n") + "`n"), $utf8NoBom)
}
function Remove-ConfigValue([string]$key) {
    if (-not (Test-Path -LiteralPath $configFile)) { return }
    $lines = @(Read-Lines $configFile | Where-Object { $_ -and -not $_.StartsWith("$key=") })
    $text = if ($lines.Count -gt 0) { ($lines -join "`n") + "`n" } else { "" }
    [System.IO.File]::WriteAllText($configFile, $text, $utf8NoBom)
}
function Get-ProfileList([string]$name) {
    foreach ($line in (Read-Lines $profilesFile)) {
        if ($line.StartsWith("$name=")) { return $line.Substring($name.Length + 1).Trim() }
    }
    return ""
}
function Split-AgentList([string]$text) {
    return @($text -replace '[@ ]', '' -split ',' | Where-Object { $_ })
}

# Ajan seçimi: --agents > --profile > kayıtlı seçim > full; ardından --add / --remove
$selectedProfile = ""
$rawAgents = ""
if ($Agents) {
    $selectedProfile = "custom"; $rawAgents = $Agents
} elseif ($AgentProfile) {
    $rawAgents = Get-ProfileList $AgentProfile
    if (-not $rawAgents) {
        $known = @(Read-Lines $profilesFile | Where-Object { $_ -and -not $_.StartsWith("#") } | ForEach-Object { $_.Split("=")[0] }) -join " "
        Write-Host "$cRed❌ HATA: Bilinmeyen profil: $AgentProfile$cReset"
        Write-Host "   Mevcut profiller: $known"
        exit 1
    }
    $selectedProfile = $AgentProfile
} elseif (Get-ConfigValue "agents") {
    $selectedProfile = Get-ConfigValue "profile"; $rawAgents = Get-ConfigValue "agents"
} else {
    $selectedProfile = "full"; $rawAgents = "*"
}
if ($rawAgents -eq "*") { $rawAgents = $catalogKeys -join "," }
$wanted = @(Split-AgentList $rawAgents) + @(Split-AgentList $Add)
$removeList = @(Split-AgentList $Remove)
foreach ($a in @($wanted + $removeList)) {
    if ($catalogKeys -notcontains $a) { Write-Host "$cYellow⚠️  Bilinmeyen ajan yok sayıldı: $a$cReset" }
}
if ($removeList -contains "pm") { Write-Host "$cYellow⚠️  @pm orkestra şefidir, kaldırılamaz.$cReset" }
$selectedAgents = @($catalogKeys | Where-Object { $_ -eq "pm" -or (($wanted -contains $_) -and ($removeList -notcontains $_)) })
$selectedCsv = $selectedAgents -join ","
if (($Add -or $Remove) -and $selectedProfile -ne "custom") {
    # Profilden sapıldıysa artık özel seçimdir
    $profileCsv = Get-ProfileList $selectedProfile
    if ($profileCsv -eq "*") { $profileCsv = $catalogKeys -join "," }
    if ($profileCsv -ne $selectedCsv) { $selectedProfile = "custom" }
}

# 2a-2. MODEL SEÇİMİ
# Öncelik: @pm → model.pm > model.orchestrator > katalog; diğerleri → model.<ajan> > model.default > katalog
# Değer: small | medium | large | inherit | auto | gerçek model adı. Araca göre çeviri: core/models.conf
# auto (ya da ayar yok): katalog katmanı; review geçmişi kötüyse bir üst katman (scripts/olaf-model.ps1)
$autoTiers = @{}
$modelTools = @("claude", "gemini", "cursor", "copilot", "codex")
foreach ($toolName in $modelTools) { $autoTiers[$toolName] = @{} }
if (Test-Path -LiteralPath (Join-Path $targetDir ".olaf/memory/model-log.tsv")) {
    foreach ($toolName in $modelTools) {
        try {
            foreach ($line in @(& (Join-Path $olafCentralDir "scripts/olaf-model.ps1") tiers --ide $toolName --root $targetDir --catalog (Join-Path $olafCentralDir "core/agents.tsv"))) {
                $f = $line -split "`t"
                $autoTiers[$toolName][$f[0]] = $f[1]
            }
        } catch { Write-Host "$cYellow⚠️  Model geçmişi okunamadı: $($_.Exception.Message)$cReset" }
    }
}
# Araç verilmezse geçmiş katılmaz: temel katman ya da elle seçilen model
function Get-AgentTier([string]$key, [string]$tool = "") {
    if ($key -eq "pm") {
        $v = Get-ConfigValue "model.pm"
        if (-not $v) { $v = Get-ConfigValue "model.orchestrator" }
    } else {
        $v = Get-ConfigValue "model.$key"
        if (-not $v) { $v = Get-ConfigValue "model.default" }
    }
    if ($v -and $v -ne "auto") { return $v }
    if ($tool -and $autoTiers[$tool].ContainsKey($key)) { return $autoTiers[$tool][$key] }
    return (Get-CatalogEntry $key).Tier
}

function Test-ModelValue([string]$value) {
    return ($value -cmatch '^[A-Za-z0-9._:/@\[\]-]*$')
}

# orchestrator|pm → model.orchestrator, default → model.default, <ajan> → model.<ajan>; boş değer siler
function Set-AgentModel([string]$key, [string]$value) {
    if (@("orchestrator", "orkestrator", "pm") -contains $key) {
        $key = "orchestrator"; Remove-ConfigValue "model.pm"
    } elseif (@("default", "others", "diger") -contains $key) {
        $key = "default"
    } elseif ($catalogKeys -notcontains $key) {
        Write-Host "$cYellow⚠️  Bilinmeyen ajan, model ayarı yok sayıldı: $key$cReset"
        return
    }
    if (-not (Test-ModelValue $value)) {
        Write-Host "$cYellow⚠️  Geçersiz model adı yok sayıldı: $value$cReset"
        return
    }
    if ($value) { Set-ConfigValue "model.$key" $value } else { Remove-ConfigValue "model.$key" }
}

if ($Model) {
    foreach ($pair in ($Model -split ',')) {
        $pair = $pair -replace '[@ ]', ''
        if (-not $pair) { continue }
        $eq = $pair.IndexOf('=')
        if ($eq -lt 0) {
            Write-Host "$cYellow⚠️  --model biçimi ajan=model olmalı, yok sayıldı: $pair$cReset"
            continue
        }
        Set-AgentModel $pair.Substring(0, $eq) $pair.Substring($eq + 1)
    }
}

# Etkileşimli seçici (--models). Girdi yönlendirilmişse stdin'den okunur.
function Read-OlafLine {
    if ([Console]::IsInputRedirected) {
        $l = [Console]::In.ReadLine()
        if ($null -eq $l) { return "" }
        return $l
    }
    return (Read-Host)
}
function Read-ModelChoice([string]$label, [string]$current, [bool]$allowReset) {
    Write-Host "$cBold$label$cReset (şu an: $cCyan$current$cReset)"
    Write-Host "   1) large   en güçlü   (Claude: opus,   Gemini: pro)"
    Write-Host "   2) medium  dengeli    (Claude: sonnet, Gemini: flash)"
    Write-Host "   3) small   hızlı/ucuz (Claude: haiku,  Gemini: flash-lite)"
    Write-Host "   4) inherit IDE'de seçili ana model"
    if ($allowReset) { Write-Host "   0) otomatik (önerilen: ajanın katmanı + hata geçmişi)" }
    Write-Host "   ya da model adını yazın (ör. claude-opus-5-5, sonnet, gemini-3-pro-preview); Enter = değiştirme"
    while ($true) {
        Write-Host -NoNewline "   > "
        $ans = (Read-OlafLine) -replace ' ', ''
        switch ($ans) {
            "" { return "-" }
            "1" { return "large" }
            "2" { return "medium" }
            "3" { return "small" }
            "4" { return "inherit" }
        }
        if ($ans -eq "0") {
            if ($allowReset) { return "" }
            Write-Host "   Geçersiz seçim."
            continue
        }
        if (Test-ModelValue $ans) { return $ans }
        Write-Host "   Geçersiz model adı."
    }
}

if ($Models) {
    Write-Host "`n$cMagenta$cBold🧠 MODEL SEÇİMİ$cReset"
    $ans = Read-ModelChoice "Orkestratör (@pm, /pm) modeli" (Get-AgentTier "pm") $false
    if ($ans -ne "-") { Set-AgentModel "orchestrator" $ans }
    $curDefault = Get-ConfigValue "model.default"
    if (-not $curDefault) { $curDefault = "otomatik" }
    $ans = Read-ModelChoice "Diğer tüm ajanların modeli" $curDefault $true
    if ($ans -ne "-") { Set-AgentModel "default" $ans }
    Write-Host -NoNewline "Ajanları tek tek ayarlamak ister misiniz? [e/H] "
    $ans = Read-OlafLine
    if (@("e", "E", "y", "Y", "evet", "yes") -contains $ans) {
        Write-Host "   Her ajan için: Enter = değiştirme, 1-4 veya model adı, '-' = genel ayara dön"
        foreach ($k in $selectedAgents) {
            if ($k -eq "pm") { continue }
            Write-Host -NoNewline ("   @{0,-9} [{1}] > " -f $k, (Get-AgentTier $k))
            $ans = (Read-OlafLine) -replace ' ', ''
            switch ($ans) {
                "" { }
                "-" { Set-AgentModel $k "" }
                "1" { Set-AgentModel $k "large" }
                "2" { Set-AgentModel $k "medium" }
                "3" { Set-AgentModel $k "small" }
                "4" { Set-AgentModel $k "inherit" }
                default { Set-AgentModel $k $ans }
            }
        }
    }
    Write-Host "$cGreen✓ Model seçimleri .olaf/config dosyasına kaydedildi.$cReset"
}

# Model değerini bir aracın anlayacağı ada çevirir. Katman → core/models.conf;
# başka bir model ailesine ait ad (ör. Claude için gemini-*) → inherit (aracın ana modeli)
function Get-ModelFamily([string]$value) {
    $v = $value.ToLowerInvariant()
    if ($v -match '^(haiku|sonnet|opus|fable)' -or $v -eq "best" -or $v -match 'claude|anthropic') { return "claude" }
    if ($v -match '^(gemini|gemma|auto-)' -or @("pro", "flash", "flash-lite", "auto") -contains $v) { return "gemini" }
    if ($v -match '^(gpt|o[0-9]|codex|chatgpt)') { return "openai" }
    return "other"
}
$foreignWarned = @{}
function Get-IdeModel([string]$ide, [string]$value) {
    if (-not $value -or $value -eq "inherit") { return "inherit" }
    # Katman ya da kısa ad: .olaf/config tier.<araç>.<katman> > core/models.conf
    $isTier = @("small", "medium", "large") -contains $value
    if ($isTier) { $own = Get-ConfigValue "tier.$ide.$value"; if ($own) { return $own } }
    if ($value -cmatch '^[a-z-]+$') {
        foreach ($line in (Read-Lines $modelsFile)) {
            if ($line.StartsWith("$ide.$value=")) { return $line.Substring($ide.Length + $value.Length + 2).Trim() }
        }
    }
    if ($isTier) { return "inherit" }
    $fam = Get-ModelFamily $value
    $valid = switch ($ide) {
        # birden çok sağlayıcı; yalnızca başka aracın kısa adları geçersizdir
        "cursor" { @("haiku", "sonnet", "opus", "fable", "best", "pro", "flash", "flash-lite") -cnotcontains $value }
        "copilot" { @("haiku", "sonnet", "opus", "fable", "best", "pro", "flash", "flash-lite") -cnotcontains $value }
        "codex" { @("openai", "other") -contains $fam }
        default { $fam -eq "other" -or $fam -eq $ide }
    }
    if ($valid) {
        # Aynı Claude modeli Copilot'ta noktalı, Cursor'da tireli yazılır (claude-opus-5.5 / claude-opus-5-5)
        if ($ide -eq "copilot") { return ($value -creplace '^(claude-[a-z]+-[0-9]+)-([0-9]{1,2})$', '$1.$2') }
        if ($ide -eq "cursor") { return ($value -creplace '^(claude-[a-z]+-[0-9]+)\.([0-9]{1,2})$', '$1-$2') }
        return $value
    }
    if (-not $foreignWarned.ContainsKey("$ide`:$value")) {
        $foreignWarned["$ide`:$value"] = $true
        Write-Host "$cYellow   ⚠️  '$value' bir $ide modeli değil; $ide tarafında ana model (inherit) kullanılacak.$cReset"
    }
    return "inherit"
}

# 2b. ELLE DEĞİŞTİRİLMİŞ DOSYALARIN YEDEĞİ (önceki kurulumun özetine göre)
function Get-Sha256([string]$path) {
    return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
}
$manifestFile = Join-Path $olafDir "manifest.sha256"
$backupStamp = (Get-Date).ToString("yyyyMMdd-HHmmss")
$backupDir = Join-Path $olafDir "custom\backup\$backupStamp"
$oldManifest = @()
$backedUp = 0
foreach ($line in (Read-Lines $manifestFile)) {
    $idx = $line.IndexOf("  ")
    if ($idx -lt 1) { continue }
    $h = $line.Substring(0, $idx); $rel = $line.Substring($idx + 2)
    $oldManifest += $rel
    $f = Join-Path $olafDir $rel
    if ((Test-Path -LiteralPath $f) -and ((Get-Sha256 $f) -ne $h)) {
        $dst = Join-Path $backupDir $rel
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
        Copy-Item -LiteralPath $f -Destination $dst -Force
        $backedUp++
    }
}
if ($backedUp -gt 0) {
    Write-Host "$cYellow⚠️  Elle değiştirilmiş $backedUp Olaf dosyası güncellemeden önce yedeklendi: .olaf/custom/backup/$backupStamp/$cReset"
    Write-Host "$cYellow   Kalıcı ekler için .olaf/custom/<ajan>.md kullanın; o klasöre güncelleme dokunmaz.$cReset"
}
New-Item -ItemType Directory -Force -Path (Join-Path $olafDir "custom") | Out-Null

# Şablonları kopyala
$templatesSource = Join-Path $olafCentralDir "templates"
if (Test-Path $templatesSource) {
    Get-ChildItem -LiteralPath $templatesSource -Filter "*.md" -File | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $templatesDir -Force
    }
}

# Seçilen ajanların DNA dosyalarını kopyala (train/ ve ref/ ekleri dahil); seçilmeyenleri kaldır
$baseAgentsSource = Join-Path $olafCentralDir "base-agents"
function Get-AgentSourceFiles($entry) {
    $list = @()
    foreach ($rel in @("$($entry.Num)-$($entry.Key)-agent.md", "train/$($entry.Num)-$($entry.Key)-agent.md")) {
        if (Test-Path -LiteralPath (Join-Path $baseAgentsSource $rel)) { $list += "base-agents/$rel" }
    }
    $refDir = Join-Path $baseAgentsSource "ref"
    if (Test-Path -LiteralPath $refDir) {
        Get-ChildItem -LiteralPath $refDir -Filter "$($entry.Num)-*.md" -File | Sort-Object Name | ForEach-Object { $list += "base-agents/ref/$($_.Name)" }
    }
    return $list
}
foreach ($entry in $catalog) {
    foreach ($rel in (Get-AgentSourceFiles $entry)) {
        $dst = Join-Path $olafDir $rel
        if ($selectedAgents -contains $entry.Key) {
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
            Copy-Item -LiteralPath (Join-Path $olafCentralDir $rel) -Destination $dst -Force
        } elseif (Test-Path -LiteralPath $dst) {
            Remove-Item -LiteralPath $dst -Force
        }
    }
}
foreach ($d in @("train", "ref")) {
    $sub = Join-Path $baseAgentsDir $d
    if ((Test-Path -LiteralPath $sub) -and -not (Get-ChildItem -LiteralPath $sub -Force | Select-Object -First 1)) {
        Remove-Item -LiteralPath $sub -Force
    }
}

# 3. SEÇİLEN AJANLAR İÇİN LEARNED-SKILLS DOSYALARINI BAŞLAT (mevcut hafıza korunur)
$agentsList = @($selectedAgents | ForEach-Object { $e = Get-CatalogEntry $_; @{ Key = $e.Key; Role = $e.Role; Tag = "@$($e.Key)" } })

$templateSkillPath = Join-Path $olafCentralDir "templates\learned-skill-template.md"
$currentDate = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")

if (Test-Path -LiteralPath $templateSkillPath) {
    $templateSkillContent = [System.IO.File]::ReadAllText($templateSkillPath, [System.Text.Encoding]::UTF8)
    foreach ($agent in $agentsList) {
        $skillFile = Join-Path $learnedSkillsDir "$($agent.Key)-skills.md"
        if (-not (Test-Path -LiteralPath $skillFile)) {
            $content = $templateSkillContent.Replace("{{AGENT_NAME}}", "$($agent.Key.ToUpper()) AGENT")
            $content = $content.Replace("{{AGENT_ROLE}}", $agent.Role)
            $content = $content.Replace("{{AGENT_TAG}}", $agent.Tag)
            $content = $content.Replace("{{LAST_UPDATED}}", $currentDate)
            $content = $content.Replace("{{TRAINING_STATUS}}", "EĞİTİM BEKLİYOR")
            [System.IO.File]::WriteAllText($skillFile, $content, $utf8NoBom)
        }
    }
}

# 4. ACTIVE SPRINT BAŞLAT
$activeSprintFile = Join-Path $memoryDir "active-sprint.md"
$templateSprintPath = Join-Path $olafCentralDir "templates\active-sprint-template.md"

if ((-not (Test-Path -LiteralPath $activeSprintFile)) -and (Test-Path -LiteralPath $templateSprintPath)) {
    $sprintContent = [System.IO.File]::ReadAllText($templateSprintPath, [System.Text.Encoding]::UTF8)
    $sprintContent = $sprintContent.Replace("{{SPRINT_TITLE}}", "Sprint 01 - Proje Kurulumu ve Başlangıç")
    $sprintContent = $sprintContent.Replace("{{SPRINT_START_DATE}}", $currentDate)
    $sprintContent = $sprintContent.Replace("{{SPRINT_GOAL}}", "Projenin analizi, mimari temelleri ve ilk sürüm hedefleri")
    [System.IO.File]::WriteAllText($activeSprintFile, $sprintContent, $utf8NoBom)
}

# 5. PROJE TÜRÜNÜ TESPİT ET (BROWNFIELD / GREENFIELD)
Write-Host "`n$cBlue🔍 Proje Röntgeni Çekiliyor ve Kod Taraması Yapılıyor...$cReset"

$sourceExtensions = @(
    "*.cs", "*.java", "*.kt", "*.kts", "*.dart", "*.swift", "*.m", "*.h", "*.cpp", "*.c",
    "*.ts", "*.tsx", "*.js", "*.jsx", "*.vue", "*.svelte", "*.html",
    "*.py", "*.go", "*.rs", "*.php", "*.rb",
    "package.json", "pom.xml", "build.gradle*", "settings.gradle*", "*.csproj", "*.sln",
    "AndroidManifest.xml", "pubspec.yaml", "Cargo.toml", "go.mod", "requirements.txt",
    "Pipfile", "pyproject.toml", "composer.json", "Gemfile",
    "*.gd", "project.godot", "*.uproject"
)
$excludeDirSet = @(".olaf", ".git", "node_modules", "bin", "obj", ".vs", "dist", "build", ".next", ".nuxt", "vendor", ".gradle", ".idea", "Pods", ".dart_tool", ".godot", ".claude", ".cursor", ".agents", ".gemini")

$srcFiles = @()

try {
    # 1. Kök dizindeki dosyalar
    $rootFiles = Get-ChildItem -LiteralPath $targetDir -File -ErrorAction SilentlyContinue
    if ($rootFiles) {
        foreach ($file in $rootFiles) {
            foreach ($pattern in $sourceExtensions) {
                if ($file.Name -like $pattern) {
                    $srcFiles += $file
                    break
                }
            }
        }
    }

    # 2. Üst seviye alt dizinler (hariç tutulanlar taranmaz)
    $subDirs = Get-ChildItem -LiteralPath $targetDir -Directory -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -notin $excludeDirSet -and $_.Name -notmatch "^\."
    }
    if ($subDirs) {
        foreach ($dir in $subDirs) {
            $subFiles = Get-ChildItem -LiteralPath $dir.FullName -Recurse -File -Depth 10 -ErrorAction SilentlyContinue
            if ($subFiles) {
                foreach ($file in $subFiles) {
                    $fullName = $file.FullName
                    $isExcluded = $false
                    foreach ($ex in $excludeDirSet) {
                        if ($fullName -match "[\\/]($([regex]::Escape($ex)))[\\/]") {
                            $isExcluded = $true
                            break
                        }
                    }
                    if (-not $isExcluded) {
                        foreach ($pattern in $sourceExtensions) {
                            if ($file.Name -like $pattern) {
                                $srcFiles += $file
                                break
                            }
                        }
                    }
                }
            }
        }
    }
} catch {
    # Tarama sırasında erişim hatası olursa akışı kesme
}

$srcCount = $srcFiles.Count
$isBrownfield = $srcCount -gt 0

# 6. RÖNTGEN ANALİZİ VE PROJECT BRAIN DOLDURMA
$detectedStack = ""
$trainingFlagFile = Join-Path $memoryDir "TRAINING_REQUIRED.flag"

if ($isBrownfield) {
    $projectType = "BROWNFIELD (Mevcut Kod Tabanı)"
    $trainingStatus = "EĞİTİM GEREKLİ (/olaf-train çalıştırılmalı)"
    Write-Host "$cYellow⚡ Proje Türü:$cReset $projectType ($srcCount kaynak dosya/paket tespit edildi)"
    
    [System.IO.File]::WriteAllText($trainingFlagFile, "Bu projede mevcut kaynak kodlar tespit edildi. Lütfen /olaf-train komutunu çalıştırarak ajanları eğitin.`n", $utf8NoBom)
    
    Write-Host "$cBlue📋 Paket ve Teknoloji Analizi Yapılıyor...$cReset"
    
    # Android (Kotlin / Java / Gradle)
    $hasAndroidDir = Test-Path -LiteralPath (Join-Path $targetDir "android")
    $hasAppGradle = (Test-Path -LiteralPath (Join-Path $targetDir "app\build.gradle")) -or (Test-Path -LiteralPath (Join-Path $targetDir "android\app\build.gradle"))
    $hasManifest = (Get-ChildItem -LiteralPath $targetDir -Filter "AndroidManifest.xml" -Recurse -Depth 5 -ErrorAction SilentlyContinue | Select-Object -First 1)
    $hasKotlin = (Get-ChildItem -LiteralPath $targetDir -Filter "*.kt" -Recurse -Depth 8 -ErrorAction SilentlyContinue | Select-Object -First 1)

    if ($hasAndroidDir -or $hasAppGradle -or $hasManifest) {
        $lang = if ($hasKotlin) { "Kotlin (Android Native)" } else { "Java (Android Native)" }
        $detectedStack += "- Mobil: Android Projesi tespit edildi ($lang).`n"
        $detectedStack += "  * Gradle derleme altyapısı ve Android manifest mevcut.`n"
        if ($hasKotlin) {
            $detectedStack += "  * Diller: Kotlin (*.kt)`n"
        }
    }

    # Flutter
    if (Test-Path -LiteralPath (Join-Path $targetDir "pubspec.yaml")) {
        $detectedStack += "- Mobil/Cross-Platform: Flutter projesi tespit edildi (pubspec.yaml).`n"
    }

    # iOS / Swift
    if ((Test-Path -LiteralPath (Join-Path $targetDir "Podfile")) -or (Get-ChildItem -LiteralPath $targetDir -Filter "*.xcodeproj" -Depth 2 -ErrorAction SilentlyContinue)) {
        $detectedStack += "- Mobil: iOS Projesi tespit edildi (Xcode / CocoaPods).`n"
    }

    # .NET / C#
    $csprojFiles = Get-ChildItem -LiteralPath $targetDir -Filter "*.csproj" -Recurse -Depth 5 -ErrorAction SilentlyContinue | Select-Object -First 5
    $slnFiles = Get-ChildItem -LiteralPath $targetDir -Filter "*.sln" -Depth 2 -ErrorAction SilentlyContinue
    if ($csprojFiles -or $slnFiles) {
        $detectedStack += "- Backend: .NET / C# tespit edildi.`n"
        foreach ($csproj in $csprojFiles) {
            $relPath = if ($csproj.FullName.Length -gt $targetDir.Length) {
                $csproj.FullName.Substring($targetDir.Length).TrimStart('\', '/')
            } else {
                $csproj.Name
            }
            $detectedStack += "  * Proje: $relPath`n"
        }
    }
    
    # Node / Web / Mobil
    $pkgJsonPath = Join-Path $targetDir "package.json"
    if (Test-Path -LiteralPath $pkgJsonPath) {
        $detectedStack += "- JavaScript/TypeScript Ekosistemi tespit edildi (package.json).`n"
        $pkgContent = [System.IO.File]::ReadAllText($pkgJsonPath, [System.Text.Encoding]::UTF8)
        if ($pkgContent -match "react-native" -or $pkgContent -match "expo") {
            $detectedStack += "  * Mobil: React Native / Expo tespit edildi.`n"
        }
        if ($pkgContent -match '"react"') {
            $detectedStack += "  * Web: React tespit edildi.`n"
        } elseif ($pkgContent -match "@angular") {
            $detectedStack += "  * Web: Angular tespit edildi.`n"
        } elseif ($pkgContent -match '"vue"') {
            $detectedStack += "  * Web: Vue.js tespit edildi.`n"
        }
    }
    
    # Java (Maven / Gradle)
    if ((Test-Path -LiteralPath (Join-Path $targetDir "pom.xml")) -or (Test-Path -LiteralPath (Join-Path $targetDir "build.gradle")) -or (Test-Path -LiteralPath (Join-Path $targetDir "build.gradle.kts"))) {
        $detectedStack += "- Java Ekosistemi tespit edildi (Maven/Gradle).`n"
    }
    
    # Python
    if ((Test-Path -LiteralPath (Join-Path $targetDir "requirements.txt")) -or (Test-Path -LiteralPath (Join-Path $targetDir "pyproject.toml"))) {
        $detectedStack += "- Python Ekosistemi tespit edildi.`n"
    }
    
    # Go
    if (Test-Path -LiteralPath (Join-Path $targetDir "go.mod")) {
        $detectedStack += "- Backend: Go Ekosistemi tespit edildi (go.mod).`n"
    }

    # Rust
    if (Test-Path -LiteralPath (Join-Path $targetDir "Cargo.toml")) {
        $detectedStack += "- Sistem/Backend: Rust Ekosistemi tespit edildi (Cargo.toml).`n"
    }

    # PHP
    if (Test-Path -LiteralPath (Join-Path $targetDir "composer.json")) {
        $detectedStack += "- Web/Backend: PHP Ekosistemi tespit edildi (composer.json).`n"
    }

    # Docker
    if ((Test-Path -LiteralPath (Join-Path $targetDir "Dockerfile")) -or (Test-Path -LiteralPath (Join-Path $targetDir "docker-compose.yml"))) {
        $detectedStack += "- DevOps: Docker / Docker Compose mevcut.`n"
    }
    
    # GitHub Actions
    if (Test-Path -LiteralPath (Join-Path $targetDir ".github\workflows")) {
        $detectedStack += "- CI/CD: GitHub Actions iş akışları mevcut.`n"
    }
    
    # Klasör Özeti
    $treeItems = Get-ChildItem -LiteralPath $targetDir -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -notmatch "^\." -and $_.Name -notin $excludeDirSet
    } | Select-Object -First 35
    $treeSummary = ($treeItems | ForEach-Object { $_.Name }) -join "`n"

} else {
    $projectType = "GREENFIELD (Sıfırdan Proje)"
    $trainingStatus = "HAZIR (Sıfırdan Mimari Başlatılabilir)"
    Write-Host "$cGreen🌱 Proje Türü:$cReset $projectType (Boş proje dizini)"
    if (Test-Path -LiteralPath $trainingFlagFile) { Remove-Item -LiteralPath $trainingFlagFile -Force }
    $detectedStack = "Henüz kod eklenmedi. Sıfırdan mimari kurgusu için @pm hazır bekliyor.`n"
    $treeSummary = "."
}

# project-brain.md dosyasını şablondan doldur (Yalnızca yeni projede; mevcut mimari hafıza korunur)
$templateBrainPath = Join-Path $olafCentralDir "templates\project-brain-template.md"
$brainFile = Join-Path $memoryDir "project-brain.md"

if (-not (Test-Path -LiteralPath $brainFile)) {
    if (Test-Path -LiteralPath $templateBrainPath) {
        $brainContent = [System.IO.File]::ReadAllText($templateBrainPath, [System.Text.Encoding]::UTF8)
        $brainContent = $brainContent.Replace("{{PROJECT_NAME}}", $projectName)
        $brainContent = $brainContent.Replace("{{PROJECT_TYPE}}", $projectType)
        $brainContent = $brainContent.Replace("{{CREATED_AT}}", $currentDate)
        $brainContent = $brainContent.Replace("{{LAST_UPDATED}}", $currentDate)
        $brainContent = $brainContent.Replace("{{TRAINING_STATUS}}", $trainingStatus)
        $brainContent = $brainContent.Replace("{{PROJECT_GOAL}}", "$projectName projesinin hedefleri ve isterleri")
        $brainContent = $brainContent.Replace("{{TARGET_AUDIENCE}}", "Kullanıcılar ve Sistem İstemcileri")

        $codeFence = '```'
        $brainContent += @"

---

## KEY: init-scan
### 🔎 OLAF-INIT İLK RÖNTGEN BULGULARI:
$detectedStack
### 📁 TESPİT EDİLEN KLASÖR AĞACI:
$codeFence
$treeSummary
$codeFence
"@
        [System.IO.File]::WriteAllText($brainFile, $brainContent, $utf8NoBom)
    }
} else {
    Write-Host "$cGreen✓ Proje Beyni (project-brain.md) mevcut, mimari hafıza korundu.$cReset"
}

# 6b. TEKNOLOJİ PAKETLERİ (stacks/): tespit veya --stack ile seçim
# Kimlikler stacks/stacks.tsv içindedir. Her paketin yalnızca ajanlara ait bölümleri
# .olaf/stack/<ajan>.md dosyalarına yazılır; ajan yalnızca kendi dosyasını okur (az token).
$stacksDir = Join-Path $olafCentralDir "stacks"
$stkCatalog = New-Object System.Collections.Generic.List[object]
foreach ($line in (Read-Lines (Join-Path $stacksDir "stacks.tsv"))) {
    if (-not $line -or $line.StartsWith("#")) { continue }
    $f = $line.Split("`t")
    $stkCatalog.Add([pscustomobject]@{ Id = $f[0]; Area = $f[1]; Name = $f[2] })
}
$stkIds = @($stkCatalog | ForEach-Object { $_.Id })
function Get-StackName([string]$id) {
    foreach ($s in $stkCatalog) { if ($s.Id -ceq $id) { return $s.Name } }
    return ""
}
# Yaygın adları paket kimliğine çevirir (ör. spring → java, nextjs → react)
function Get-StackAlias([string]$name) {
    switch -CaseSensitive ($name) {
        { @(".net", "net", "csharp", "c#", "aspnet", "asp.net", "aspnetcore") -ccontains $_ } { return "dotnet" }
        { @("spring", "springboot", "spring-boot", "jvm") -ccontains $_ } { return "java" }
        { @("nodejs", "node.js", "express", "nestjs", "nest", "fastify") -ccontains $_ } { return "node" }
        { @("django", "fastapi", "flask", "py") -ccontains $_ } { return "python" }
        { @("golang") -ccontains $_ } { return "go" }
        { @("laravel", "symfony") -ccontains $_ } { return "php" }
        { @("rails", "ror") -ccontains $_ } { return "ruby" }
        { @("next", "nextjs", "next.js") -ccontains $_ } { return "react" }
        { @("nuxt", "nuxtjs", "vuejs", "vue.js") -ccontains $_ } { return "vue" }
        { @("sveltekit") -ccontains $_ } { return "svelte" }
        { @("rn", "expo", "reactnative", "react_native") -ccontains $_ } { return "react-native" }
        { @("compose", "jetpack-compose") -ccontains $_ } { return "android" }
        { @("swift", "swiftui") -ccontains $_ } { return "ios" }
        { @("dart") -ccontains $_ } { return "flutter" }
    }
    return $name
}
function Test-StackManifestName([string]$n) {
    foreach ($p in @("*.csproj", "*.fsproj", "*.sln", "pom.xml", "build.gradle", "build.gradle.kts", "package.json", "pyproject.toml",
                     "requirements*.txt", "Pipfile", "setup.py", "manage.py", "go.mod", "Cargo.toml", "composer.json", "Gemfile",
                     "pubspec.yaml", "project.pbxproj", "Package.swift", "project.godot", "*.uproject", "ProjectVersion.txt")) {
        if ($n -clike $p) { return $true }
    }
    return $false
}
# Projenin kök ve 3 alt klasör derinliğindeki manifest dosyalarından teknolojileri bulur
function Get-DetectedStacks {
    $prune = @("node_modules", ".git", ".olaf", "vendor", "dist", "build", "bin", "obj", "Pods", ".venv", "venv", ".dart_tool", ".gradle", "target", ".godot", "Library", ".claude")
    $has = New-Object System.Collections.Generic.List[string]
    $queue = New-Object System.Collections.Generic.Queue[object]
    $queue.Enqueue(@($targetDir, 0))
    while ($queue.Count -gt 0) {
        $item = $queue.Dequeue()
        foreach ($e in @(Get-ChildItem -LiteralPath $item[0] -Force -ErrorAction SilentlyContinue)) {
            if ($e.PSIsContainer) {
                if ($item[1] -lt 3 -and ($prune -cnotcontains $e.Name)) { $queue.Enqueue(@($e.FullName, ($item[1] + 1))) }
                continue
            }
            $n = $e.Name
            if (-not (Test-StackManifestName $n)) { continue }
            $c = ""
            if (@("build.gradle", "build.gradle.kts", "package.json", "pubspec.yaml") -ccontains $n) {
                try { $c = [System.IO.File]::ReadAllText($e.FullName, [System.Text.Encoding]::UTF8) } catch { $c = "" }
            }
            $add = @()
            if ($n -clike "*.csproj" -or $n -clike "*.fsproj" -or $n -clike "*.sln") { $add += "dotnet" }
            elseif ($n -ceq "pom.xml") { $add += "java" }
            elseif ($n -ceq "build.gradle" -or $n -ceq "build.gradle.kts") {
                if ($c.Contains("springframework") -or $c.Contains("io.ktor") -or $c.Contains("quarkus") -or $c.Contains("micronaut")) { $add += "java" }
                if ($c.Contains("com.android")) { $add += "android-gradle" }
            }
            elseif ($n -ceq "package.json") {
                $front = $false
                if ($c.Contains('"react-native"') -or $c.Contains('"expo"')) { $add += "react-native"; $front = $true }
                elseif ($c.Contains('"react"')) { $add += "react"; $front = $true }
                if ($c.Contains('"@angular/core"')) { $add += "angular"; $front = $true }
                if ($c.Contains('"vue"') -or $c.Contains('"nuxt"')) { $add += "vue"; $front = $true }
                if ($c.Contains('"svelte"') -or $c.Contains('"@sveltejs/kit"')) { $add += "svelte"; $front = $true }
                $backendDeps = @('"express"', '"fastify"', '"@nestjs/core"', '"koa"', '"hono"', '"@hapi/hapi"', '"next"', '"nuxt"', '"@sveltejs/kit"')
                $isBackend = $false
                foreach ($d in $backendDeps) { if ($c.Contains($d)) { $isBackend = $true } }
                if ($isBackend -or -not $front) { $add += "node" }
            }
            elseif ($n -ceq "pyproject.toml" -or $n -clike "requirements*.txt" -or $n -ceq "Pipfile" -or $n -ceq "setup.py" -or $n -ceq "manage.py") { $add += "python" }
            elseif ($n -ceq "go.mod") { $add += "go" }
            elseif ($n -ceq "Cargo.toml") { $add += "rust" }
            elseif ($n -ceq "composer.json") { $add += "php" }
            elseif ($n -ceq "Gemfile") { $add += "ruby" }
            elseif ($n -ceq "pubspec.yaml") { if ($c.Contains("flutter")) { $add += "flutter" } }
            elseif ($n -ceq "project.pbxproj" -or $n -ceq "Package.swift") { $add += "ios-xcode" }
            elseif ($n -ceq "project.godot") { $add += "godot" }
            elseif ($n -clike "*.uproject") { $add += "unreal" }
            elseif ($n -ceq "ProjectVersion.txt") { if ((Split-Path -Leaf $item[0]) -ceq "ProjectSettings") { $add += "unity" } }
            foreach ($a in $add) { if (-not $has.Contains($a)) { $has.Add($a) } }
        }
    }
    # Flutter ve React Native kendi android/ios klasörlerini taşır: yerel sayılmaz
    if (-not ($has.Contains("flutter") -or $has.Contains("react-native"))) {
        if ($has.Contains("android-gradle")) { $has.Add("android") }
        if ($has.Contains("ios-xcode")) { $has.Add("ios") }
    }
    # Godot/Unity C# projelerindeki .csproj/.sln oyun motorunundur: .NET (ASP.NET) backend kuralları yüklenmez
    if ($has.Contains("godot") -or $has.Contains("unity")) { [void]$has.Remove("dotnet") }
    return (@($stkIds | Where-Object { $has.Contains($_) }) -join ",")
}
# Virgüllü listeyi temizler: küçük harf, takma adlar, tekrarlar; bilinenler katalog sırasıyla, bilinmeyenler sonda
function Get-NormalizedStacks([string]$text) {
    $known = New-Object System.Collections.Generic.List[string]
    $unknown = New-Object System.Collections.Generic.List[string]
    foreach ($item in (($text -replace ' ', '').ToLowerInvariant() -split ',')) {
        if (-not $item) { continue }
        if ($item -cnotmatch '^[a-z0-9.+#_-]+$') { Write-Host "$cYellow⚠️  Geçersiz teknoloji adı yok sayıldı: $item$cReset"; continue }
        $item = Get-StackAlias $item
        if ($stkIds -ccontains $item) { if (-not $known.Contains($item)) { $known.Add($item) } }
        elseif (-not $unknown.Contains($item)) { $unknown.Add($item) }
    }
    $out = @($stkIds | Where-Object { $known.Contains($_) }) + @($unknown)
    return ($out -join ",")
}

$detectedIds = Get-DetectedStacks
$stackMode = Get-ConfigValue "stack.mode"
if (-not $Stack) { if ($stackMode -ne "manual") { $stackMode = "auto" } }
elseif ($Stack -eq "auto") { $stackMode = "auto" }
else { $stackMode = "manual" }
if ($stackMode -eq "auto") { $stackCsv = $detectedIds }
elseif ($Stack -eq "none") { $stackCsv = "" }
elseif ($Stack) { $stackCsv = Get-NormalizedStacks $Stack }
else { $stackCsv = Get-ConfigValue "stack" }
Set-ConfigValue "stack" $stackCsv
Set-ConfigValue "stack.mode" $stackMode

# .olaf/stack/<ajan>.md: seçilen paketlerden yalnızca o ajanın bölümleri
$olafStackDir = Join-Path $olafDir "stack"
if (Test-Path -LiteralPath $olafStackDir) { Remove-Item -LiteralPath $olafStackDir -Recurse -Force }
$stackFiles = New-Object System.Collections.Generic.List[string]
$stackIdList = @($stackCsv -split ',' | Where-Object { $_ })
$stackNoPack = @($stackIdList | Where-Object { -not (Test-Path -LiteralPath (Join-Path $stacksDir "$_.md")) }) -join ", "
foreach ($k in $selectedAgents) {
    $body = ""
    foreach ($sid in $stackIdList) {
        $packFile = Join-Path $stacksDir "$sid.md"
        if (-not (Test-Path -LiteralPath $packFile)) { continue }
        $sec = New-Object System.Collections.Generic.List[string]
        $on = $false
        foreach ($line in (Read-Lines $packFile)) {
            if (-not $on) { if ($line -ceq "## KEY: $k") { $on = $true }; continue }
            if ($line.StartsWith("#")) { break }
            $sec.Add($line)
        }
        while ($sec.Count -gt 0 -and $sec[$sec.Count - 1].Trim() -eq "") { $sec.RemoveAt($sec.Count - 1) }
        while ($sec.Count -gt 0 -and $sec[0].Trim() -eq "") { $sec.RemoveAt(0) }
        if ($sec.Count -eq 0) { continue }
        $body += "`n## $(Get-StackName $sid)`n" + ($sec -join "`n") + "`n"
    }
    if (-not $body) { continue }
    New-Item -ItemType Directory -Force -Path $olafStackDir | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $olafStackDir "$k.md"), "# @$k teknoloji kuralları (olaf-init üretir; kalıcı ekler için .olaf/custom/$k.md)`n$body", $utf8NoBom)
    $stackFiles.Add("stack/$k.md")
}
$stacksTsv = Join-Path $stacksDir "stacks.tsv"
if (Test-Path -LiteralPath $stacksTsv) { Copy-Item -LiteralPath $stacksTsv -Destination (Join-Path $olafDir "stacks.tsv") -Force }
$stackLabel = if ($stackCsv) { $stackCsv -replace ',', ', ' } else { "henüz seçilmedi" }

# 7. ÇEKİRDEK KURALLAR, İŞ AKIŞLARI VE BETİKLER (.olaf/ İÇİNE)
Write-Host "`n$cBlue📦 Kurallar, iş akışları ve betikler .olaf/ klasörüne kopyalanıyor...$cReset"

# Ana protokol (tek kaynak): .olaf/OLAF.md
$coreRules = Join-Path $olafCentralDir "core\OLAF.md"
# {{AGENT_LIST}} satırı yalnızca kurulu ajanlarla doldurulur (her mesajda yüklendiği için kısa tutulur)
$agentLine = @($selectedAgents | ForEach-Object { "@$_ $((Get-CatalogEntry $_).Num)" }) -join " · "
if (Test-Path -LiteralPath $coreRules) {
    $olafLines = @(Read-Lines $coreRules | ForEach-Object { if ($_ -eq "{{AGENT_LIST}}") { $agentLine } else { $_.Replace("{{STACK}}", $stackLabel) } })
    [System.IO.File]::WriteAllText((Join-Path $olafDir "OLAF.md"), (($olafLines -join "`n") + "`n"), $utf8NoBom)
}
# Kurulu ajanlar ve etkin model katmanları (ajanlar ve /pm burayı okur)
$tsv = @(
    "# Kurulu ajanlar (olaf-init üretir; modeli değiştirmek için: olaf-init --models veya --model <ajan>=<model>)",
    "# ajan`tno`tmodel`trol"
)
foreach ($k in $selectedAgents) {
    $e = Get-CatalogEntry $k
    $tsv += "$k`t$($e.Num)`t$(Get-AgentTier $k)`t$($e.Role)"
}
[System.IO.File]::WriteAllText((Join-Path $olafDir "agents.tsv"), (($tsv -join "`n") + "`n"), $utf8NoBom)
Copy-Item -LiteralPath $modelsFile -Destination (Join-Path $olafDir "models.conf") -Force   # olaf-model katmanı aracın model adına buradan çevirir
# İhtiyaç anında okunan ek kural dosyaları (varsa): .olaf/rules/
$coreRulesDir = Join-Path $olafCentralDir "core\rules"
if (Test-Path -LiteralPath $coreRulesDir) {
    $olafRulesDir = Join-Path $olafDir "rules"
    New-Item -ItemType Directory -Force -Path $olafRulesDir | Out-Null
    Get-ChildItem -LiteralPath $coreRulesDir -Filter "*.md" -File | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $olafRulesDir -Force
    }
}

# Slash iş akışları: .olaf/workflows/
$olafWorkflowsDir = Join-Path $olafDir "workflows"
New-Item -ItemType Directory -Force -Path $olafWorkflowsDir | Out-Null
$centralWorkflows = @(Get-ChildItem -LiteralPath (Join-Path $olafCentralDir "workflows") -Filter "*.md" -File)
foreach ($wf in $centralWorkflows) {
    Copy-Item -LiteralPath $wf.FullName -Destination $olafWorkflowsDir -Force
}

# Worktree, hafıza sorgu ve commit koruma betikleri: .olaf/scripts/
$olafScriptsDir = Join-Path $olafDir "scripts"
New-Item -ItemType Directory -Force -Path $olafScriptsDir | Out-Null
foreach ($s in @("olaf-worktree.ps1", "olaf-worktree.sh", "olaf-query-memory.ps1", "olaf-query-memory.sh", "olaf-token-report.ps1", "olaf-token-report.sh", "olaf-status.ps1", "olaf-status.sh", "olaf-doctor.ps1", "olaf-doctor.sh", "olaf-pre-commit-guard.sh",
                  "olaf-board.sh", "olaf-board.ps1", "olaf-budget.sh", "olaf-budget.ps1", "olaf-knowledge.sh", "olaf-knowledge.ps1", "olaf-stats.sh", "olaf-stats.ps1", "olaf-spec.sh", "olaf-spec.ps1", "olaf-model.sh", "olaf-model.ps1", "olaf-build-hide.sh")) {
    $src = Join-Path $olafCentralDir "scripts\$s"
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $olafScriptsDir $s) -Force
    }
}

# Ajan kalite testleri (/olaf-eval): .olaf/evals/ (results/ ve work/ korunur; örnek çözümler dağıtılmaz)
$centralEvals = Join-Path $olafCentralDir "evals"
if (Test-Path -LiteralPath (Join-Path $centralEvals "tasks")) {
    $olafEvalsDir = Join-Path $olafDir "evals"
    foreach ($d in @("tasks", "fixtures", "lib")) {
        $dst = Join-Path $olafEvalsDir $d
        if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Recurse -Force }
    }
    New-Item -ItemType Directory -Force -Path $olafEvalsDir | Out-Null
    foreach ($d in @("tasks", "fixtures", "lib")) {
        Copy-Item -LiteralPath (Join-Path $centralEvals $d) -Destination $olafEvalsDir -Recurse -Force
    }
    Get-ChildItem -LiteralPath (Join-Path $olafEvalsDir "tasks") -Directory | ForEach-Object {
        foreach ($r in @("reference", "reference.answer.md")) {
            $rp = Join-Path $_.FullName $r
            if (Test-Path -LiteralPath $rp) { Remove-Item -LiteralPath $rp -Recurse -Force }
        }
    }
    foreach ($f in @("olaf-eval.sh", "olaf-eval.ps1", "README.md")) {
        Copy-Item -LiteralPath (Join-Path $centralEvals $f) -Destination (Join-Path $olafEvalsDir $f) -Force
    }
}

# .olaf/ klasörü kendi kendini git'ten gizler (projenin .gitignore dosyasına dokunulmaz)
[System.IO.File]::WriteAllText((Join-Path $olafDir ".gitignore"), "# AI Olaf Team: bu klasörün tamamı yereldir, commit edilmez.`n*`n", $utf8NoBom)

# 8. IDE KÖPRÜLERİ (VARSAYILAN: YALNIZCA AGENTS.md)
$olafMarkBegin = "<!-- >>> AI OLAF TEAM (olaf-init tarafından yönetilir) >>> -->"
$olafMarkEnd = "<!-- <<< AI OLAF TEAM <<< -->"
$legacyMark = "AI OLAF TEAM - MERKEZİ ORKESTRASYON"
$managedFile = Join-Path $olafDir "managed-paths"
$managedPaths = New-Object System.Collections.Generic.List[string]

$pointerBlock = @(
    $olafMarkBegin,
    "# AI Olaf Team",
    "",
    "Bu projede AI Olaf Team (16 uzman ajan) kuruludur. Tüm kurallar, ajanlar, iş akışları ve hafıza ``.olaf/`` klasöründedir.",
    "",
    "- Göreve başlamadan önce ``.olaf/OLAF.md`` dosyasını oku ve oradaki protokole uy.",
    "- ``/pm``, ``/olaf-train``, ``/report`` gibi slash komutları ``.olaf/workflows/<komut>.md`` dosyalarındadır; kullanıcı böyle bir komut yazdığında ilgili dosyayı okuyup adımlarını uygula.",
    "- ``.olaf/`` içeriğini ve bu bloğu asla commit etme.",
    $olafMarkEnd
) -join "`n"

function Test-GitTracked([string]$rel) {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return $false }
    git -C "$targetDir" ls-files --error-unmatch -- "$rel" 2>$null | Out-Null
    return ($LASTEXITCODE -eq 0)
}

# Metinden işaretler arasındaki bloğu çıkarır ve sondaki boş satırları kırpar
function Remove-MarkedBlock([string]$text, [string]$begin, [string]$end) {
    $out = New-Object System.Collections.Generic.List[string]
    $skip = $false
    foreach ($line in ($text -replace "`r`n", "`n" -split "`n")) {
        if (-not $skip -and $line -eq $begin) { $skip = $true; continue }
        if ($skip -and $line -eq $end) { $skip = $false; continue }
        if (-not $skip) { $out.Add($line) }
    }
    while ($out.Count -gt 0 -and $out[$out.Count - 1].Trim() -eq "") { $out.RemoveAt($out.Count - 1) }
    if ($out.Count -eq 0) { return "" }
    return (($out -join "`n") + "`n")
}

# Bir dosyadan Olaf işaretli bloğu çıkarır; dosyada başka bir şey kalmazsa siler
function Remove-OlafBlock([string]$file) {
    if (-not (Test-Path -LiteralPath $file)) { return }
    $text = Read-TextFile $file
    if (-not $text.Contains($olafMarkBegin)) { return }
    $rest = Remove-MarkedBlock $text $olafMarkBegin $olafMarkEnd
    if ($rest.Trim() -eq "") {
        Remove-Item -LiteralPath $file -Force
    } else {
        [System.IO.File]::WriteAllText($file, $rest, $utf8NoBom)
    }
}

# Projenin kendi CLAUDE.md dosyası var mı (Olaf bloğu dışında içerik)?
function Test-OwnClaudeMd {
    foreach ($rel in @("CLAUDE.md", ".claude/CLAUDE.md")) {
        $f = Join-Path $targetDir $rel
        if (-not (Test-Path -LiteralPath $f)) { continue }
        $text = Read-TextFile $f
        if ($text.Contains($olafMarkBegin)) { $text = Remove-MarkedBlock $text $olafMarkBegin $olafMarkEnd }
        if ($text.Trim() -ne "") { return $true }
    }
    return $false
}

# Bir köprü dosyasına işaretçi bloğunu yazar (kullanıcının kendi içeriği korunur)
function Write-Pointer([string]$rel) {
    $file = Join-Path $targetDir $rel
    $parent = Split-Path -Parent $file
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    if ((Test-Path -LiteralPath $file) -and (Read-TextFile $file).Contains($legacyMark)) {
        # Eski sürümün tam kopyası: tamamen Olaf'a ait, yenisiyle değiştirilir
        Remove-Item -LiteralPath $file -Force
    }
    Remove-OlafBlock $file
    if (Test-Path -LiteralPath $file) {
        # Kullanıcının kendi dosyası: blok sona eklenir, dosya Olaf'a ait sayılmaz
        $existing = (Read-TextFile $file) -replace "`r`n", "`n"
        [System.IO.File]::WriteAllText($file, "$existing`n$pointerBlock`n", $utf8NoBom)
        if (Test-GitTracked $rel) {
            Write-Host "$cYellow   ⚠️  $rel git tarafından izleniyor; Olaf bloğu sona eklendi, commit ederken bu bloğu dışarıda bırakın.$cReset"
        }
    } else {
        [System.IO.File]::WriteAllText($file, "$pointerBlock`n", $utf8NoBom)
        $managedPaths.Add($rel)
    }
    Write-Host "$cGreen   ✓ $rel$cReset"
}

# Antigravity yerel slash komutları: .agents/workflows/ altında küçük yönlendirme dosyaları
function Write-AntigravityWorkflows {
    $dir = Join-Path $targetDir ".agents\workflows"
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    foreach ($wf in $centralWorkflows) {
        $name = $wf.BaseName
        $content = @(
            "---",
            "description: AI Olaf Team /$name iş akışı",
            "---",
            $olafMarkBegin,
            "``.olaf/workflows/$name.md`` dosyasını oku ve oradaki adımları sırasıyla uygula. Kullanıcının bu komutla birlikte yazdığı metni görevin girdisi olarak kullan.",
            $olafMarkEnd
        ) -join "`n"
        [System.IO.File]::WriteAllText((Join-Path $dir "$name.md"), "$content`n", $utf8NoBom)
        $managedPaths.Add(".agents/workflows/$name.md")
    }
    Write-Host "$cGreen   ✓ .agents/workflows/ (Antigravity slash komutları)$cReset"
}

function Remove-DirIfEmpty([string]$dir) {
    if ((Test-Path -LiteralPath $dir) -and -not (Get-ChildItem -LiteralPath $dir -Force | Select-Object -First 1)) {
        Remove-Item -LiteralPath $dir -Force
    }
}

# Olaf'ın .agent(s)/workflows altına yazdığı dosyaları kaldırır (kullanıcınınkilere dokunmaz)
function Remove-AntigravityWorkflows {
    foreach ($relDir in @(".agents\workflows", ".agent\workflows")) {
        $dir = Join-Path $targetDir $relDir
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        foreach ($wf in $centralWorkflows) {
            $target = Join-Path $dir $wf.Name
            if (-not (Test-Path -LiteralPath $target)) { continue }
            $text = Read-TextFile $target
            $firstLine = ($text -split "`n")[0]
            $isOlaf = $text.Contains($olafMarkBegin) -or
                ($text -eq (Read-TextFile $wf.FullName)) -or
                ($firstLine -match ("^# .*/" + [regex]::Escape($wf.BaseName) + "([^a-z-]|$)"))
            if ($isOlaf) { Remove-Item -LiteralPath $target -Force }
        }
        Remove-DirIfEmpty $dir
        Remove-DirIfEmpty (Split-Path -Parent $dir)
    }
}

# İş akışı dosyasının ilk satırından kısa başlık: "# 🚀 /olaf-train - Otonom ..." → "Otonom ..."
function Get-WorkflowTitle([string]$path) {
    $first = (Read-Lines $path)[0]
    $t = $first -replace '^#\s*', ''
    $t = $t -replace '^[^/]*/[a-z-]+\s*', ''
    $t = $t -replace '^(—|–|-|:)\s*', ''
    return $t.Replace('"', '')
}

# Agent Skills standardında (SKILL.md) slash komutları: <dizin>/<komut>/SKILL.md
function Write-WorkflowSkills([string]$base, [string]$label) {
    # /pm ve /orchestrate-parallel orkestratör modeliyle çalışır: önerilen large, inherit = ana model (yalnızca Claude Code)
    $modelLine = ""
    if ($base -eq ".claude/skills") {
        $om = Get-IdeModel "claude" (Get-AgentTier "pm" "claude")
        if ($om -ne "inherit") { $modelLine = "model: $om" }
    }
    foreach ($wf in $centralWorkflows) {
        $name = $wf.BaseName
        $file = Join-Path $targetDir "$base/$name/SKILL.md"
        if ((Test-Path -LiteralPath $file) -and -not (Read-TextFile $file).Contains($olafMarkBegin)) {
            Write-Host "$cYellow   ⚠️  $base/$name/SKILL.md size ait, dokunulmadı.$cReset"
            continue
        }
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $file) | Out-Null
        $head = @(
            "---",
            "name: $name",
            "description: `"AI Olaf Team /$name iş akışı — $(Get-WorkflowTitle $wf.FullName)`"",
            "disable-model-invocation: true"
        )
        if ($modelLine -and @("pm", "orchestrate-parallel") -contains $name) { $head += $modelLine }
        $content = $head + @(
            "---",
            $olafMarkBegin,
            "``.olaf/workflows/$name.md`` dosyasını oku ve oradaki adımları sırasıyla uygula. Kullanıcının bu komutla birlikte yazdığı metni görevin girdisi olarak kullan. Genel protokol: ``.olaf/OLAF.md``.",
            $olafMarkEnd
        ) -join "`n"
        [System.IO.File]::WriteAllText($file, "$content`n", $utf8NoBom)
        $managedPaths.Add("$base/$name/SKILL.md")
    }
    Write-Host "$cGreen   ✓ $base/ ($label)$cReset"
}

# Olaf'ın yazdığı SKILL.md dosyalarını kaldırır (kullanıcınınkilere dokunmaz)
function Remove-WorkflowSkills([string]$base) {
    $dir = Join-Path $targetDir $base
    if (-not (Test-Path -LiteralPath $dir)) { return }
    Get-ChildItem -LiteralPath $dir -Directory | ForEach-Object {
        $f = Join-Path $_.FullName "SKILL.md"
        if ((Test-Path -LiteralPath $f) -and (Read-TextFile $f).Contains($olafMarkBegin)) {
            Remove-Item -LiteralPath $f -Force
            Remove-DirIfEmpty $_.FullName
        }
    }
    Remove-DirIfEmpty $dir
    Remove-DirIfEmpty (Split-Path -Parent $dir)
}

# Alt ajan gövdesi (Claude Code ve Gemini CLI aynı ince yönlendirmeyi kullanır)
function Get-SubagentBody([string]$k, $e) {
    return @(
        $olafMarkBegin,
        "Sen AI Olaf Team'in @$k ajanısın ($($e.Role)). İşe başlamadan önce sırayla oku ve uy:",
        "1. ``.olaf/base-agents/$($e.Num)-$k-agent.md`` (rolün, kuralların, çıktı biçimin)",
        "2. ``.olaf/learned-skills/$k-skills.md`` (bu projeye özel hafızan; büyükse yalnızca gereken bölümü oku)",
        "3. ``.olaf/stack/$k.md`` ve ``.olaf/custom/$k.md`` (varsa; projenin teknoloji kuralları ve kullanıcının kalıcı ekleri)",
        "4. Sana verilen görev brief'i (``.olaf/contexts/TASK-XX-brief.md``)",
        "Genel protokol ``.olaf/OLAF.md`` dosyasındadır. Ana sohbetin geçmişini görmezsin; eksik bilgiyi bu dosyalardan al.",
        $olafMarkEnd
    )
}

# Claude Code alt ajanları: .claude/agents/olaf-<ajan>.md (ince yönlendirme + model)
function Write-ClaudeAgents {
    $dir = Join-Path $targetDir ".claude/agents"
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    foreach ($k in $selectedAgents) {
        $e = Get-CatalogEntry $k
        $content = @(
            "---",
            "name: olaf-$k",
            "description: `"AI Olaf Team @$k ($($e.Role)). $($e.Desc)`"",
            "model: $(Get-IdeModel "claude" (Get-AgentTier $k "claude"))",
            "---"
        ) + (Get-SubagentBody $k $e) -join "`n"
        [System.IO.File]::WriteAllText((Join-Path $dir "olaf-$k.md"), "$content`n", $utf8NoBom)
        $managedPaths.Add(".claude/agents/olaf-$k.md")
    }
    Write-Host "$cGreen   ✓ .claude/agents/olaf-*.md ($($selectedAgents.Count) alt ajan, ajan başına model)$cReset"
}

# Diğer araçların alt ajanları (inherit ise model satırı yazılmaz):
#   gemini .gemini/agents/olaf-X.md · cursor .cursor/agents/olaf-X.md
#   copilot .github/agents/olaf-X.agent.md · codex .codex/agents/olaf-X.toml
function Get-ToolAgentDir([string]$tool) { if ($tool -eq "copilot") { return ".github/agents" }; return ".$tool/agents" }
function Get-ToolAgentExt([string]$tool) { if ($tool -eq "copilot") { return "agent.md" }; if ($tool -eq "codex") { return "toml" }; return "md" }
function Write-ToolAgents([string]$tool, [string]$label) {
    $rel = Get-ToolAgentDir $tool; $ext = Get-ToolAgentExt $tool
    $dir = Join-Path $targetDir $rel
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    foreach ($k in $selectedAgents) {
        $e = Get-CatalogEntry $k
        $file = Join-Path $dir "olaf-$k.$ext"
        if (Test-Path -LiteralPath $file) {   # Olaf'ınkiler az önce silindi: kalan dosya kullanıcınındır
            Write-Host "$cYellow   ⚠️  $rel/olaf-$k.$ext size ait, dokunulmadı.$cReset"; continue
        }
        $m = Get-IdeModel $tool (Get-AgentTier $k $tool)
        $desc = "AI Olaf Team @$k ($($e.Role)). $($e.Desc)"
        if ($tool -eq "codex") {
            $head = @("name = `"olaf-$k`"", "description = `"$desc`"")
            if ($m -ne "inherit") { $head += "model = `"$m`"" }
            $content = $head + @("developer_instructions = '''") + (Get-SubagentBody $k $e) + @("'''") -join "`n"
        } else {
            $head = @("---", "name: olaf-$k", "description: `"$desc`"")
            if ($m -ne "inherit") { $head += "model: $m" }
            $content = $head + @("---") + (Get-SubagentBody $k $e) -join "`n"
        }
        [System.IO.File]::WriteAllText($file, "$content`n", $utf8NoBom)
        $managedPaths.Add("$rel/olaf-$k.$ext")
    }
    Write-Host "$cGreen   ✓ $rel/olaf-*.$ext ($($selectedAgents.Count) $label alt ajanı, ajan başına model)$cReset"
}

# Yalnızca Olaf işaretli dosyaları siler; klasörler yalnızca boş kaldıysa kaldırılır
function Remove-ToolAgents([string]$tool) {
    $dir = Join-Path $targetDir (Get-ToolAgentDir $tool)
    if (-not (Test-Path -LiteralPath $dir)) { return }
    Get-ChildItem -LiteralPath $dir -Filter "olaf-*.$(Get-ToolAgentExt $tool)" -File | ForEach-Object {
        if ((Read-TextFile $_.FullName).Contains($olafMarkBegin)) { Remove-Item -LiteralPath $_.FullName -Force }
    }
    Remove-DirIfEmpty $dir
    Remove-DirIfEmpty (Split-Path -Parent $dir)
}

function Remove-ClaudeAgents {
    $dir = Join-Path $targetDir ".claude/agents"
    if (-not (Test-Path -LiteralPath $dir)) { return }
    Get-ChildItem -LiteralPath $dir -Filter "olaf-*.md" -File | ForEach-Object {
        if ((Read-TextFile $_.FullName).Contains($olafMarkBegin)) { Remove-Item -LiteralPath $_.FullName -Force }
    }
    Remove-DirIfEmpty $dir
    Remove-DirIfEmpty (Join-Path $targetDir ".claude")
}

# Claude Code kancaları: .claude/settings.local.json (Claude Code bu dosyayı zaten git dışında tutar)
#   SessionStart: okunmamış oturum devrini bağlama ekler; UserPromptSubmit: token bütçesini denetler.
#   Eşik altında kanca hiçbir şey yazmaz, yani mesaj başına token maliyeti yoktur.
$claudeHooksContent = @(
    '{',
    '  "hooks": {',
    '    "SessionStart": [',
    '      {',
    '        "matcher": "startup|clear|compact",',
    '        "hooks": [',
    '          {',
    '            "type": "command",',
    '            "command": "bash \"$CLAUDE_PROJECT_DIR/.olaf/scripts/olaf-budget.sh\" --hook start"',
    '          }',
    '        ]',
    '      }',
    '    ],',
    '    "UserPromptSubmit": [',
    '      {',
    '        "hooks": [',
    '          {',
    '            "type": "command",',
    '            "command": "bash \"$CLAUDE_PROJECT_DIR/.olaf/scripts/olaf-budget.sh\" --hook prompt"',
    '          }',
    '        ]',
    '      }',
    '    ]',
    '  }',
    '}'
) -join "`n"

# Update-ClaudeHooks write|remove : dosya yoksa Olaf'ınkini yazar; kullanıcının dosyası varsa
# (ör. izin listesi) yalnızca Olaf kancalarını ekler/çıkarır, diğer ayarlara dokunmaz.
function Update-ClaudeHooks([string]$mode) {
    $f = Join-Path $targetDir ".claude/settings.local.json"
    if ($mode -eq "write" -and -not (Test-Path -LiteralPath $f)) {
        New-Item -ItemType Directory -Force -Path (Join-Path $targetDir ".claude") | Out-Null
        [System.IO.File]::WriteAllText($f, "$claudeHooksContent`n", $utf8NoBom)
        $managedPaths.Add(".claude/settings.local.json")
        Write-Host "$cGreen   ✓ .claude/settings.local.json (token bütçesi ve oturum devri kancaları)$cReset"
        return
    }
    if (-not (Test-Path -LiteralPath $f)) { return }
    if (((Read-TextFile $f) -replace "`r`n", "`n").TrimEnd("`n") -eq $claudeHooksContent) {
        if ($mode -eq "remove") { Remove-Item -LiteralPath $f -Force } else { $managedPaths.Add(".claude/settings.local.json") }
        return
    }
    try { $json = (Read-TextFile $f) | ConvertFrom-Json } catch {
        Write-Host "$cYellow   ⚠️  .claude/settings.local.json okunamadı (geçersiz JSON?); kancalar eklenmedi.$cReset"
        return
    }
    if ($null -eq $json) { $json = New-Object psobject }
    $ours = $claudeHooksContent | ConvertFrom-Json
    if ($null -eq $json.hooks) { $json | Add-Member -NotePropertyName hooks -NotePropertyValue (New-Object psobject) -Force }
    foreach ($ev in @("SessionStart", "UserPromptSubmit")) {
        $kept = @()
        if ($null -ne $json.hooks.$ev) { $kept = @($json.hooks.$ev | Where-Object { -not (($_ | ConvertTo-Json -Depth 20 -Compress).Contains("olaf-budget.sh")) }) }
        if ($mode -eq "write") { $kept += @($ours.hooks.$ev) }
        if ($kept.Count -gt 0) { $json.hooks | Add-Member -NotePropertyName $ev -NotePropertyValue $kept -Force }
        elseif ($null -ne $json.hooks.PSObject.Properties[$ev]) { $json.hooks.PSObject.Properties.Remove($ev) }
    }
    if (@($json.hooks.PSObject.Properties).Count -eq 0) { $json.PSObject.Properties.Remove("hooks") }
    if (@($json.PSObject.Properties).Count -eq 0) { Remove-Item -LiteralPath $f -Force; return }
    [System.IO.File]::WriteAllText($f, (($json | ConvertTo-Json -Depth 20) + "`n"), $utf8NoBom)
    if ($mode -eq "write") { Write-Host "$cGreen   ✓ .claude/settings.local.json içine Olaf kancaları eklendi (diğer ayarlar korundu)$cReset" }
}

$vscodeTasksContent = @(
    '{',
    '  "version": "2.0.0",',
    '  "tasks": [',
    '    {',
    '      "label": "Olaf Team: Projeyi Tara ve Güncelle",',
    '      "type": "shell",',
    '      "command": "olaf-init",',
    '      "problemMatcher": [],',
    '      "group": {',
    '        "kind": "build",',
    '        "isDefault": true',
    '      },',
    '      "presentation": {',
    '        "echo": true,',
    '        "reveal": "always",',
    '        "focus": false,',
    '        "panel": "shared"',
    '      }',
    '    }',
    '  ]',
    '}'
) -join "`n"

function Test-OlafTasksJson([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return $false }
    return (((Read-TextFile $path) -replace "`r`n", "`n").Trim() -eq $vscodeTasksContent)
}

# Seçilen köprüler: -Ide > kayıtlı seçim > eski kurulumdan geçiş > varsayılan (agents)
if (-not $Ide) { $Ide = Get-ConfigValue "ide" }
if (-not $Ide) {
    $Ide = "agents"
    # Eski sürümle kurulmuş projede Antigravity slash komutları kullanılıyordu; kırılmasın
    if ((Test-Path -LiteralPath (Join-Path $targetDir ".agent\workflows\pm.md")) -or (Test-Path -LiteralPath (Join-Path $targetDir ".agents\workflows\pm.md"))) {
        $Ide = "agents,antigravity"
    }
}
if ($Ide -eq "all") { $Ide = "agents,antigravity,claude,skills,gemini,copilot,cursor,codex,vscode" }
# Cursor ve Codex genel protokolü AGENTS.md'den okur
if ($Ide -match '(^|,)(cursor|codex)(,|$)' -and $Ide -notmatch '(^|,)agents(,|$)') { $Ide = "agents,$Ide" }
Set-ConfigValue "ide" $Ide
Set-ConfigValue "profile" $selectedProfile
Set-ConfigValue "agents" $selectedCsv

$ideList = @($Ide -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ })
foreach ($i in $ideList) {
    if (@("agents", "antigravity", "claude", "skills", "gemini", "copilot", "cursor", "codex", "vscode", "none") -notcontains $i) {
        Write-Host "$cYellow⚠️  Bilinmeyen -Ide değeri yok sayıldı: $i$cReset"
    }
}

# Eski sürümlerin dağıttığı dosyaları temizle (yalnızca Olaf'a ait olanlar)
$legacyCleaned = 0
foreach ($rel in @("GEMINI.md", "AGENTS.md", "CLAUDE.md", ".cursorrules", ".clinerules", ".idx\airules.md", ".gemini\styleguide.md", ".github\copilot-instructions.md")) {
    $f = Join-Path $targetDir $rel
    if ((Test-Path -LiteralPath $f) -and (Read-TextFile $f).Contains($legacyMark)) {
        Remove-Item -LiteralPath $f -Force
        $legacyCleaned++
    }
}
Remove-DirIfEmpty (Join-Path $targetDir ".idx")
Remove-DirIfEmpty (Join-Path $targetDir ".gemini")
Remove-AntigravityWorkflows
$tasksFile = Join-Path $targetDir ".vscode\tasks.json"
if ((Test-OlafTasksJson $tasksFile) -and ($ideList -notcontains "vscode")) {
    Remove-Item -LiteralPath $tasksFile -Force
    Remove-DirIfEmpty (Join-Path $targetDir ".vscode")
}
# Eski sürümün projenin .gitignore dosyasına eklediği bloğu kaldır
$gitignoreFile = Join-Path $targetDir ".gitignore"
if (Test-Path -LiteralPath $gitignoreFile) {
    $giText = Read-TextFile $gitignoreFile
    if ($giText.Contains(">>> AI OLAF TEAM - LOCAL WORKSPACE")) {
        $giLines = $giText -replace "`r`n", "`n" -split "`n"
        $giBegin = $giLines | Where-Object { $_ -like "# >>> AI OLAF TEAM - LOCAL WORKSPACE*" } | Select-Object -First 1
        $giEnd = $giLines | Where-Object { $_ -like "# <<< AI OLAF TEAM - LOCAL WORKSPACE*" } | Select-Object -First 1
        $giRest = Remove-MarkedBlock $giText $giBegin $giEnd
        if ($giRest.Trim() -eq "") {
            Remove-Item -LiteralPath $gitignoreFile -Force
        } else {
            [System.IO.File]::WriteAllText($gitignoreFile, $giRest, $utf8NoBom)
        }
        $legacyCleaned++
    }
}
if ($legacyCleaned -gt 0) {
    Write-Host "$cGreen✓ Eski sürümden kalan dağınık Olaf dosyaları temizlendi.$cReset"
}

Write-Host "$cBlue🌉 IDE köprüleri kuruluyor (-Ide $Ide)...$cReset"
$pointerTargets = [ordered]@{ "agents" = "AGENTS.md"; "claude" = "CLAUDE.md"; "gemini" = "GEMINI.md"; "copilot" = ".github/copilot-instructions.md" }
foreach ($key in $pointerTargets.Keys) {
    $rel = $pointerTargets[$key]
    if ($ideList -contains $key) {
        Write-Pointer $rel
    } else {
        Remove-OlafBlock (Join-Path $targetDir $rel)
    }
}
Remove-DirIfEmpty (Join-Path $targetDir ".github")
# Claude Code, projede CLAUDE.md varken AGENTS.md'yi okumaz. -Ide claude seçilmediyse işaretçi
# git'e girmeyen CLAUDE.local.md dosyasına yazılır (izlenen CLAUDE.md'ye dokunulmaz).
$claudeLocalNote = $false
if (($ideList -contains "agents") -and ($ideList -notcontains "claude") -and (Test-OwnClaudeMd)) {
    Write-Pointer "CLAUDE.local.md"
    $claudeLocalNote = $true
} else {
    Remove-OlafBlock (Join-Path $targetDir "CLAUDE.local.md")
}

if ($ideList -contains "antigravity") {
    Write-AntigravityWorkflows
}

# Yerel formatlar: önce eski çıktıyı temizle (ajan/profil değişmiş olabilir), sonra seçiliyse yeniden yaz
if ($ideList -notcontains "claude") { Update-ClaudeHooks "remove" }
Remove-ClaudeAgents
foreach ($toolName in @("gemini", "cursor", "copilot", "codex")) { Remove-ToolAgents $toolName }
Remove-WorkflowSkills ".claude/skills"
Remove-WorkflowSkills ".agents/skills"
if ($ideList -contains "claude") {
    Write-ClaudeAgents
    Write-WorkflowSkills ".claude/skills" "Claude Code slash komutları"
    Update-ClaudeHooks "write"
}
if ($ideList -contains "gemini") { Write-ToolAgents "gemini" "Gemini CLI" }
if ($ideList -contains "cursor") { Write-ToolAgents "cursor" "Cursor" }
if ($ideList -contains "copilot") { Write-ToolAgents "copilot" "Copilot" }
if ($ideList -contains "codex") { Write-ToolAgents "codex" "Codex" }
if ($ideList -contains "skills") {
    Write-WorkflowSkills ".agents/skills" "Agent Skills: Codex ve SKILL.md okuyan araçlar"
}

if ($ideList -contains "vscode") {
    if (-not (Test-Path -LiteralPath $tasksFile)) {
        New-Item -ItemType Directory -Force -Path (Join-Path $targetDir ".vscode") | Out-Null
        [System.IO.File]::WriteAllText($tasksFile, "$vscodeTasksContent`n", $utf8NoBom)
    }
    if (Test-OlafTasksJson $tasksFile) { $managedPaths.Add(".vscode/tasks.json") }
    Write-Host "$cGreen   ✓ .vscode/tasks.json$cReset"
}

if ($managedPaths.Count -eq 0) {
    [System.IO.File]::WriteAllText($managedFile, "", $utf8NoBom)
    Write-Host "$cGreen   ✓ Proje kökünde yeni dosya oluşturulmadı (yalnızca .olaf/).$cReset"
} else {
    [System.IO.File]::WriteAllText($managedFile, (($managedPaths -join "`n") + "`n"), $utf8NoBom)
}

# 9. GİT İZOLASYONU (YEREL EXCLUDE; PROJENİN .gitignore DOSYASINA DOKUNULMAZ)
$gitDir = Join-Path $targetDir ".git"
if (Test-Path -LiteralPath $gitDir -PathType Container) {
    try {
        Write-Host "`n$cBlue🛡️  Git İzolasyonu Yapılandırılıyor (.git/info/exclude)...$cReset"
        $gitInfoDir = Join-Path $gitDir "info"
        New-Item -ItemType Directory -Force -Path $gitInfoDir | Out-Null
        $excludeFile = Join-Path $gitInfoDir "exclude"
        $exText = if (Test-Path -LiteralPath $excludeFile) { Read-TextFile $excludeFile } else { "" }
        # Önceki Olaf bloğunu (eski sürümünki dahil) kaldır
        $kept = New-Object System.Collections.Generic.List[string]
        $skip = $false
        foreach ($line in ($exText -replace "`r`n", "`n" -split "`n")) {
            if (-not $skip -and $line -like "# >>> AI OLAF TEAM*") { $skip = $true; continue }
            if ($skip -and $line -like "# <<< AI OLAF TEAM*") { $skip = $false; continue }
            if (-not $skip) { $kept.Add($line) }
        }
        while ($kept.Count -gt 0 -and $kept[$kept.Count - 1].Trim() -eq "") { $kept.RemoveAt($kept.Count - 1) }
        $kept.Add("# >>> AI OLAF TEAM - LOCAL ISOLATION (olaf-init tarafından yönetilir) >>>")
        $kept.Add("/.olaf/")
        foreach ($p in $managedPaths) { $kept.Add("/$p") }
        $kept.Add("# <<< AI OLAF TEAM - LOCAL ISOLATION <<<")
        [System.IO.File]::WriteAllText($excludeFile, (($kept -join "`n") + "`n"), $utf8NoBom)
        Write-Host "$cGreen✓ .git/info/exclude güncellendi (yalnızca bu bilgisayarda geçerli, repoya yansımaz).$cReset"
    } catch {
        Write-Host "$cYellow! .git/info/exclude güncellenirken uyarı: $($_.Exception.Message)$cReset"
    }

    # Daha önce git takibine girmiş Olaf dosyalarını takipten çıkar (dosyalar diskte kalır)
    try {
        if (Get-Command git -ErrorAction SilentlyContinue) {
            $untrackArgs = @(".olaf") + @($managedPaths)
            $trackedOlaf = git -C "$targetDir" ls-files -- @untrackArgs 2>$null
            if ($trackedOlaf) {
                git -C "$targetDir" rm --cached -r --quiet --ignore-unmatch -- @untrackArgs 2>$null | Out-Null
                Write-Host "$cGreen✓ Daha önce git takibine girmiş Olaf dosyaları takipten çıkarıldı.$cReset"
            }
        }
    } catch {}
}

# 10. GİT HOOKS ENTEGRASYONU (PRE-COMMIT GUARD VE POST-COMMIT BEYİN GÜNCELLEYİCİ)
# İşaretler arasındaki hook bloğunu kaldırıp güncel hâlini dosyanın sonuna ekler (LF satır sonlarıyla)
function Set-HookBlock([string]$hookFile, [string]$marker, [string]$block) {
    $block = $block.Replace("`r`n", "`n")
    if (Test-Path -LiteralPath $hookFile) {
        $existing = Read-TextFile $hookFile
        $rest = Remove-MarkedBlock $existing "# >>> $marker >>>" "# <<< $marker <<<"
        $newText = "$rest`n$block`n"
    } else {
        $newText = "#!/usr/bin/env bash`n$block`n"
    }
    [System.IO.File]::WriteAllText($hookFile, $newText.Replace("`r`n", "`n"), $utf8NoBom)
    # Linux/macOS üzerinde PowerShell 7 ile çalışılıyorsa hook'u çalıştırılabilir yap
    if ($PSVersionTable.PSEdition -eq "Core" -and -not $IsWindows) {
        chmod +x "$hookFile" 2>$null
    }
}

if (Test-Path -LiteralPath $gitDir -PathType Container) {
    try {
        Write-Host "$cBlue🔗 Git Hooks Entegre Ediliyor (Pre-Commit Guard & Post-Commit Sync)...$cReset"
        $hooksDir = Join-Path $gitDir "hooks"
        New-Item -ItemType Directory -Force -Path $hooksDir | Out-Null

        # 1) PRE-COMMIT: asıl mantık .olaf/scripts/olaf-pre-commit-guard.sh içinde; olaf-update ile kendiliğinden güncellenir
        $preCommitGuard = @'
# >>> AI OLAF TEAM PRE-COMMIT GUARD >>>
if [ -f ".olaf/scripts/olaf-pre-commit-guard.sh" ]; then
    bash ".olaf/scripts/olaf-pre-commit-guard.sh" || exit 1
fi
# <<< AI OLAF TEAM PRE-COMMIT GUARD <<<
'@
        Set-HookBlock (Join-Path $hooksDir "pre-commit") "AI OLAF TEAM PRE-COMMIT GUARD" $preCommitGuard
        Write-Host "$cGreen✓ pre-commit koruma kancası hazır.$cReset"

        # 2) POST-COMMIT: Brain dosyasındaki son commit bilgisini günceller
        $postCommitFile = Join-Path $hooksDir "post-commit"
        $postCommitSync = @'
# >>> AI OLAF TEAM POST-COMMIT SYNC >>>
if [ -f ".olaf/memory/project-brain.md" ]; then
    LAST_HASH=$(git log -1 --format="%h" 2>/dev/null)
    LAST_MSG=$(git log -1 --format="%s" 2>/dev/null)
    LAST_DATE=$(git log -1 --format="%cd" --date=format:'%Y-%m-%d %H:%M:%S' 2>/dev/null)

    # awk + ENVIRON: commit mesajındaki / & \ gibi karakterler bozmaz
    OLAF_H="$LAST_HASH" OLAF_M="$LAST_MSG" OLAF_D="$LAST_DATE" awk '
        function put(k, v) { i = index($0, k); if (i) $0 = substr($0, 1, i - 1) k " " v }
        { put("Son Commit ID:", ENVIRON["OLAF_H"]); put("Son Commit Mesajı:", ENVIRON["OLAF_M"]); put("Son Değişiklik Tarihi:", ENVIRON["OLAF_D"]); print }
    ' .olaf/memory/project-brain.md > .olaf/memory/project-brain.tmp 2>/dev/null && \
        mv .olaf/memory/project-brain.tmp .olaf/memory/project-brain.md 2>/dev/null || true
fi
# <<< AI OLAF TEAM POST-COMMIT SYNC <<<
'@
        Set-HookBlock $postCommitFile "AI OLAF TEAM POST-COMMIT SYNC" $postCommitSync
        Write-Host "$cGreen✓ post-commit kancası hazır.$cReset"

        # 3) POST-CHECKOUT / POST-MERGE: git .dockerignore gibi bir dosyayı yeniden yazdıysa Olaf bloğunu geri koyar
        $buildSync = @'
# >>> AI OLAF TEAM BUILD HIDE >>>
if [ -f ".olaf/scripts/olaf-build-hide.sh" ]; then
    bash ".olaf/scripts/olaf-build-hide.sh" --quiet >/dev/null 2>&1 || true
fi
# <<< AI OLAF TEAM BUILD HIDE <<<
'@
        Set-HookBlock (Join-Path $hooksDir "post-checkout") "AI OLAF TEAM BUILD HIDE" $buildSync
        Set-HookBlock (Join-Path $hooksDir "post-merge") "AI OLAF TEAM BUILD HIDE" $buildSync
    } catch {
        # Hook yazılamazsa süreci durdurma
    }
}

# 10b. BUILD GİZLEME (Docker imajı, npm paketi vb.; ayrıntı: scripts/olaf-build-hide.sh)
# Betik git'in kendi bash'i ile çalışır (Windows'ta ayrıca bash gerekmez)
Write-Host "`n$cBlue📦 Olaf build çıktılarından gizleniyor...$cReset"
$buildHideOk = $false
if (Get-Command git -ErrorAction SilentlyContinue) {
    try {
        git -c "alias.olaf-build-hide=!bash .olaf/scripts/olaf-build-hide.sh" olaf-build-hide 2>$null | ForEach-Object { Write-Host $_ }
        $buildHideOk = $LASTEXITCODE -eq 0
    } catch {}
}
if (-not $buildHideOk) { Write-Host "$cYellow   ⚠️  Build gizleme tamamlanamadı.$cReset" }

# 10a. SÜRÜM VE DOSYA ÖZETİ (olaf-status ve olaf-update elle yapılan değişiklikleri buradan anlar)
$newRels = New-Object System.Collections.Generic.List[string]
$newRels.Add("OLAF.md"); $newRels.Add("agents.tsv"); $newRels.Add("models.conf")
if (Test-Path -LiteralPath (Join-Path $olafDir "stacks.tsv")) { $newRels.Add("stacks.tsv") }
foreach ($sf in $stackFiles) { $newRels.Add($sf) }
foreach ($pair in @(@("core\rules", "rules"), @("workflows", "workflows"), @("templates", "templates"))) {
    $srcDir = Join-Path $olafCentralDir $pair[0]
    if (Test-Path -LiteralPath $srcDir) {
        Get-ChildItem -LiteralPath $srcDir -Filter "*.md" -File | Sort-Object Name | ForEach-Object { $newRels.Add("$($pair[1])/$($_.Name)") }
    }
}
Get-ChildItem -LiteralPath $olafScriptsDir -File | Sort-Object Name | ForEach-Object { $newRels.Add("scripts/$($_.Name)") }
foreach ($k in $selectedAgents) {
    foreach ($rel in (Get-AgentSourceFiles (Get-CatalogEntry $k))) { $newRels.Add($rel) }
}
# Önceki kurulumda olup artık dağıtılmayan Olaf dosyalarını kaldır (değiştirilmişse yukarıda yedeklendi)
foreach ($rel in $oldManifest) {
    if (-not $newRels.Contains($rel)) {
        $f = Join-Path $olafDir $rel
        if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force }
    }
}
$manifestLines = @($newRels | Where-Object { Test-Path -LiteralPath (Join-Path $olafDir $_) } | ForEach-Object { "$(Get-Sha256 (Join-Path $olafDir $_))  $_" })
[System.IO.File]::WriteAllText($manifestFile, (($manifestLines -join "`n") + "`n"), $utf8NoBom)

$versionFile = Join-Path $olafDir "version"
$installedAt = ""; $oldVersion = ""
foreach ($line in (Read-Lines $versionFile)) {
    if ($line.StartsWith("installed_at=")) { $installedAt = $line.Substring(13) }
    if ($line.StartsWith("version=")) { $oldVersion = $line.Substring(8) }
}
if (-not $installedAt) { $installedAt = $currentDate }
[System.IO.File]::WriteAllText($versionFile, "version=$olafVersion`ncommit=$olafCommit`ninstalled_at=$installedAt`nupdated_at=$currentDate`n", $utf8NoBom)

# Proje türüne göre profil önerisi (yalnızca bilgi; seçimi değiştirmez)
$suggestedProfile = ""
if ($isBrownfield -and (@($stackCsv -split ",") | Where-Object { @("godot", "unity", "unreal") -contains $_ })) { $suggestedProfile = "game" }
elseif ($isBrownfield) {
    if ($detectedStack -match "Mobil") { $suggestedProfile = "mobile" }
    elseif ($detectedStack -match "Web: |Angular|Vue") { $suggestedProfile = "web" }
    elseif ($detectedStack -match "Backend|Java|Python") { $suggestedProfile = "backend" }
}

# 11. BAŞARI RAPORU VE KULLANICI BİLGİLENDİRMESİ
$headerBanner = if ($isUpdate) { "    🎉 AI OLAF TEAM BAŞARIYLA GÜNCELLENDİ!                            " } else { "    🎉 AI OLAF TEAM BAŞARIYLA ENTEGRE EDİLDİ!                            " }
Write-Host "`n$cBold$cGreen=========================================================================="
Write-Host $headerBanner
Write-Host "==========================================================================$cReset"
Write-Host "📁 Proje Adı       : $cCyan$projectName$cReset"
Write-Host "🏷️  Proje Türü      : $cYellow$projectType$cReset"
$prevVersion = if ($oldVersion) { " (önceki: $oldVersion)" } else { "" }
Write-Host "🏷️  Sürüm          : $cCyan$olafVersion ($olafCommit)$cReset$prevVersion"
Write-Host "👥 Kurulu Ajanlar  : $cGreen$($selectedAgents.Count)/$($catalogKeys.Count) (profil: $selectedProfile)$cReset $(@($selectedAgents | ForEach-Object { "@$_" }) -join ' ')"
Write-Host "📦 Kurulum Klasörü : $cCyan.olaf/ (kurallar, ajanlar, iş akışları, hafıza, betikler)$cReset"
$bridgeSummary = @($managedPaths | ForEach-Object {
    if ($_ -like ".agents/workflows/*") { ".agents/workflows/" }
    elseif ($_ -like ".agents/skills/*") { ".agents/skills/" }
    elseif ($_ -like ".claude/agents/*") { ".claude/agents/" }
    elseif ($_ -like ".claude/skills/*") { ".claude/skills/" }
    elseif ($_ -match '^(\.(gemini|cursor|github|codex)/agents/)') { $Matches[1] }
    else { $_ }
} | Select-Object -Unique) -join " "
if (-not $bridgeSummary) { $bridgeSummary = "yok" }
Write-Host "🌉 Kök Köprüler    : $cCyan$bridgeSummary$cReset (-Ide $Ide)"
if ($claudeLocalNote) {
    Write-Host "   ${cCyan}Projede CLAUDE.md var: Claude Code AGENTS.md'yi okumadığı için Olaf işaretçisi CLAUDE.local.md'ye yazıldı (git'e girmez). Alt ajanlar ve /pm komutu için: olaf-init --ide agents,claude$cReset"
}
if ($stackCsv) {
    Write-Host "🧩 Teknoloji       : $cCyan$stackLabel$cReset ($stackMode; değiştirmek için: olaf-init --stack <liste>)"
    if ($stackNoPack) { Write-Host "   ${cYellow}Paketi olmayan teknoloji: $stackNoPack (ajanlar genel kurallarla çalışır)$cReset" }
} else {
    Write-Host "🧩 Teknoloji       : ${cYellow}henüz seçilmedi$cReset (sohbette /stack ile öneri al veya: olaf-init --stack <liste>)"
}
$modelOthers = Get-ConfigValue "model.default"
if (-not $modelOthers) { $modelOthers = "otomatik (ajan ve hata geçmişine göre)" }
Write-Host "🧠 Modeller        : ${cCyan}orkestratör=$(Get-AgentTier "pm"), diğerleri=$modelOthers$cReset (değiştirmek için: olaf-init --models)"
Write-Host "🛡️  Git İzolasyonu  : $cGreen Tam Korumalı (.olaf/.gitignore + .git/info/exclude; projenin .gitignore dosyasına dokunulmadı)$cReset"

if ($suggestedProfile -and $selectedProfile -eq "full") {
    Write-Host "`n💡 Bu proje için yalnızca gereken ajanları kurmak isterseniz: $cCyan`olaf-init --profile $suggestedProfile$cReset (öğrenilmiş hafıza silinmez)"
}

if ($isBrownfield) {
    Write-Host "`n$cBold$cYellow👉 SIRADAKİ ADIM (ÖNEMLİ):$cReset"
    Write-Host "Projenizde mevcut kodlar tespit edildi! Yapay zekâ sohbetinizde (Claude Code, Antigravity, Cursor, VS Code...):"
    Write-Host "   $cBold$cCyan/olaf-train$cReset"
    Write-Host "komutunu çalıştırarak kurulu ajanların projeyi öğrenmesini sağlayın.`n"
} else {
    Write-Host "`n$cBold$cGreen👉 SIRADAKİ ADIM:$cReset"
    Write-Host "Sıfırdan proje geliştirme hazır! Yapay zekâ sohbetinizde (Claude Code, Antigravity, Cursor, VS Code...):"
    if (-not $stackCsv) {
        Write-Host "   $cBold$cCyan/stack [projeyi bir cümleyle anlatın]$cReset  (teknoloji ve mimari önerisi; istediğiniz teknolojiyi de yazabilirsiniz)"
    }
    Write-Host "   $cBold$cCyan/pm [yapmak istediğiniz proje veya özellik]$cReset"
    Write-Host "yazarak ekibi hemen yönetmeye başlayabilirsiniz.`n"
}
