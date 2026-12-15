#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Token ve Bağlam Raporu (olaf-token-report)
# ==============================================================================
# Projede her mesajda otomatik yüklenen dosyaları (sabit yük), ajan başına yükü
# ve hafıza dosyalarının boyut bütçesini ölçer.
# Token sayısı tahminidir: Türkçe Markdown için ~3,2 bayt = 1 token.
#
# Kullanım:  .olaf/scripts/olaf-token-report.sh [--root <proje>] [--strict]
#   --strict : bütçe aşılırsa 1 ile çıkar (CI için)
# ==============================================================================
set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT=""
STRICT=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --root) ROOT="$2"; shift 2 ;;
        --strict) STRICT=true; shift ;;
        -h|--help) sed -n 2,12p "$0"; exit 0 ;;
        *) echo "Bilinmeyen parametre: $1" >&2; exit 2 ;;
    esac
done
if [[ -z "$ROOT" ]]; then
    if [[ "$(basename "$(dirname "$SCRIPT_DIR")")" == ".olaf" ]]; then
        ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
    else
        ROOT="$(pwd)"
    fi
fi
cd "$ROOT"
if [[ ! -d .olaf ]]; then
    echo "HATA: $ROOT içinde .olaf/ bulunamadı. Proje kökünde çalıştırın veya --root verin." >&2
    exit 2
fi

ALWAYS_ON_BUDGET=2500   # token, mesaj başına
AGENT_BUDGET=2500       # token, çekirdek DNA + kendi skills
OVER=0

bytes() { [[ -f "$1" ]] && wc -c < "$1" | tr -d ' ' || echo 0; }
tok() { echo $(( $1 * 10 / 32 )); }

echo "== Sabit yük (IDE'nin her mesajda otomatik okuduğu dosyalar) =="
# Tahmin: AGENTS.md + .olaf/OLAF.md + IDE'ye özgü köprülerden en büyüğü
# (çoğu IDE AGENTS.md'ye ek olarak kendi dosyasını da okur) + always_on kurallar.
ALWAYS=0; MAXNATIVE=0
for f in AGENTS.md .olaf/OLAF.md GEMINI.md CLAUDE.md .cursorrules .clinerules .github/copilot-instructions.md .idx/airules.md .gemini/styleguide.md; do
    [[ -f "$f" ]] || continue
    b=$(bytes "$f")
    printf "  %-36s %6s bayt  ~%5s token\n" "$f" "$b" "$(tok "$b")"
    case "$f" in
        AGENTS.md|.olaf/OLAF.md) ALWAYS=$((ALWAYS + b)) ;;
        *) (( b > MAXNATIVE )) && MAXNATIVE=$b ;;
    esac
done
ALWAYS=$((ALWAYS + MAXNATIVE))
for f in .agents/rules/*.md .agent/rules/*.md .cursor/rules/*.mdc; do
    [[ -f "$f" ]] || continue
    if grep -qE '^(trigger: *always_on|alwaysApply: *true)' "$f"; then
        b=$(bytes "$f"); ALWAYS=$((ALWAYS + b))
        printf "  %-36s %6s bayt  ~%5s token (always_on)\n" "$f" "$b" "$(tok "$b")"
    fi
done
printf "  MESAJ BAŞINA TAHMİN                  %6s bayt  ~%5s token (bütçe %s)\n" "$ALWAYS" "$(tok "$ALWAYS")" "$ALWAYS_ON_BUDGET"
if (( $(tok "$ALWAYS") > ALWAYS_ON_BUDGET )); then echo "  ⚠️  Sabit yük bütçeyi aşıyor."; OVER=1; fi

echo
echo "== Ajan çağrısı başına yük (çekirdek DNA + kendi skills) =="
for f in .olaf/base-agents/[0-9][0-9]-*-agent.md; do
    [[ -f "$f" ]] || continue
    name="$(basename "$f")"; agent="${name:3}"; agent="${agent%-agent.md}"
    b1=$(bytes "$f"); b2=$(bytes ".olaf/learned-skills/${agent}-skills.md")
    t=$(tok $((b1 + b2)))
    flag=""; if (( t > AGENT_BUDGET )); then flag="  ⚠️"; OVER=1; fi
    printf "  @%-10s DNA %6s + skills %6s bayt  ~%5s token%s\n" "$agent" "$b1" "$b2" "$t" "$flag"
done

echo
echo "== Hafıza bütçesi (.olaf/rules/memory-hygiene.md) =="
check() {
    local f="$1" limit="$2" b
    [[ -f "$f" ]] || return 0
    b=$(bytes "$f")
    if (( b > limit )); then
        printf "  ⚠️  %-44s %6s / %s bayt  -> /olaf-compact çalıştırın\n" "$f" "$b" "$limit"; OVER=1
    else
        printf "  ✓  %-44s %6s / %s bayt\n" "$f" "$b" "$limit"
    fi
}
check .olaf/memory/project-brain.md 6144
check .olaf/memory/active-sprint.md 4096
check .olaf/memory/handover.md 2500
for f in .olaf/learned-skills/*-skills.md; do check "$f" 4096; done

echo
if [[ $OVER -eq 1 ]]; then
    echo "Sonuç: bütçe aşımı var."
    [[ "$STRICT" == true ]] && exit 1
else
    echo "Sonuç: tüm bütçeler içinde."
fi
exit 0
