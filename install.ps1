# ==============================================================================
# AI OLAF TEAM - TEK KOMUTLA KURULUM (Windows PowerShell 5.1 / PowerShell 7)
# ==============================================================================
# Proje klasorunuzde calistirin:
#   irm https://raw.githubusercontent.com/cemserdar/ai-olaf-team/main/install.ps1 | iex
# Seceneklerle (olaf-init secenekleri aynen gecer):
#   $env:OLAF_ARGS = "--profile web --ide agents,claude --model orchestrator=opus,default=sonnet"; irm https://raw.githubusercontent.com/cemserdar/ai-olaf-team/main/install.ps1 | iex
#
# Yaptiklari:
#   1. Merkezi repoyu %USERPROFILE%\ai-olaf-team klasorune klonlar (varsa gunceller)
#   2. olaf-init, olaf-update, olaf-status, olaf-doctor, olaf-ui komutlarini kurar (PATH + PowerShell profili)
#   3. Bir git projesinin icindeyseniz Olaf'i o projeye kurar (zaten kuruluysa gunceller)
#
# Ortam degiskenleri: AI_OLAF_TEAM_DIR, OLAF_REPO_URL, OLAF_BRANCH, OLAF_ARGS, OLAF_NO_INIT=1, OLAF_NO_PROMPT=1
# Not: Bu dosya bilerek yalnizca ASCII karakter icerir (irm | iex kodlama sorunlarina karsi).
# ==============================================================================
& {
    $ErrorActionPreference = "Stop"
    $repoUrl = if ($env:OLAF_REPO_URL) { $env:OLAF_REPO_URL } else { "https://github.com/cemserdar/ai-olaf-team.git" }
    $branch = if ($env:OLAF_BRANCH) { $env:OLAF_BRANCH } else { "main" }
    $dir = if ($env:AI_OLAF_TEAM_DIR) { $env:AI_OLAF_TEAM_DIR } else { Join-Path $HOME "ai-olaf-team" }
    $initArgs = @()
    if ($env:OLAF_ARGS) { $initArgs += @($env:OLAF_ARGS -split '\s+' | Where-Object { $_ }) }
    $initArgs += @($args)
    $doInit = -not ($env:OLAF_NO_INIT -eq "1" -or $initArgs -contains "--no-init")
    $initArgs = @($initArgs | Where-Object { $_ -ne "--no-init" })

    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        Write-Host "HATA: git bulunamadi. Once git kurun: winget install --id Git.Git -e" -ForegroundColor Red
        return
    }
    $ps = if (Get-Command pwsh -ErrorAction SilentlyContinue) { "pwsh" } else { "powershell" }

    # 1. Merkezi repo
    if (Test-Path -LiteralPath (Join-Path $dir ".git")) {
        Write-Host "AI Olaf Team guncelleniyor: $dir" -ForegroundColor Cyan
        $dirty = git -C "$dir" status --porcelain 2>$null
        if ($dirty) {
            Write-Host "UYARI: $dir icinde commit edilmemis degisiklik var; guncelleme atlandi." -ForegroundColor Yellow
        } else {
            git -C "$dir" pull --ff-only -q
            if ($LASTEXITCODE -ne 0) { Write-Host "UYARI: git pull basarisiz; mevcut surum kullaniliyor." -ForegroundColor Yellow }
        }
    } elseif (Test-Path -LiteralPath $dir) {
        Write-Host "HATA: $dir var ama bir git deposu degil. Tasiyin ya da AI_OLAF_TEAM_DIR ile baska bir yer secin." -ForegroundColor Red
        return
    } else {
        Write-Host "AI Olaf Team indiriliyor: $dir" -ForegroundColor Cyan
        git clone -q --branch $branch $repoUrl "$dir"
        if ($LASTEXITCODE -ne 0) { Write-Host "HATA: git clone basarisiz." -ForegroundColor Red; return }
    }
    $env:AI_OLAF_TEAM_DIR = $dir
    $versionFile = Join-Path $dir "VERSION"
    if (Test-Path -LiteralPath $versionFile) { Write-Host "Surum: $((Get-Content -LiteralPath $versionFile -Raw).Trim())" }

    # 2. Global komutlar
    Write-Host "Komutlar kuruluyor (olaf-init, olaf-update, olaf-status, olaf-doctor, olaf-ui)..." -ForegroundColor Cyan
    & $ps -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dir "scripts\install-global-alias.ps1") | Out-Null
    $localBin = Join-Path $HOME ".local\bin"
    if ($env:PATH -notlike "*$localBin*") { $env:PATH = "$localBin;$env:PATH" }
    Write-Host "Komutlar hazir (yeni terminallerde de calisir)." -ForegroundColor Green

    # 3. Projeye kurulum (yalnizca bir git projesinin icindeyken)
    $projectRoot = git rev-parse --show-toplevel 2>$null
    if ($LASTEXITCODE -ne 0) { $projectRoot = $null }
    $norm = { param($p) if ($p) { [System.IO.Path]::GetFullPath($p).TrimEnd('\', '/') } else { "" } }
    if (-not $doInit) {
        Write-Host "Projeye kurmak icin proje klasorunde: olaf-init"
    } elseif (-not $projectRoot -or (& $norm $projectRoot) -eq (& $norm $dir) -or (& $norm $projectRoot) -eq (& $norm $HOME)) {
        Write-Host ""
        Write-Host "Bir git projesinin icinde degilsiniz; projeye kurulum atlandi."
        Write-Host "Proje klasorunuzde calistirin: olaf-init   (or. olaf-init --profile web)"
    } else {
        Push-Location $projectRoot
        try {
            # Ilk kurulumda, konsoldayken model secimini teklif et
            $hasModelArg = @($initArgs | Where-Object { $_ -like "--model*" }).Count -gt 0
            if (-not $hasModelArg -and $env:OLAF_NO_PROMPT -ne "1" -and -not (Test-Path -LiteralPath ".olaf") -and [Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
                $ans = Read-Host "Orkestrator (@pm) ve diger ajanlar icin modeli simdi secmek ister misiniz? [e/H]"
                if (@("e", "E", "y", "Y", "evet", "yes") -contains $ans) { $initArgs += "--models" }
            }
            & $ps -NoProfile -ExecutionPolicy Bypass -File (Join-Path $dir "scripts\olaf-init.ps1") @initArgs
        } finally {
            Pop-Location
        }
        Write-Host "Modelleri istediginiz zaman degistirmek icin proje klasorunde: olaf-init --models"
    }
} @args
