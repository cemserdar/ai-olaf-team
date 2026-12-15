# ==============================================================================
# AI OLAF TEAM - Projedeki kurulumu güncelle (olaf-update)
# ==============================================================================
# Kayıtlı seçimlerle (.olaf/config: ide, profil, ajanlar, model katmanları)
# olaf-init'i yeniden çalıştırır. Hafıza (.olaf/memory, .olaf/learned-skills) ve
# özelleştirmeler (.olaf/custom) korunur; elle değiştirilmiş Olaf dosyaları
# üzerine yazılmadan önce .olaf/custom/backup/ altına yedeklenir.
#
# Kullanım:  olaf-update [--pull] [olaf-init seçenekleri...]
#   --pull : önce merkezi ai-olaf-team reposunu 'git pull --ff-only' ile günceller
# ==============================================================================
$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$central = if ($env:AI_OLAF_TEAM_DIR) { $env:AI_OLAF_TEAM_DIR } else { Split-Path -Parent $scriptDir }
$pull = $false
$passArgs = @()
foreach ($a in $args) {
    if ($a -eq "--pull" -or $a -eq "-Pull") { $pull = $true }
    elseif ($a -eq "--help" -or $a -eq "-h") { Write-Host "Kullanım: olaf-update [--pull] [olaf-init seçenekleri...]"; exit 0 }
    else { $passArgs += $a }
}

if (-not (Test-Path -LiteralPath ".olaf")) {
    Write-Host "Bu klasörde AI Olaf Team kurulu değil. İlk kurulum için: olaf-init"
    exit 1
}

if ($pull) {
    Write-Host "🔄 Merkezi repo güncelleniyor: $central"
    $dirty = git -C "$central" status --porcelain 2>$null
    if ($dirty) {
        Write-Host "⚠️  Merkezi repoda commit edilmemiş değişiklik var; pull atlandı."
    } else {
        git -C "$central" pull --ff-only -q
        if ($LASTEXITCODE -ne 0) { Write-Host "⚠️  git pull başarısız; mevcut sürümle devam ediliyor." }
    }
}

$env:AI_OLAF_TEAM_DIR = $central
& (Join-Path $central "scripts\olaf-init.ps1") @passArgs
exit $LASTEXITCODE
