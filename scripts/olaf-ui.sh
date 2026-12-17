#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Olaf UI (isteğe bağlı yerel web arayüzü)
# ==============================================================================
# Projede tarayıcıda bir arayüz açar: ajan seçici, sohbet, izin onayı, canlı token
# sayacı ve görev panosu. Modele kendisi bağlanmaz; kurulu Claude Code'u (`claude`)
# arka planda çalıştırır, kullanım kendi aboneliğinden düşer. API anahtarı gerekmez.
# Giriş bilgilerine dokunmaz. Yalnızca 127.0.0.1'i dinler. Projeye dosya eklemez.
#
# Kullanım:  olaf-ui [--root <proje>] [--port 4747] [--no-open]
# Gerekenler: Node.js 18+ ve giriş yapılmış Claude Code (`claude` komutu)
# ==============================================================================
set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="${AI_OLAF_TEAM_DIR:-$(cd "$SCRIPT_DIR/.." && pwd)}"
SERVER="$REPO_DIR/ui/server.mjs"

case "${1:-}" in -h|--help) sed -n 2,12p "$0"; exit 0 ;; esac

if [ ! -f "$SERVER" ]; then
    echo "HATA: $SERVER yok. Merkezi repoyu güncelle: olaf-update --pull" >&2
    exit 2
fi
if ! command -v node >/dev/null 2>&1; then
    echo "HATA: Node.js bulunamadı. Olaf UI için Node.js 18 veya üstü gerekir: https://nodejs.org" >&2
    exit 2
fi
NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]')"
if [ "$NODE_MAJOR" -lt 18 ]; then
    echo "HATA: Node.js $NODE_MAJOR çok eski; 18 veya üstü gerekir." >&2
    exit 2
fi
if [ -z "${OLAF_CLAUDE_BIN:-}" ] && ! command -v claude >/dev/null 2>&1; then
    echo "Uyarı: 'claude' komutu bulunamadı. Arayüz açılır ama sohbet başlamaz." >&2
    echo "       Claude Code kurulumu: https://code.claude.com/docs  (sonra terminalde 'claude' ile bir kez giriş yap)" >&2
fi
exec node "$SERVER" "$@"
