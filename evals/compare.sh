#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Kalite testi sonuçlarını karşılaştır (sürümden sürüme)
# ==============================================================================
# Kullanım: evals/compare.sh <eski.json> <yeni.json> [--markdown] [--max-drop N] [--max-token-rise Y] [--strict-tokens]
#   --max-drop N         bir görevin puanı N puandan fazla düşerse başarısız (varsayılan 10)
#   --max-token-rise Y   bir görevin token kullanımı %Y'den fazla artarsa uyarı (varsayılan 30)
#   --strict-tokens      token artışı uyarısı da başarısızlık sayılır
#   --markdown           tabloyu Markdown olarak yaz (GitHub iş özeti için)
# Çıkış kodu: 0 = gerileme yok, 1 = kalite (veya --strict-tokens ile token) gerilemesi, 2 = kullanım hatası
# ==============================================================================
set -eo pipefail
OLD=""; NEW=""; MD=false; MAX_DROP=10; MAX_RISE=30; STRICT=false
while [ $# -gt 0 ]; do
    case "$1" in
        --markdown) MD=true; shift ;;
        --max-drop) MAX_DROP="$2"; shift 2 ;;
        --max-token-rise) MAX_RISE="$2"; shift 2 ;;
        --strict-tokens) STRICT=true; shift ;;
        -h|--help) sed -n 2,11p "$0"; exit 0 ;;
        *) if [ -z "$OLD" ]; then OLD="$1"; elif [ -z "$NEW" ]; then NEW="$1"; else echo "Fazla parametre: $1" >&2; exit 2; fi; shift ;;
    esac
done
[ -f "$OLD" ] && [ -f "$NEW" ] || { echo "Kullanım: compare.sh <eski.json> <yeni.json>" >&2; exit 2; }

REPORT="$(jq -n --slurpfile o "$OLD" --slurpfile n "$NEW" --argjson drop "$MAX_DROP" --argjson rise "$MAX_RISE" '
  ($o[0]) as $O | ($n[0]) as $N
  | ($O.tasks | map({key: .id, value: .}) | from_entries) as $ot
  | [ $N.tasks[] | . as $t | ($ot[$t.id]) as $p
      | { id: $t.id, new_score: $t.score, old_score: ($p.score // null),
          new_tokens: $t.tokens.total, old_tokens: ($p.tokens.total // null) }
      | .score_delta = (if .old_score == null then null else .new_score - .old_score end)
      | .token_pct = (if (.old_tokens // 0) > 0 then ((.new_tokens - .old_tokens) * 100 / .old_tokens | round) else null end)
      | .quality_regression = (.score_delta != null and .score_delta < -$drop)
      | .token_regression = (.token_pct != null and .token_pct > $rise) ] as $rows
  | { old_version: $O.version, new_version: $N.version,
      old_score: $O.summary.score, new_score: $N.summary.score,
      old_tokens: $O.summary.tokens, new_tokens: $N.summary.tokens,
      rows: $rows,
      quality_regression: ($rows | any(.quality_regression)),
      token_regression: ($rows | any(.token_regression)) }')"


if $MD; then
    echo "### Ajan kalite testleri: $(jq -r '.old_version' <<< "$REPORT") → $(jq -r '.new_version' <<< "$REPORT")"
    echo ""
    echo "| Görev | Puan | Değişim | Token | Token değişimi | Durum |"
    echo "| :--- | ---: | ---: | ---: | ---: | :--- |"
    jq -r '.rows[] | "| \(.id) | \(.new_score) | \(if .score_delta == null then "yeni" elif .score_delta > 0 then "+\(.score_delta)" else "\(.score_delta)" end) | \(.new_tokens) | \(if .token_pct == null then "-" elif .token_pct > 0 then "+%\(.token_pct)" else "%\(.token_pct)" end) | \(if .quality_regression then "❌ kalite düştü" elif .token_regression then "⚠️ token arttı" else "✅" end) |"' <<< "$REPORT"
    jq -r '"| **Toplam** | **\(.new_score)** | \(.new_score - .old_score) | \(.new_tokens) | \(if .old_tokens > 0 then "%\((.new_tokens - .old_tokens) * 100 / .old_tokens | round)" else "-" end) | |"' <<< "$REPORT"
else
    printf '%-22s %7s %8s %10s %9s  %s\n' "Görev" "Puan" "Değişim" "Token" "Token %" "Durum"
    jq -r '.rows[] | [.id, .new_score, (.score_delta // "yeni"), .new_tokens, (.token_pct // "-"),
           (if .quality_regression then "KALİTE DÜŞTÜ" elif .token_regression then "token arttı" else "ok" end)] | @tsv' <<< "$REPORT" \
      | while IFS=$'\t' read -r id sc d tk tp st; do printf '%-22s %7s %8s %10s %9s  %s\n' "$id" "$sc" "$d" "$tk" "$tp" "$st"; done
    jq -r '"Toplam: \(.old_version) \(.old_score) → \(.new_version) \(.new_score) puan; token \(.old_tokens) → \(.new_tokens)"' <<< "$REPORT"
fi

rc=0
if [ "$(jq -r '.quality_regression' <<< "$REPORT")" = true ]; then
    echo "SONUÇ: kalite gerilemesi var (bir görevde $MAX_DROP puandan fazla düşüş)." >&2; rc=1
fi
if [ "$(jq -r '.token_regression' <<< "$REPORT")" = true ]; then
    echo "UYARI: bir görevde token kullanımı %$MAX_RISE'den fazla arttı." >&2
    $STRICT && rc=1
fi
exit $rc
