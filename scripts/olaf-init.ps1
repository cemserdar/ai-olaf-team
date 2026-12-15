<#
==============================================================================
AI OLAF TEAM - OTONOM YAZILIM TAKIMI PROJE ENTEGRASYON MOTORU (olaf-init.ps1)
==============================================================================
Bu PowerShell betiği, çalıştırıldığı herhangi bir projeye "AI Olaf Team" 15
kişilik otonom ekibini bağlar, projenin röntgenini çeker, hafıza ve kural
köprülerini Windows ortamında kurar.
==============================================================================
#>

# Kullanım: olaf-init [-Ide agents,antigravity,claude,gemini,copilot,vscode | all | none]
#   (--ide değeri de kabul edilir.) Varsayılan: yalnızca AGENTS.md (kısa bir yönlendirme).
#   Diğer her şey .olaf/ içindedir. Seçim .olaf/config dosyasına kaydedilir; olaf-update aynı seçimi kullanır.
[CmdletBinding()]
param(
    [string]$Ide = "",
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$RemainingArgs
)

# GNU tarzı --ide argümanını da destekle (olaf-init.cmd / bash ile aynı kullanım)
if ($RemainingArgs) {
    for ($i = 0; $i -lt $RemainingArgs.Count; $i++) {
        $a = $RemainingArgs[$i]
        if ($a -eq "--ide" -and ($i + 1) -lt $RemainingArgs.Count) { $Ide = $RemainingArgs[$i + 1]; $i++ }
        elseif ($a -like "--ide=*") { $Ide = $a.Substring(6) }
        elseif ($a -eq "--help" -or $a -eq "-h") {
            Write-Host "Kullanım: olaf-init [--ide agents,antigravity,claude,gemini,copilot,vscode | all | none]"
            Write-Host "  agents      AGENTS.md yönlendirmesi (varsayılan; Antigravity, Cursor, Copilot, Cline, Codex okur)"
            Write-Host "  antigravity .agents/workflows/ altında /pm, /olaf-train gibi yerel slash komutları"
            Write-Host "  claude      CLAUDE.md yönlendirmesi (Claude Code)"
            Write-Host "  gemini      GEMINI.md yönlendirmesi (Gemini CLI / Code Assist)"
            Write-Host "  copilot     .github/copilot-instructions.md yönlendirmesi"
            Write-Host "  vscode      .vscode/tasks.json içinde 'olaf-init' görevi"
            Write-Host "  none        Proje kökünde hiçbir dosya oluşturma (yalnızca .olaf/)"
            exit 0
        }
        else { Write-Host "Bilinmeyen argüman: $a (yardım için --help)"; exit 1 }
    }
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
} else {
    $cReset = ""
    $cBold = ""
    $cCyan = ""
    $cGreen = ""
    $cYellow = ""
    $cBlue = ""
    $cRed = ""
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
    Write-Host "   ✓ Ajan DNA'ları (16 Ajan, Security Guardrail vb.) güncelleniyor."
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

# ÅablonlarÄ± kopyala
$templatesSource = Join-Path $olafCentralDir "templates"
if (Test-Path $templatesSource) {
    Get-ChildItem -LiteralPath $templatesSource -Filter "*.md" -File | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $templatesDir -Force
    }
}

# Merkezi base-agents dosyalarını hedef projeye kopyala
$baseAgentsSource = Join-Path $olafCentralDir "base-agents"
# (alt klasörler dahil: base-agents/train, base-agents/ref vb.)
Get-ChildItem -LiteralPath $baseAgentsSource -Force | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $baseAgentsDir -Recurse -Force
}

# 3. 16 AJAN İÇİN LEARNED-SKILLS DOSYALARINI BAŞLAT
$agentsList = @(
    @{ Key = "pm"; Role = "Proje Yöneticisi & Takım Orkestra Şefi"; Tag = "@pm" },
    @{ Key = "architect"; Role = "Baş Yazılım Mimarı"; Tag = "@architect" },
    @{ Key = "ba"; Role = "İş Analisti & Product Owner"; Tag = "@ba" },
    @{ Key = "backend"; Role = "Kıdemli Backend Uzmanı"; Tag = "@backend" },
    @{ Key = "db"; Role = "Veritabanı ve ORM Uzmanı"; Tag = "@db" },
    @{ Key = "realtime"; Role = "Gerçek Zamanlı Sistemler ve Worker Uzmanı"; Tag = "@realtime" },
    @{ Key = "frontend"; Role = "Kıdemli Web Frontend Uzmanı"; Tag = "@frontend" },
    @{ Key = "mobile"; Role = "Cross-Platform Mobil Uzmanı"; Tag = "@mobile" },
    @{ Key = "uiux"; Role = "UI/UX Tasarım ve Ergonomi Uzmanı"; Tag = "@uiux" },
    @{ Key = "security"; Role = "Siber Güvenlik & AppSec Uzmanı"; Tag = "@security" },
    @{ Key = "devops"; Role = "DevOps, Linux ve CI/CD Uzmanı"; Tag = "@devops" },
    @{ Key = "qa"; Role = "Kalite Güvence ve Test Uzmanı"; Tag = "@qa" },
    @{ Key = "refactor"; Role = "Clean Code ve Performans Uzmanı"; Tag = "@refactor" },
    @{ Key = "docs"; Role = "Teknik Yazar ve Dokümantasyon Uzmanı"; Tag = "@docs" },
    @{ Key = "legal"; Role = "Bilişim Hukuku ve Lisans Uzmanı"; Tag = "@legal" },
    @{ Key = "reporter"; Role = "Kıdemli Teknik Raporlama ve Denetim Uzmanı"; Tag = "@reporter" }
)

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
    "Pipfile", "pyproject.toml", "composer.json", "Gemfile"
)
$excludeDirSet = @(".olaf", ".git", "node_modules", "bin", "obj", ".vs", "dist", "build", ".next", ".nuxt", "vendor", ".gradle", ".idea", "Pods", ".dart_tool")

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
    
    [System.IO.File]::WriteAllText($trainingFlagFile, "Bu projede mevcut kaynak kodlar tespit edildi. Lütfen /olaf-train komutunu çalıştırarak 15 ajanı eğitin.`n", $utf8NoBom)
    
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

# 7. ÇEKİRDEK KURALLAR, İŞ AKIŞLARI VE BETİKLER (.olaf/ İÇİNE)
Write-Host "`n$cBlue📦 Kurallar, iş akışları ve betikler .olaf/ klasörüne kopyalanıyor...$cReset"

# Ana protokol (tek kaynak): .olaf/OLAF.md
$coreRules = Join-Path $olafCentralDir "core\OLAF.md"
if (Test-Path -LiteralPath $coreRules) {
    Copy-Item -LiteralPath $coreRules -Destination (Join-Path $olafDir "OLAF.md") -Force
}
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
foreach ($s in @("olaf-worktree.ps1", "olaf-worktree.sh", "olaf-query-memory.ps1", "olaf-query-memory.sh", "olaf-token-report.ps1", "olaf-token-report.sh", "olaf-pre-commit-guard.sh")) {
    $src = Join-Path $olafCentralDir "scripts\$s"
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $olafScriptsDir $s) -Force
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

function Read-TextFile([string]$path) {
    return [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
}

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
$configFile = Join-Path $olafDir "config"
if (-not $Ide -and (Test-Path -LiteralPath $configFile)) {
    $saved = (Read-TextFile $configFile) -split "`n" | Where-Object { $_ -match '^ide=' } | Select-Object -First 1
    if ($saved) { $Ide = ($saved -replace '^ide=', '').Trim() }
}
if (-not $Ide) {
    $Ide = "agents"
    # Eski sürümle kurulmuş projede Antigravity slash komutları kullanılıyordu; kırılmasın
    if ((Test-Path -LiteralPath (Join-Path $targetDir ".agent\workflows\pm.md")) -or (Test-Path -LiteralPath (Join-Path $targetDir ".agents\workflows\pm.md"))) {
        $Ide = "agents,antigravity"
    }
}
if ($Ide -eq "all") { $Ide = "agents,antigravity,claude,gemini,copilot,vscode" }
[System.IO.File]::WriteAllText($configFile, "ide=$Ide`n", $utf8NoBom)

$ideList = @($Ide -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ })
foreach ($i in $ideList) {
    if (@("agents", "antigravity", "claude", "gemini", "copilot", "vscode", "none") -notcontains $i) {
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

if ($ideList -contains "antigravity") {
    Write-AntigravityWorkflows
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
                git -C "$targetDir" rm --cached -r --quiet -- @untrackArgs 2>$null | Out-Null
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
    bash ".olaf/scripts/olaf-pre-commit-guard.sh" || true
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

    sed -e "s/Son Commit ID:.*/Son Commit ID: $LAST_HASH/g" \
        -e "s/Son Commit Mesajı:.*/Son Commit Mesajı: $LAST_MSG/g" \
        -e "s/Son Değişiklik Tarihi:.*/Son Değişiklik Tarihi: $LAST_DATE/g" \
        .olaf/memory/project-brain.md > .olaf/memory/project-brain.tmp 2>/dev/null && \
        mv .olaf/memory/project-brain.tmp .olaf/memory/project-brain.md 2>/dev/null || true
fi
# <<< AI OLAF TEAM POST-COMMIT SYNC <<<
'@
        if ((Test-Path -LiteralPath $postCommitFile) -and (Read-TextFile $postCommitFile).Contains("AI OLAF TEAM POST-COMMIT SYNC")) {
            Write-Host "$cGreen✓ post-commit kancası zaten mevcut.$cReset"
        } else {
            Set-HookBlock $postCommitFile "AI OLAF TEAM POST-COMMIT SYNC" $postCommitSync
            Write-Host "$cGreen✓ post-commit kancası oluşturuldu.$cReset"
        }
    } catch {
        # Hook yazılamazsa süreci durdurma
    }
}

# 11. BAŞARI RAPORU VE KULLANICI BİLGİLENDİRMESİ
$headerBanner = if ($isUpdate) { "    🎉 AI OLAF TEAM BAŞARIYLA GÜNCELLENDİ!                            " } else { "    🎉 AI OLAF TEAM BAŞARIYLA ENTEGRE EDİLDİ!                            " }
Write-Host "`n$cBold$cGreen=========================================================================="
Write-Host $headerBanner
Write-Host "==========================================================================$cReset"
Write-Host "📁 Proje Adı       : $cCyan$projectName$cReset"
Write-Host "🏷️  Proje Türü      : $cYellow$projectType$cReset"
Write-Host "👥 Hazır Ajanlar   : $cGreen 16 Uzman Ajan (.olaf/base-agents & learned-skills)$cReset"
Write-Host "📦 Kurulum Klasörü : $cCyan.olaf/ (kurallar, ajanlar, iş akışları, hafıza, betikler)$cReset"
$bridgeSummary = @($managedPaths | ForEach-Object { if ($_ -like ".agents/workflows/*") { ".agents/workflows/" } else { $_ } } | Select-Object -Unique) -join " "
if (-not $bridgeSummary) { $bridgeSummary = "yok" }
Write-Host "🌉 Kök Köprüler    : $cCyan$bridgeSummary$cReset (-Ide $Ide)"
Write-Host "🛡️  Git İzolasyonu  : $cGreen Tam Korumalı (.olaf/.gitignore + .git/info/exclude; projenin .gitignore dosyasına dokunulmadı)$cReset"

if ($isBrownfield) {
    Write-Host "`n$cBold$cYellow👉 SIRADAKİ ADIM (ÖNEMLİ):$cReset"
    Write-Host "Projenizde mevcut kodlar tespit edildi! Lütfen Antigravity veya VS Code sohbetinde:"
    Write-Host "   $cBold$cCyan/olaf-train$cReset"
    Write-Host "komutunu çalıştırarak 15 kişilik ekibin projeyi öğrenmesini sağlayın.`n"
} else {
    Write-Host "`n$cBold$cGreen👉 SIRADAKİ ADIM:$cReset"
    Write-Host "Sıfırdan proje geliştirme hazır! Antigravity veya VS Code sohbetinde:"
    Write-Host "   $cBold$cCyan/pm [yapmak istediğiniz proje veya özellik]$cReset"
    Write-Host "yazarak ekibi hemen yönetmeye başlayabilirsiniz.`n"
}
