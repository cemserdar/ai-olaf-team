<#
==============================================================================
AI OLAF TEAM - WINDOWS GLOBAL KOMUT VE ALIAS KURULUM BETİĞİ (POWERSHELL)
==============================================================================
Bu betik, Windows üzerinde 'olaf-init' komutunu PowerShell Profiline,
sistem PATH ortam değişkenine ve CMD/Git Bash çalıştırıcılarına ekleyerek
herhangi bir terminalden (PowerShell, Windows Terminal, CMD, Git Bash, VS Code)
doğrudan çağrılabilmesini sağlar.
==============================================================================
#>

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

# UTF-8 Konsol Çıktısı Uyumluluğu (Windows PowerShell 5.1 & PowerShell 7+)
try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
} catch {}
$OutputEncoding = [System.Text.Encoding]::UTF8

# ANSI Renk Kodları veya Düz Metin Uyumluluğu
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

# Simge Tanımlamaları ([char] kullanılarak UTF-8/ANSI uyumluluk güvencesi)
$symCheck = if ($supportsAnsi) { "$([char]0x2713) " } else { "[OK] " }
$symWarn  = "[!] "
$symInfo  = "[*] "
$symTrophy = "[*] "

Write-Host "$cBold$cCyan==========================================================================$cReset"
Write-Host "$cBold$cCyan    $symInfo AI OLAF TEAM - WINDOWS GLOBAL KURULUM SİHİRBAZI                  $cReset"
Write-Host "$cBold$cCyan==========================================================================$cReset"

# 1. REPO DİZİNİNİ TESPİT ET
$scriptDir = $PSScriptRoot
if (-not $scriptDir) {
    if ($MyInvocation.MyCommand.Path) {
        $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    } elseif ($MyInvocation.MyCommand.Definition) {
        $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
    } else {
        $scriptDir = (Get-Location).Path
    }
}
$repoDir = Split-Path -Parent $scriptDir

Write-Host "$cGreen$symCheck AI Olaf Team Repo Yolu:$cReset $repoDir"

# 2. POWERSHELL EXECUTION POLICY (BETİK ÇALIŞTIRMA İZNİ) KONTROLÜ
Write-Host "`n$cBlue$symInfo PowerShell Betik Çalıştırma İzinleri (ExecutionPolicy) Denetleniyor...$cReset"
try {
    $currentPolicy = Get-ExecutionPolicy -Scope CurrentUser
    if ($currentPolicy -eq "Restricted" -or $currentPolicy -eq "Undefined") {
        Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force
        Write-Host "$cGreen$symCheck PowerShell ExecutionPolicy CurrentUser için 'RemoteSigned' yapıldı.$cReset"
    } else {
        Write-Host "$cGreen$symCheck PowerShell ExecutionPolicy zaten uygun ($currentPolicy).$cReset"
    }
} catch {
    Write-Host "$cYellow$symWarn ExecutionPolicy güncellenemedi (Grup İlkesi kısıtlaması olabilir). Bypass wrapper'ları kullanılacak.$cReset"
}

# 3. ORTAM DEĞİŞKENİNİ (AI_OLAF_TEAM_DIR) KALICI OLARAK TANIMLA
try {
    [Environment]::SetEnvironmentVariable("AI_OLAF_TEAM_DIR", $repoDir, "User")
    Write-Host "$cGreen$symCheck Kullanıcı Ortam Değişkeni Tanımlandı:$cReset AI_OLAF_TEAM_DIR = $repoDir"
} catch {
    Write-Host "$cYellow$symWarn Kullanıcı Ortam Değişkeni kayıt defterine yazılamadı (Kısıtlı yetki/Sandbox). Oturum değişkeni kullanılacak.$cReset"
}
$env:AI_OLAF_TEAM_DIR = $repoDir

# 4. KULLANICI İÇİN ÇALIŞTIRILABİLİR BIN DİZİNİ OLUŞTUR (~/.local/bin)
$localBin = Join-Path $HOME ".local\bin"
if (-not (Test-Path $localBin)) {
    New-Item -ItemType Directory -Force -Path $localBin | Out-Null
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# olaf-init / olaf-update / olaf-status / olaf-doctor başlatıcıları (CMD, Windows Terminal ve Git Bash için)
$repoDirUnix = $repoDir.Replace('\', '/')
foreach ($cmdName in @("olaf-init", "olaf-update", "olaf-status", "olaf-doctor", "olaf-ui")) {
    $cmdWrapper = @"
@echo off
setlocal
chcp 65001 >nul
set "OLAF_REPO=$repoDir"
set "AI_OLAF_TEAM_DIR=$repoDir"
where pwsh >nul 2>nul
if %ERRORLEVEL% EQU 0 (
    pwsh -NoProfile -ExecutionPolicy Bypass -File "%OLAF_REPO%\scripts\$cmdName.ps1" %*
) else (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%OLAF_REPO%\scripts\$cmdName.ps1" %*
)
endlocal
"@
    [System.IO.File]::WriteAllText((Join-Path $localBin "$cmdName.cmd"), $cmdWrapper, $utf8NoBom)
    [System.IO.File]::WriteAllText((Join-Path $localBin "$cmdName.bat"), $cmdWrapper, $utf8NoBom)

    $bashWrapper = @"
#!/usr/bin/env bash
export AI_OLAF_TEAM_DIR="$repoDirUnix"
if command -v pwsh >/dev/null 2>&1; then
    exec pwsh -NoProfile -ExecutionPolicy Bypass -File "$repoDirUnix/scripts/$cmdName.ps1" "`$@"
elif command -v powershell.exe >/dev/null 2>&1; then
    exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$repoDirUnix/scripts/$cmdName.ps1" "`$@"
elif [ -f "$repoDirUnix/scripts/$cmdName.sh" ]; then
    exec bash "$repoDirUnix/scripts/$cmdName.sh" "`$@"
fi
"@
    [System.IO.File]::WriteAllText((Join-Path $localBin $cmdName), $bashWrapper.Replace("`r`n", "`n"), $utf8NoBom)
}

# ÖNEMLİ: PowerShell'in PATH içindeki .ps1 dosyasını Bypass olmadan doğrudan çalıştırmasını engellemek için
# .local\bin içindeki eski olaf-init.ps1 varsa kaldırılır (PowerShell olaf-init.cmd veya Profil fonksiyonunu kullanmalıdır)
$oldPsWrapper = Join-Path $localBin "olaf-init.ps1"
if (Test-Path $oldPsWrapper) {
    Remove-Item -Path $oldPsWrapper -Force -ErrorAction SilentlyContinue
}

Write-Host "$cGreen$symCheck Çalıştırılabilir Başlatıcılar Oluşturuldu:$cReset"
Write-Host "   - $localBin\olaf-init.cmd (CMD / Terminal)"
Write-Host "   - $localBin\olaf-init.bat (Batch)"
Write-Host "   - $localBin\olaf-init (Git Bash / MSYS)"
Write-Host "   - olaf-update, olaf-status, olaf-doctor ve olaf-ui için aynı üç başlatıcı"

# 5. PATH ORTAM DEĞİŞKENİNİ GÜNCELLE
try {
    $currentUserPath = [Environment]::GetEnvironmentVariable("PATH", "User")
    if ($currentUserPath -notlike "*$localBin*") {
        $newUserPath = if ([string]::IsNullOrWhiteSpace($currentUserPath)) { $localBin } else { "$currentUserPath;$localBin" }
        [Environment]::SetEnvironmentVariable("PATH", $newUserPath, "User")
        Write-Host "$cGreen$symCheck PATH Ortam Değişkeni Güncellendi:$cReset $localBin eklendi."
    } else {
        Write-Host "$cYellow$symCheck PATH içinde $localBin zaten kayıtlı.$cReset"
    }
} catch {
    Write-Host "$cYellow$symWarn PATH kayıt defterine yazılamadı (Kısıtlı yetki/Sandbox).$cReset"
}
# Mevcut çalışan session'ın PATH değişkenine de ekle
if ($env:PATH -notlike "*$localBin*") {
    $env:PATH = "$localBin;$env:PATH"
}

# 6. POWERSHELL PROFİLİNE ($PROFILE) DOĞRUDAN FONKSİYON EKLE
$profileSnippet = @"

# >>> AI OLAF TEAM GLOBAL INTEGRATION >>>
`$env:AI_OLAF_TEAM_DIR = "$repoDir"
function Invoke-OlafScript([string]`$name, [object[]]`$rest) {
    `$olafScript = Join-Path "`$env:AI_OLAF_TEAM_DIR" "scripts\`$name.ps1"
    if (Get-Command pwsh -ErrorAction SilentlyContinue) {
        & pwsh -NoProfile -ExecutionPolicy Bypass -File `$olafScript `@rest
    } else {
        & powershell -NoProfile -ExecutionPolicy Bypass -File `$olafScript `@rest
    }
}
function olaf-init { Invoke-OlafScript "olaf-init" `$args }
function olaf-update { Invoke-OlafScript "olaf-update" `$args }
function olaf-status { Invoke-OlafScript "olaf-status" `$args }
function olaf-doctor { Invoke-OlafScript "olaf-doctor" `$args }
function olaf-ui { Invoke-OlafScript "olaf-ui" `$args }
# <<< AI OLAF TEAM GLOBAL INTEGRATION <<<
"@

try {
    if (-not (Test-Path $PROFILE)) {
        $profileDir = Split-Path -Parent $PROFILE
        if (-not (Test-Path $profileDir)) {
            New-Item -ItemType Directory -Force -Path $profileDir | Out-Null
        }
        New-Item -ItemType File -Force -Path $PROFILE | Out-Null
    }

    $existingProfile = Get-Content -Path $PROFILE -Raw -ErrorAction SilentlyContinue
    if ($existingProfile -match "AI OLAF TEAM GLOBAL INTEGRATION") {
        # Eski profil tanımını güncel ve bypass korumalı versiyonla yenile
        $cleanedProfile = [regex]::Replace($existingProfile, "(?s)# >>> AI OLAF TEAM GLOBAL INTEGRATION >>>.*?# <<< AI OLAF TEAM GLOBAL INTEGRATION <<<", "").Trim()
        $updatedProfile = "$cleanedProfile`r`n$profileSnippet"
        [System.IO.File]::WriteAllText($PROFILE, $updatedProfile, [System.Text.Encoding]::UTF8)
        Write-Host "$cGreen$symCheck PowerShell Profilindeki ($PROFILE) olaf-init fonksiyonu güncellendi.$cReset"
    } else {
        Add-Content -Path $PROFILE -Value $profileSnippet
        Write-Host "$cGreen$symCheck PowerShell Profiline ($PROFILE) olaf-init eklendi.$cReset"
    }
} catch {
    Write-Host "$cYellow$symWarn Not: Profil dosyası otomatik güncellenemedi, ancak PATH (.cmd) üzerinden çalıştırma hazır.$cReset"
}

# 7. GİT GLOBAL YOKSAYMA (GLOBAL GITIGNORE) KORUMASI
Write-Host "`n$cBlue$symInfo Git Global İzolasyonu (Tüm Projelerde Commit Koruması) Yapılandırılıyor...$cReset"
if (Get-Command git -ErrorAction SilentlyContinue) {
    try {
        $globalExcludes = git config --global --get core.excludesfile 2>$null
        if (-not $globalExcludes) {
            $globalExcludes = Join-Path $HOME ".gitignore_global"
            git config --global core.excludesfile "$globalExcludes"
        }
        
        if ($globalExcludes.StartsWith("~")) {
            $globalExcludes = Join-Path $HOME ($globalExcludes.Substring(1).TrimStart('\', '/'))
        }

        $globalIgnoreDir = Split-Path -Parent $globalExcludes
        if ($globalIgnoreDir -and -not (Test-Path -LiteralPath $globalIgnoreDir)) {
            New-Item -ItemType Directory -Force -Path $globalIgnoreDir | Out-Null
        }

        $globalExContent = if (Test-Path -LiteralPath $globalExcludes) {
            [System.IO.File]::ReadAllText($globalExcludes, [System.Text.Encoding]::UTF8)
        } else {
            ""
        }

        # Eski sürümün geniş listesini (AGENTS.md, GEMINI.md, .agents/ ...) kaldır: bu satırlar
        # kullanıcının diğer projelerindeki kendi AGENTS.md dosyalarını da gizliyordu.
        $keptLines = New-Object System.Collections.Generic.List[string]
        $skipBlock = $false
        foreach ($line in ($globalExContent -replace "`r`n", "`n" -split "`n")) {
            if (-not $skipBlock -and $line -like "# >>> AI OLAF TEAM - GLOBAL GIT IGNORE*") { $skipBlock = $true; continue }
            if ($skipBlock -and $line -like "# <<< AI OLAF TEAM - GLOBAL GIT IGNORE*") { $skipBlock = $false; continue }
            if (-not $skipBlock) { $keptLines.Add($line) }
        }
        while ($keptLines.Count -gt 0 -and $keptLines[$keptLines.Count - 1].Trim() -eq "") { $keptLines.RemoveAt($keptLines.Count - 1) }
        $keptLines.Add("# >>> AI OLAF TEAM - GLOBAL GIT IGNORE (DO NOT COMMIT) >>>")
        $keptLines.Add(".olaf/")
        $keptLines.Add("# <<< AI OLAF TEAM - GLOBAL GIT IGNORE <<<")
        [System.IO.File]::WriteAllText($globalExcludes, (($keptLines -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
        Write-Host "$cGreen$symCheck Git Global Ignore Yapılandırıldı:$cReset $globalExcludes (Tüm projelerde .olaf/ otomatik hariç tutulur)"
    } catch {
        Write-Host "$cYellow$symWarn Git global ignore yapılandırılamadı, ancak proje bazlı izolasyon devrede olacak.$cReset"
    }
} else {
    Write-Host "$cYellow$symWarn Git komutu bulunamadı, proje bazlı izolasyon kullanılacak.$cReset"
}

Write-Host "`n$cBold$cGreen$symTrophy TEBRİKLER! Windows Kurulumu Başarıyla Tamamlandı.$cReset"
Write-Host "`nDeğişikliklerin geçerli olması için PowerShell, CMD veya VS Code terminalinizi kapatıp yeniden açın."
Write-Host "Artık dilediğiniz herhangi bir proje klasörüne gidip:"
Write-Host "   - Sıfırdan ekibi dahil etmek için: $cBold$cGreen olaf-init $cReset"
Write-Host "   - Mevcut projeyi güncellemek için: $cBold$cGreen olaf-update $cReset"
Write-Host "   - Kurulum durumunu görmek için: $cBold$cGreen olaf-status $cReset"
Write-Host "   - Bozuk kurulumu bulup onarmak için: $cBold$cGreen olaf-doctor --fix $cReset"
Write-Host "yazarak otonom ekibin en güncel yeteneklerini projenize aktarabilirsiniz!"
Write-Host "$cGreen🛡️  Tüm projelerinizde Olaf ekip dosyaları otomatik olarak Git commit'lerinden korunur.$cReset`n"
