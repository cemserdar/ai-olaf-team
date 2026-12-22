#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - PRE-COMMIT GUARD (olaf-init tarafından .olaf/scripts/ içine kopyalanır)
# ==============================================================================
# .git/hooks/pre-commit bu betiği çağırır. Commit'e girmek üzere olan Olaf
# dosyalarını (.olaf/, .olaf/managed-paths ve .olaf/build-paths içindekiler) staging'den
# çıkarır; projenin kendi dosyalarına dokunmaz. Commit'i yalnızca geriye hiçbir
# dosya kalmadıysa durdurur (yoksa git boş bir commit oluştururdu).
# ==============================================================================

# Build gizlemeyi güncel tut (ör. Dockerfile sonradan eklendiyse)
if [ -f ".olaf/scripts/olaf-build-hide.sh" ]; then
    bash ".olaf/scripts/olaf-build-hide.sh" --quiet 2>/dev/null || true
fi

PATHS=(.olaf)
for list in .olaf/managed-paths .olaf/build-paths; do
    [ -f "$list" ] || continue
    while IFS= read -r p || [ -n "$p" ]; do
        [ -n "$p" ] && PATHS+=("$p")
    done < "$list"
done

STAGED=$(git diff --cached --name-only -- "${PATHS[@]}" 2>/dev/null || true)
[ -z "$STAGED" ] && exit 0

echo "🛡️  [AI Olaf Team] Ekip/hafıza dosyaları commit'ten ayrıştırılıyor (un-staged):"
echo "$STAGED" | sed 's/^/     /'

if git rev-parse --verify -q HEAD >/dev/null 2>&1; then
    git reset -q HEAD -- "${PATHS[@]}" 2>/dev/null || true
else
    # İlk commit: HEAD yok, doğrudan index'ten çıkar (dosyalar diskte kalır)
    git rm --cached -r -q --ignore-unmatch -- "${PATHS[@]}" 2>/dev/null || true
fi

if git diff --cached --quiet 2>/dev/null; then
    echo "⛔ [AI Olaf Team] Commit'te yalnızca Olaf dosyaları vardı; boş commit oluşmasın diye commit iptal edildi."
    exit 1
fi
echo "✓ [AI Olaf Team] Yalnızca projenin kaynak kodları commit edilecek."
exit 0
