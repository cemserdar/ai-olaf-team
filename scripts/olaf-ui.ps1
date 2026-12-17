# ==============================================================================
# AI OLAF TEAM - Olaf UI (isteğe bağlı yerel web arayüzü)
# ==============================================================================
# Projede tarayıcıda bir arayüz açar: ajan seçici, sohbet, izin onayı, canlı token
# sayacı ve görev panosu. Modele kendisi bağlanmaz; kurulu Claude Code'u (claude)
# arka planda çalıştırır, kullanım kendi aboneliğinden düşer. API anahtarı gerekmez.
# Giriş bilgilerine dokunmaz. Yalnızca 127.0.0.1'i dinler. Projeye dosya eklemez.
#
# Kullanım:  olaf-ui [--root <proje>] [--port 4747] [--no-open]
# Gerekenler: Node.js 18+ ve giriş yapılmış Claude Code (claude komutu)
# ==============================================================================
$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

if ($args.Count -gt 0 -and ($args[0] -eq "-h" -or $args[0] -eq "--help")) {
    Get-Content -LiteralPath $PSCommandPath -Encoding UTF8 | Select-Object -Skip 1 -First 11 | ForEach-Object { $_ }
    exit 0
}

$repoDir = if ($env:AI_OLAF_TEAM_DIR) { $env:AI_OLAF_TEAM_DIR } else { Split-Path -Parent $PSScriptRoot }
$server = Join-Path $repoDir "ui\server.mjs"
if (-not (Test-Path -LiteralPath $server)) {
    Write-Host "HATA: $server yok. Merkezi repoyu güncelle: olaf-update --pull" -ForegroundColor Red
    exit 2
}
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) {
    Write-Host "HATA: Node.js bulunamadı. Olaf UI için Node.js 18 veya üstü gerekir: https://nodejs.org" -ForegroundColor Red
    exit 2
}
$major = [int](& node -p "process.versions.node.split('.')[0]")
if ($major -lt 18) {
    Write-Host "HATA: Node.js $major çok eski; 18 veya üstü gerekir." -ForegroundColor Red
    exit 2
}
if (-not $env:OLAF_CLAUDE_BIN -and -not (Get-Command claude -ErrorAction SilentlyContinue)) {
    Write-Host "Uyarı: 'claude' komutu bulunamadı. Arayüz açılır ama sohbet başlamaz." -ForegroundColor Yellow
    Write-Host "       Claude Code kurulumu: https://code.claude.com/docs  (sonra terminalde 'claude' ile bir kez giriş yap)" -ForegroundColor Yellow
}
& node $server @args
exit $LASTEXITCODE
