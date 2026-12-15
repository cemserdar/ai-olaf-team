#!/usr/bin/env bash
# ==============================================================================
# VERSION geçmişinden eksik sürüm etiketlerini ve GitHub Release'leri oluşturur.
# ==============================================================================
# main'in ilk-ebeveyn geçmişinde VERSION dosyasının her yeni değeri için, o değerin
# ilk göründüğü commit'e vX.Y.Z etiketi ve CHANGELOG.md bölümüyle bir Release açar.
# Zaten var olan Release'lere dokunmaz; bu yüzden her çalıştırmada güvenle tekrarlanır.
# "Latest" işareti yalnızca güncel VERSION'a verilir.
#
# Gerekenler: git (tam geçmiş), gh (GH_TOKEN), GITHUB_REPOSITORY.
# Kullanım:  bash .github/ci/release.sh [--dry-run]
# ==============================================================================
set -euo pipefail
DRY=false
[ "${1:-}" = "--dry-run" ] && DRY=true
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
CURRENT="$(tr -d '[:space:]' < VERSION)"
NOTES="$(mktemp)"
trap 'rm -f "$NOTES"' EXIT

SEEN=" "
# Eskiden yeniye: VERSION'a dokunan commit'ler
for sha in $(git log --first-parent --reverse --format=%H HEAD -- VERSION); do
    ver="$(git show "$sha:VERSION" 2>/dev/null | tr -d '[:space:]' || true)"
    [[ "$ver" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || continue
    case "$SEEN" in *" $ver "*) continue ;; esac
    SEEN="$SEEN$ver "
    tag="v$ver"
    if ! $DRY && gh release view "$tag" >/dev/null 2>&1; then
        echo "= $tag zaten yayında"
        continue
    fi
    bash .github/ci/release-notes.sh "$ver" CHANGELOG.md > "$NOTES"
    if [ ! -s "$NOTES" ]; then
        echo "Ayrıntılar için CHANGELOG.md dosyasına bakın." > "$NOTES"
    fi
    printf '\n---\nKurulum ve güncelleme: [README](https://github.com/%s#readme) · Tüm değişiklikler: [CHANGELOG.md](https://github.com/%s/blob/%s/CHANGELOG.md)\n' \
        "${GITHUB_REPOSITORY:-cemserdar/ai-olaf-team}" "${GITHUB_REPOSITORY:-cemserdar/ai-olaf-team}" "$tag" >> "$NOTES"
    latest=false
    [ "$ver" = "$CURRENT" ] && latest=true
    if $DRY; then
        echo "+ $tag → ${sha:0:7} (latest=$latest)"
        sed 's/^/    /' "$NOTES"
    else
        gh release create "$tag" --target "$sha" --title "AI Olaf Team $tag" --notes-file "$NOTES" --latest="$latest"
        echo "+ $tag yayınlandı (${sha:0:7}, latest=$latest)"
    fi
done
