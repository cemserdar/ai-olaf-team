#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Hata Geçmişine Göre Model Seçimi (olaf-model)
# ==============================================================================
# Review bulgularını işi yapan modele göre sayar ve göreve uygun modeli seçer.
# Kayıt: .olaf/memory/model-log.tsv (yalnızca bu projede; silinirse geçmiş sıfırlanır).
#
# Kullanım:  .olaf/scripts/olaf-model.sh <komut> [seçenekler]
#   pick    TASK-ID --agent X [--level easy|normal|hard]   görevin modelini seçer ve kaydeder
#   review  TASK-ID [--high N] [--medium N] [--low N] [--agent X] [--model M] [--note "…"]
#           review sonucunu yazar (bulgu yoksa da). Model verilmezse son pick kaydındaki model
#   report  model ve ajan başına hata tablosu
#   Ortak: [--ide claude|gemini|cursor|copilot|codex|none] [--root <proje>]
# Kural: son 60 günde en az 3 işi incelenen ve iş başına 3+ puan alan model o ajana verilmez,
# bir üst katman seçilir. Puan: yüksek = 3, orta = 1, düşük = 0. Elle seçilen model değiştirilmez.
# Çıkış kodları: 0 tamam, 2 kullanım hatası
# ==============================================================================
set -eo pipefail
export LC_ALL=C

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
die() { echo "HATA: $1" >&2; exit 2; }
CMD="${1:-}"; [ $# -gt 0 ] && shift
ID=""; AGENT=""; LEVEL="normal"; HIGH=0; MEDIUM=0; LOW=0; MODEL=""; NOTE=""; IDE=""; ROOT=""; CATALOG=""
while [ $# -gt 0 ]; do
    case "$1" in
        --agent|--level|--high|--medium|--low|--model|--note|--ide|--root|--catalog)
            [ $# -ge 2 ] || die "$1 bir değer ister."
            case "$1" in
                --agent) AGENT="$2" ;; --level) LEVEL="$2" ;; --high) HIGH="$2" ;; --medium) MEDIUM="$2" ;;
                --low) LOW="$2" ;; --model) MODEL="$2" ;; --note) NOTE="$2" ;; --ide) IDE="$2" ;;
                --root) ROOT="$2" ;; --catalog) CATALOG="$2" ;;
            esac
            shift 2 ;;
        -h|--help) sed -n 2,19p "$0"; exit 0 ;;
        -*) die "Bilinmeyen parametre: $1" ;;
        *) [ -z "$ID" ] || die "Fazla argüman: $1"; ID="$1"; shift ;;
    esac
done
# tiers: olaf-init'in iç komutu; geçmişin değiştirdiği katmanları "ajan<TAB>katman" olarak basar
case "$CMD" in pick|review|report|tiers) ;; ""|-h|--help|help) sed -n 2,19p "$0"; exit 0 ;; *) die "Bilinmeyen komut: $CMD" ;; esac

if [ -z "$ROOT" ]; then
    if [ "$(basename "$(dirname "$SCRIPT_DIR")")" = ".olaf" ]; then
        ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
    else
        ROOT="$(pwd)"
        while [ "$ROOT" != "/" ] && [ ! -d "$ROOT/.olaf/memory" ]; do ROOT="$(dirname "$ROOT")"; done
    fi
fi
[ -d "$ROOT/.olaf/memory" ] || die "$ROOT/.olaf/memory bulunamadı (önce olaf-init)."
LOG="$ROOT/.olaf/memory/model-log.tsv"
CONFIG="$ROOT/.olaf/config"
[ -n "$CATALOG" ] || CATALOG="$ROOT/.olaf/agents.tsv"
MODELS="$SCRIPT_DIR/../models.conf"; [ -f "$MODELS" ] || MODELS="$SCRIPT_DIR/../core/models.conf"

clean() { printf '%s' "$1" | tr -d '`@|\r' | tr '\t\n' '  ' | sed -e 's/^ *//' -e 's/ *$//'; }
ID="$(clean "$ID" | tr '[:lower:]' '[:upper:]')"
AGENT="$(clean "$AGENT")"; MODEL="$(clean "$MODEL")"; NOTE="$(clean "$NOTE")"
config_get() { [ -f "$CONFIG" ] || return 0; sed -n "s/^$1=//p" "$CONFIG" | head -n 1 | tr -d '\r'; }

if [ -z "$IDE" ] && [ "$CMD" = pick ]; then
    TOOLS=""; COUNT=0
    for t in claude gemini cursor copilot codex; do
        case ",$(config_get ide)," in *",$t,"*) TOOLS="${TOOLS:+$TOOLS, }$t"; COUNT=$((COUNT + 1)); IDE=$t ;; esac
    done
    if [ "$COUNT" -gt 1 ]; then
        # Birden çok araç kurulu: çalışan araç kendini belli etmiyorsa tahmin edilmez
        case "${CLAUDECODE:+x}$TOOLS" in
            xclaude*) IDE=claude ;;
            *) die "birden çok araç kurulu ($TOOLS); şu an çalıştığın aracı --ide ile yaz." ;;
        esac
    fi
fi
IDE="${IDE:-none}"
case "$IDE" in claude|gemini|cursor|copilot|codex|none) ;; *) die "--ide claude, gemini, cursor, copilot, codex veya none olmalı." ;; esac
case "$LEVEL" in easy|kolay) LEVEL=easy ;; normal) ;; hard|zor) LEVEL=hard ;; *) die "--level easy, normal veya hard olmalı." ;; esac

# Katmanın bu araçtaki model adı (none: katmanın kendisi)
tier_model() {
    local m=""
    [ "$IDE" = none ] || m="$(config_get "tier\.$IDE\.$1")"
    [ "$IDE" = none ] || [ -n "$m" ] || m="$(sed -n "s/^$IDE\.$1=//p" "$MODELS" 2>/dev/null | head -n 1 | tr -d '\r')"
    echo "${m:-$1}"
}
# Kurulu ajanın katmanı ya da elle yazılmış model adı
agent_value() { awk -F'\t' -v a="$1" '!/^#/ && $1 == a { print $3; exit }' "$CATALOG" 2>/dev/null; }
# Kullanıcının elle seçtiği model (auto = seçilmemiş)
pinned() {
    local v
    if [ "$1" = pm ]; then
        v="$(config_get model.pm)"; [ -n "$v" ] || v="$(config_get model.orchestrator)"
    else
        v="$(config_get "model.$1")"; [ -n "$v" ] || v="$(config_get model.default)"
    fi
    [ "$v" = auto ] || echo "$v"
}

# Geçmiş: aynı ailenin adları birleşir (claude-sonnet-5-6 = sonnet). Sonuç STATS değişkeninde,
# satır: sıra anahtarı, ajan (* = tümü), model, iş, yüksek, orta, düşük, puan x10, karar
# Aynı göreve yeni pick yapılırsa yeni iş sayılır; aynı işin birden fazla review'ü tek iştir.
CANON='
    function canon(s) { s = tolower(s)
        if (s ~ /haiku/) return "haiku"; if (s ~ /sonnet/) return "sonnet"
        if (s ~ /opus/ || s == "best") return "opus"; if (s ~ /fable/) return "fable"
        if (s ~ /composer/) return "composer"; if (s ~ /^grok/) return "grok"
        if (s ~ /^gpt/) { if (s ~ /luna/) return "gpt-luna"; if (s ~ /terra/) return "gpt-terra"; if (s ~ /sol/) return "gpt-sol"; if (s ~ /astra/) return "gpt-astra" }
        if (s ~ /^gemini/) { if (s ~ /flash-lite/) return "flash-lite"; if (s ~ /flash/) return "flash"; if (s ~ /pro/) return "pro" }
        return s }
'
STATS=""
load_stats() {
    [ -f "$LOG" ] || return 0
    STATS="$(awk -F'\t' -v OFS='\t' -v today="$(date +%Y-%m-%d)" "$CANON"'
        function jdn(s,   p, a, y, m) { split(s, p, "-"); a = int((14 - p[2]) / 12); y = p[1] + 4800 - a; m = p[2] + 12 * a - 3
            return p[3] + int((153 * m + 2) / 5) + 365 * y + int(y / 4) - int(y / 100) + int(y / 400) }
        function add(a, m, k) { k = a "\t" m; if (!((k, job) in seen)) { seen[k, job] = 1; n[k]++ } h[k] += $6; o[k] += $7; l[k] += $8 }
        BEGIN { now = jdn(today) }
        { sub(/\r$/, "") }
        /^#/ || NF < 8 { next }
        $2 == "pick" { gen[$3]++; next }
        $2 == "review" && now - jdn($1) <= 60 { m = canon($5); job = $3 "|" gen[$3] "|" $4 "|" m; add("*", m); add($4, m) }
        END { for (k in n) { t = int((30 * h[k] + 10 * o[k]) / n[k])
            v = n[k] < 3 ? "veri az" : (t >= 30 ? "kullanma" : "uygun")
            print sprintf("%09d", 999999999 - t) "\t" k, n[k], h[k], o[k], l[k], t, v } }' "$LOG" | sort)"
}
stat_of() { printf '%s\n' "$STATS" | awk -F'\t' -v a="$1" -v m="$2" "$CANON"'BEGIN { m = canon(m) } $2 == a && $3 == m { print $4 "\t" $5 "\t" $6 "\t" $8 "\t" $9; exit }'; }

# resolve <ajan> <temel katman> : TIER (seçilen), SKIPPED (geçmiş yüzünden atlananlar), ALLBAD
resolve() {
    local t m s score best=""
    TIER=""; SKIPPED=""; ALLBAD=false
    for t in small medium large; do
        case "$2:$t" in medium:small|large:small|large:medium) continue ;; esac
        m="$(tier_model "$t")"; s="$(stat_of "$1" "$m")"
        case "$s" in
            *kullanma)
                SKIPPED="${SKIPPED:+$SKIPPED, }$m"
                score="$(printf '%s' "$s" | cut -f4)"
                if [ -z "$best" ] || [ "$score" -le "$best" ]; then best="$score"; TIER="$t"; fi ;;
            *) TIER="$t"; return 0 ;;
        esac
    done
    ALLBAD=true
}

# Alt ajan dosyası ve içindeki model satırı. Claude Code modeli başlatma parametresiyle alır;
# diğer araçlarda seçilen model alt ajan başlatılmadan hemen önce dosyaya yazılır.
agent_rel() {
    case "$IDE" in
        copilot) echo ".github/agents/olaf-$1.agent.md" ;;
        codex) echo ".codex/agents/olaf-$1.toml" ;;
        *) echo ".$IDE/agents/olaf-$1.md" ;;
    esac
}
file_model() {
    awk '{ sub(/\r$/, "") } /^---$/ { if (++n == 2) exit; next } /^developer_instructions/ { exit }
        sub(/^model(:| =) */, "") { gsub(/"/, ""); print; exit }' "$1"
}
write_file_model() {   # write_file_model <dosya> <model>
    local toml=0 text
    [ "$IDE" != codex ] || toml=1
    text="$(awk -v m="$2" -v toml="$toml" '
        function put() { print (toml ? "model = \"" m "\"" : "model: " m); done = 1 }
        !done && (toml ? /^developer_instructions/ : (/^---/ && ++n == 2)) { put() }
        !done && /^model(:| =)/ { put(); next }
        { print }' "$1")"
    [ -n "$text" ] && printf '%s\n' "$text" > "$1"
}

append() {
    [ -f "$LOG" ] || printf '# tarih\ttür\tgörev\tajan\tmodel\tyüksek\torta\tdüşük\tnot\n' > "$LOG"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date +%Y-%m-%d)" "$@" >> "$LOG"
}

case "$CMD" in
tiers)
    load_stats
    [ -n "$STATS" ] || exit 0
    while IFS=$'\t' read -r a _ t _; do
        case "$a" in ''|'#'*) continue ;; esac
        case "$t" in small|medium|large) ;; *) continue ;; esac   # elle yazılmış model adı
        resolve "$a" "$t"
        if [ "$TIER" != "$t" ]; then printf '%s\t%s\n' "$a" "$TIER"; fi
    done < "$CATALOG"
    ;;
pick)
    [ -n "$ID" ] || die "Görev kimliği (TASK-ID) gerekli."
    [ -n "$AGENT" ] || die "--agent gerekli."
    BASE="$(agent_value "$AGENT")"
    [ -n "$BASE" ] || die "@$AGENT kurulu değil (.olaf/agents.tsv)."
    load_stats
    PIN="$(pinned "$AGENT")"
    REL="$(agent_rel "$AGENT")"
    if [ -n "$PIN" ]; then
        if [ "$IDE" != none ] && [ -f "$ROOT/$REL" ]; then
            CHOICE="$(file_model "$ROOT/$REL")"; CHOICE="${CHOICE:-inherit}"   # olaf-init araca göre çevirdi
        else
            case "$PIN" in small|medium|large) CHOICE="$(tier_model "$PIN")" ;; *) CHOICE="$PIN" ;; esac
        fi
        WHY="elle seçili; alt ajanı model parametresi vermeden başlat"
    else
        case "$LEVEL:$BASE" in
            easy:medium|normal:small|easy:small) START=small ;;
            normal:medium|hard:small) START=medium ;;
            *) START=large ;;
        esac
        resolve "$AGENT" "$START"
        CHOICE="$(tier_model "$TIER")"; WHY="$TIER katmanı"
        if $ALLBAD; then WHY="$WHY; uygun model kalmadı, en az hatalısı seçildi: görevi böl veya kullanıcıya elle model seçmesini öner"
        elif [ -n "$SKIPPED" ]; then WHY="$WHY; hata geçmişi yüzünden atlandı: $SKIPPED"; fi
    fi
    AVOID="$(printf '%s\n' "$STATS" | awk -F'\t' -v a="$AGENT" '$2 == a && $9 == "kullanma" { r = r (r == "" ? "" : ", ") $3 } END { print r }')"
    REC="$CHOICE"
    if [ -z "$PIN" ] && [ "$IDE" != none ] && [ "$IDE" != claude ]; then
        if [ -f "$ROOT/$REL" ]; then write_file_model "$ROOT/$REL" "$CHOICE"; WHY="$WHY; $REL içine yazıldı"
        else REC="?"; WHY="$WHY; alt ajan dosyası yok, model uygulanamaz (olaf-init --ide ile ekle)"; fi
    fi
    if [ "$IDE" = none ]; then
        # Bu araçlarda alt ajana model verilemez: gerçekte çalışan modeli review --model bildirir
        REC="?"; WHY="$WHY; gerçekte çalışan modeli review --model ile yaz"
    elif [ "$CHOICE" = inherit ]; then REC="?"; WHY="$WHY; review --model gerekli"; fi
    append pick "$ID" "$AGENT" "$REC" - - - "$LEVEL"
    echo "$CHOICE | $ID @$AGENT | $WHY${AVOID:+ | @$AGENT için kullanma: $AVOID}"
    ;;
review)
    [ -n "$ID" ] || die "Görev kimliği (TASK-ID) gerekli."
    for v in "$HIGH" "$MEDIUM" "$LOW"; do
        case "$v" in ''|*[!0-9]*|??????*) die "Bulgu sayıları 0 veya pozitif tam sayı olmalı: '$v'" ;; esac
    done
    HIGH=$((10#$HIGH)); MEDIUM=$((10#$MEDIUM)); LOW=$((10#$LOW))
    LAST=""
    [ ! -f "$LOG" ] || LAST="$(awk -F'\t' -v id="$ID" -v a="$AGENT" '$2 == "pick" && $3 == id && (a == "" || $4 == a) { r = $4 "\t" $5 } END { print r }' "$LOG")"
    [ -n "$AGENT" ] || AGENT="${LAST%%$'\t'*}"
    [ -n "$MODEL" ] || MODEL="${LAST#*$'\t'}"
    [ -n "$AGENT" ] || die "$ID için pick kaydı yok; --agent ve --model verin."
    case "$MODEL" in ''|'?'|inherit) die "$ID işini hangi modelin yaptığı bilinmiyor; --model <ad> verin." ;; esac
    append review "$ID" "$AGENT" "$MODEL" "$HIGH" "$MEDIUM" "$LOW" "$NOTE"
    echo "$ID @$AGENT $MODEL: $HIGH yüksek, $MEDIUM orta, $LOW düşük kaydedildi"
    ;;
report)
    load_stats
    if [ -z "$STATS" ]; then echo "Son 60 günde review kaydı yok."; exit 0; fi
    echo "== Model başına hata (son 60 gün) =="
    printf '%s\n' "$STATS" | awk -F'\t' '
        BEGIN { printf "  %-28s %4s %6s %5s %5s %8s\n", "model", "is", "yuksek", "orta", "dusuk", "puan/is" }
        $2 == "*" { printf "  %-28s %4d %6d %5d %5d %8s\n", $3, $4, $5, $6, $7, int($8 / 10) "." $8 % 10 }'
    echo "== Ajan ve model =="
    printf '%s\n' "$STATS" | awk -F'\t' '
        $2 != "*" { printf "  %-28s %4d %6d %5d %5d %8s  %s\n", "@" $2 " " $3, $4, $5, $6, $7, int($8 / 10) "." $8 % 10, $9 }'
    echo "Puan: yüksek 3, orta 1. En az 3 işte ortalama 3 ve üstü: o ajana verilmez."
    ;;
esac
