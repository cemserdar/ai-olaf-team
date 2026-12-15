#!/usr/bin/env bash
# CHANGELOG.md içinden bir sürümün bölümünü yazdırır (başlık hariç, baş/son boş satırlar kırpılır).
# Kullanım: release-notes.sh <sürüm> [CHANGELOG.md]
set -euo pipefail
VER="${1:?sürüm gerekli}"
FILE="${2:-CHANGELOG.md}"
awk -v v="$VER" '
    index($0, "## [" v "]") == 1 { on = 1; next }
    on && /^## / { exit }
    on && /^\[[^]]+\]: / { exit }
    on { print }
' "$FILE" | awk 'NF { started = 1 } started { lines[++n] = $0 } END { while (n > 0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i = 1; i <= n; i++) print lines[i] }'
