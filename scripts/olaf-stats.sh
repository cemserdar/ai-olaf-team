#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Gerçek Kullanım İstatistiği (olaf-stats)
# ==============================================================================
# Hangi ajanın ne kadar token harcadığını gösterir.
#  1. Gerçek kullanım: Claude Code oturum kayıtlarından (~/.claude/projects/...)
#     ana sohbetin ve her alt ajan çağrısının (olaf-<ajan>) token sayıları. jq gerekir.
#  2. Görev panosu: biten görevlerin ajanlara dağılımı ve çağrı başına tahmini yük
#     (her IDE'de çalışır; sprint tablosu + .olaf/memory/archive/).
#
# Kullanım:  .olaf/scripts/olaf-stats.sh [--days N] [--claude-dir <klasör>] [--root <proje>]
#   --days N        yalnızca son N günde değişen oturum kayıtları
#   --claude-dir    Claude Code kayıt klasörü (varsayılan: projeye göre bulunur)
# ==============================================================================
set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DAYS=""; CDIR=""; ROOT=""
while [ $# -gt 0 ]; do
    case "$1" in
        --days) DAYS="$2"; shift 2 ;;
        --claude-dir) CDIR="$2"; shift 2 ;;
        --root) ROOT="$2"; shift 2 ;;
        -h|--help) sed -n 2,14p "$0"; exit 0 ;;
        *) echo "Bilinmeyen parametre: $1" >&2; exit 2 ;;
    esac
done
if [ -z "$ROOT" ]; then
    if [ "$(basename "$(dirname "$SCRIPT_DIR")")" = ".olaf" ]; then ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"; else ROOT="$(pwd)"; fi
fi
if [ ! -d "$ROOT/.olaf" ]; then echo "HATA: $ROOT içinde .olaf/ yok. Proje kökünde çalıştırın veya --root verin." >&2; exit 2; fi
if [ -z "$CDIR" ]; then
    p="$(cd "$ROOT" && pwd -W 2>/dev/null || pwd)"
    CDIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/$(printf '%s' "$p" | sed 's/[^A-Za-z0-9]/-/g')"
fi
export LC_ALL=C

echo "== Gerçek kullanım (Claude Code oturum kayıtları) =="
FILES=()
if [ -d "$CDIR" ]; then
    if [ -n "$DAYS" ]; then
        while IFS= read -r f; do FILES+=("$f"); done < <(find "$CDIR" -maxdepth 1 -name '*.jsonl' -type f -mtime -"$DAYS" | sort)
    else
        while IFS= read -r f; do FILES+=("$f"); done < <(find "$CDIR" -maxdepth 1 -name '*.jsonl' -type f | sort)
    fi
fi
if [ ${#FILES[@]} -eq 0 ]; then
    echo "  Bu proje için Claude Code kaydı yok ($CDIR)."
elif ! command -v jq >/dev/null 2>&1; then
    echo "  jq bulunamadı: gerçek kullanım için jq kurun (Windows'ta olaf-stats.ps1 jq istemez)."
else
    # Satır türleri: U=ana sohbet kullanımı, T=alt ajan çağrısı, R=alt ajan sonucu
    JQ_MAIN='fromjson? // empty
      | if .type == "assistant" and (.isSidechain | not) and (.message.usage | type) == "object" then
          (.message.usage as $u | ["U", (.message.id // .uuid // "-"), ($u.input_tokens // 0), ($u.cache_creation_input_tokens // 0), ($u.cache_read_input_tokens // 0), ($u.output_tokens // 0)] | @tsv),
          (.message.content[]? | select(type == "object" and .type == "tool_use" and (.name == "Task" or .name == "Agent"))
            | ["T", .id, (.input.subagent_type // "general-purpose")] | @tsv)
        elif .type == "user" and (.toolUseResult | type) == "object" and (.toolUseResult.totalTokens // null) != null then
          .toolUseResult as $r | .message.content[]? | select(type == "object" and .type == "tool_result")
            | ["R", .tool_use_id, (($r.agentId // "") | if . == "" then "-" else . end), $r.totalTokens, ($r.usage.output_tokens // 0)] | @tsv
        else empty end'
    JQ_SUB='fromjson? // empty
      | select(.type == "assistant" and (.message.usage | type) == "object")
      | .message.usage as $u | [(.message.id // .uuid // "-"), (($u.input_tokens // 0) + ($u.cache_creation_input_tokens // 0)), ($u.cache_read_input_tokens // 0), ($u.output_tokens // 0)] | @tsv'
    TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT
    for f in "${FILES[@]}"; do
        sid="$(basename "$f" .jsonl)"
        jq -R -r "$JQ_MAIN" "$f" | awk -F'\t' -v OFS='\t' '
            $1 == "U" { if (!seen[$2]++) { mi += $3 + $4; mc += $5; mo += $6 } next }
            $1 == "T" { type[$2] = $3; next }
            $1 == "R" { if ($2 in type) print "R", type[$2], $3, $4, $5 }
            END { print "M", mi + 0, mc + 0, mo + 0 }' | while IFS=$'\t' read -r kind a b c d; do
                if [ "$kind" = M ]; then printf 'ana sohbet\t1\t%s\t%s\t%s\n' "$a" "$b" "$c"; continue; fi
                name="$a"; case "$name" in olaf-*) name="@${name#olaf-}" ;; esac
                sub="$CDIR/$sid/subagents/agent-$b.jsonl"
                if [ "$b" != "-" ] && [ -f "$sub" ]; then
                    jq -R -r "$JQ_SUB" "$sub" | awk -F'\t' -v n="$name" '!seen[$1]++ { i += $2; ca += $3; o += $4 } END { printf "%s\t1\t%d\t%d\t%d\n", n, i, ca, o }'
                else
                    # Ayrıntılı kayıt yoksa: çağrının toplam token'ı (girdi+önbellek ayrımı bilinmez)
                    printf '%s\t1\t%s\t0\t%s\n' "$name" "$((c - d))" "$d"
                fi
            done
    done > "$TMP"
    awk -F'\t' -v OFS='\t' '
        { calls[$1] += $2; inp[$1] += $3; cache[$1] += $4; out[$1] += $5 }
        END { for (n in calls) print n, calls[n], inp[n], cache[n], out[n], inp[n] + cache[n] + out[n] }' "$TMP" \
        | sort -t "$(printf '\t')" -k6,6nr -k1,1 > "$TMP.sorted"
    echo "  ${#FILES[@]} oturum · $CDIR"
    echo '  kim                     çağrı        girdi    önbellekten      çıktı       toplam'
    awk -F'\t' '$1 == "ana sohbet" { printf "  %-22s %6s %12s %14s %10s %12s\n", "ana sohbet (oturum)", $2, $3, $4, $5, $6 }' "$TMP.sorted"
    awk -F'\t' '$1 != "ana sohbet" { printf "  %-22s %6s %12s %14s %10s %12s\n", $1, $2, $3, $4, $5, $6 }' "$TMP.sorted"
    awk -F'\t' '{ t += $6; c += $4 } END { if (t > 0) printf "  Toplam %d token; %%%d önbellekten okundu (daha ucuz).\n", t, c * 100 / t }' "$TMP.sorted"
    rm -f "$TMP.sorted"
fi

echo
echo "== Görev panosu (biten görevler ve çağrı başına tahmini yük) =="
# Biten görevler: active-sprint.md + archive/*.md tablolarında Durum sütunu "Tamamlandı"
SRC=()
[ -f "$ROOT/.olaf/memory/active-sprint.md" ] && SRC+=("$ROOT/.olaf/memory/active-sprint.md")
for f in "$ROOT/.olaf/memory/archive/"*.md; do [ -f "$f" ] && SRC+=("$f"); done
if [ ${#SRC[@]} -eq 0 ]; then
    echo "  Sprint tablosu yok."
else
    DONE="$(awk -F'|' '
        /^\|/ && NF >= 9 && $0 !~ /Görev ID/ && $0 !~ /^\|[ :|-]+\|?[ \t]*$/ {
            st = $8; if (st !~ /Tamamland|TAMAMLAND|Bitti|✅|[Dd]one/) next
            id = $3; gsub(/[`@ \t]/, "", id); a = $5; gsub(/[`@ \t]/, "", a)
            if (id == "" || a == "" || seen[id]++) next
            n[a]++ }
        END { for (a in n) print n[a] "\t" a }' "${SRC[@]}" | sort -t "$(printf '\t')" -k1,1nr -k2,2)"
    if [ -z "$DONE" ]; then
        echo "  Henüz biten görev yok."
    else
        echo '  ajan            görev ~Olaf yükü/çağrı'
        while IFS=$'\t' read -r n a; do
            dna=0
            for f in "$ROOT/.olaf/base-agents/"[0-9][0-9]-"$a"-agent.md; do [ -f "$f" ] && dna=$(wc -c < "$f" | tr -d ' '); done
            sk=0; [ -f "$ROOT/.olaf/learned-skills/$a-skills.md" ] && sk=$(wc -c < "$ROOT/.olaf/learned-skills/$a-skills.md" | tr -d ' ')
            printf '  %-14s %6s %16s\n' "@$a" "$n" "$(( (dna + sk) * 10 / 32 ))"
        done <<< "$DONE"
        echo "  (~Olaf yükü: yalnızca ajan DNA + skills, ~3,2 bayt = 1 token. Gerçek çağrı IDE sistem istemi, araçlar, brief ve kodla çok daha büyüktür; Claude Code'da yukarıdaki gerçek kullanıma bakın.)"
    fi
fi
exit 0
