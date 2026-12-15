#!/usr/bin/env bash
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
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CENTRAL="${AI_OLAF_TEAM_DIR:-$(cd "$SCRIPT_DIR/.." && pwd)}"
PULL=false
ARGS=()
for a in "$@"; do
    case "$a" in
        --pull) PULL=true ;;
        -h|--help) sed -n 2,12p "$0"; exit 0 ;;
        *) ARGS+=("$a") ;;
    esac
done

if [ ! -d ".olaf" ]; then
    echo "Bu klasörde AI Olaf Team kurulu değil. İlk kurulum için: olaf-init" >&2
    exit 1
fi

if $PULL; then
    echo "🔄 Merkezi repo güncelleniyor: $CENTRAL"
    if [ -n "$(git -C "$CENTRAL" status --porcelain 2>/dev/null)" ]; then
        echo "⚠️  Merkezi repoda commit edilmemiş değişiklik var; pull atlandı." >&2
    elif ! git -C "$CENTRAL" pull --ff-only -q; then
        echo "⚠️  git pull başarısız; mevcut sürümle devam ediliyor." >&2
    fi
fi

export AI_OLAF_TEAM_DIR="$CENTRAL"
exec bash "$CENTRAL/scripts/olaf-init.sh" ${ARGS[@]+"${ARGS[@]}"}
