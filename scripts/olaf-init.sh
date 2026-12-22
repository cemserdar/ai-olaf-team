#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - OTONOM YAZILIM TAKIMI PROJE ENTEGRASYON MOTORU (olaf-init)
# ==============================================================================
# Bu betik, çalıştırıldığı herhangi bir projeye "AI Olaf Team" 16 kişilik otonom
# ekibini bağlar, projenin röntgenini çeker, hafıza ve kural köprülerini kurar.
# ==============================================================================

set -e

# Kullanım: olaf-init [--ide <liste>] [--profile <ad> | --agents <liste>] [--add <liste>] [--remove <liste>]
#                   [--models] [--model orchestrator=<m>,default=<m>,<ajan>=<m>]
#   Varsayılan: tüm ajanlar ve yalnızca AGENTS.md (kısa bir yönlendirme). Diğer her şey .olaf/ içindedir.
#   Seçimler .olaf/config dosyasına kaydedilir; olaf-update aynı seçimleri kullanır.
IDE_ARG=""
PROFILE_ARG=""
AGENTS_ARG=""
ADD_ARG=""
REMOVE_ARG=""
MODEL_ARG=""
MODELS_INTERACTIVE=false
STACK_ARG=""
print_help() {
    echo "Kullanım: olaf-init [--ide <liste>] [--profile <ad> | --agents <liste>] [--add <liste>] [--remove <liste>]"
    echo ""
    echo "--ide (virgülle birden fazla; all = hepsi, none = kökte dosya yok):"
    echo "  agents      AGENTS.md yönlendirmesi (varsayılan; Antigravity, Cursor, Copilot, Cline, Codex okur)"
    echo "  antigravity .agents/workflows/ altında /pm, /olaf-train gibi yerel slash komutları"
    echo "  claude      CLAUDE.md + .claude/agents/olaf-*.md (ajan başına model) + .claude/skills/ (/pm vb.)"
    echo "  skills      .agents/skills/<komut>/SKILL.md (Agent Skills standardı: Codex ve diğer araçlar)"
    echo "  gemini      GEMINI.md yönlendirmesi + .gemini/agents/olaf-*.md (Gemini CLI alt ajanları, ajan başına model)"
    echo "  copilot     .github/copilot-instructions.md + .github/agents/olaf-*.agent.md (VS Code ve Copilot CLI, ajan başına model)"
    echo "  cursor      .cursor/agents/olaf-*.md (Cursor alt ajanları, ajan başına model) + AGENTS.md"
    echo "  codex       .codex/agents/olaf-*.toml (Codex alt ajanları, ajan başına model) + AGENTS.md"
    echo "  vscode      .vscode/tasks.json içinde 'olaf-init' görevi"
    echo ""
    echo "--profile (yalnızca gereken ajanları kur; @pm her zaman kurulur):"
    echo "  full (varsayılan), web, mobile, backend, game, minimal  — tanımlar: core/profiles.conf"
    echo "--agents pm,backend,qa   Ajanları tek tek seç (profil yerine)"
    echo "--add legal,reporter     Mevcut seçime ajan ekle"
    echo "--remove realtime        Mevcut seçimden ajan çıkar (öğrenilmiş hafızası silinmez)"
    echo ""
    echo ""
    echo "Model seçimi (.olaf/config içine kaydedilir, sonraki güncellemelerde korunur):"
    echo "--models                 Etkileşimli seçici: önce orkestratör (@pm), sonra diğer ajanlar, istersen tek tek"
    echo "--model orchestrator=opus,default=sonnet,docs=haiku"
    echo "                         orchestrator (= pm): /pm ve @pm; default: diğer tüm ajanlar; <ajan>: yalnızca o ajan"
    echo "                         Değer: small | medium | large | inherit | auto | gerçek model adı (ör. claude-opus-5-5, gemini-3-pro-preview)"
    echo "                         auto (önerilen): işe göre katman; review'da çok hata çıkaran model atlanır (olaf-model)"
    echo "                         Boş değer ayarı siler (ör. --model default=)"
    echo ""
    echo "Teknoloji (.olaf/config içine kaydedilir):"
    echo "--stack auto             Projedeki teknolojileri otomatik bul (varsayılan; her güncellemede yeniden bakar)"
    echo "--stack python,vue       Teknolojileri kendin seç; yalnızca bu paketlerin kuralları kurulur"
    echo "--stack none             Teknoloji paketi kurma (ajanlar genel kurallarla çalışır)"
    echo "                         Paketler: dotnet java node python go php ruby rust react angular vue svelte"
    echo "                                   flutter react-native android ios (listede olmayan ad da yazılabilir)"
    echo "                         Yeni projede öneri için sohbette: /stack"
}
while [ $# -gt 0 ]; do
    case "$1" in
        --ide) IDE_ARG="${2:-}"; shift 2 ;;
        --ide=*) IDE_ARG="${1#--ide=}"; shift ;;
        --profile) PROFILE_ARG="${2:-}"; shift 2 ;;
        --profile=*) PROFILE_ARG="${1#--profile=}"; shift ;;
        --agents) AGENTS_ARG="${2:-}"; shift 2 ;;
        --agents=*) AGENTS_ARG="${1#--agents=}"; shift ;;
        --add) ADD_ARG="${2:-}"; shift 2 ;;
        --add=*) ADD_ARG="${1#--add=}"; shift ;;
        --remove) REMOVE_ARG="${2:-}"; shift 2 ;;
        --remove=*) REMOVE_ARG="${1#--remove=}"; shift ;;
        --model) MODEL_ARG="${MODEL_ARG:+$MODEL_ARG,}${2:-}"; shift 2 ;;
        --model=*) MODEL_ARG="${MODEL_ARG:+$MODEL_ARG,}${1#--model=}"; shift ;;
        --models) MODELS_INTERACTIVE=true; shift ;;
        --stack) STACK_ARG="${2:-}"; shift 2 ;;
        --stack=*) STACK_ARG="${1#--stack=}"; shift ;;
        -h|--help) print_help; exit 0 ;;
        *) echo "Bilinmeyen argüman: $1 (yardım için --help)"; exit 1 ;;
    esac
done
if [ -n "$PROFILE_ARG" ] && [ -n "$AGENTS_ARG" ]; then
    echo "HATA: --profile ve --agents birlikte kullanılamaz."; exit 1
fi

# Renk Tanımları
COLOR_RESET="\033[0m"
COLOR_BOLD="\033[1m"
COLOR_CYAN="\033[36m"
COLOR_GREEN="\033[32m"
COLOR_YELLOW="\033[33m"
COLOR_BLUE="\033[34m"
COLOR_MAGENTA="\033[35m"
COLOR_RED="\033[31m"

# Başlık Banner'ı
echo -e "${COLOR_CYAN}${COLOR_BOLD}"
echo "=========================================================================="
echo "    🚀 AI OLAF TEAM - OTONOM YAZILIM TAKIMI ENTEGRASYON MOTORU          "
echo "=========================================================================="
echo -e "${COLOR_RESET}"

# 1. AI OLAF TEAM MERKEZİ REPO DİZİNİNİ TESPİT ET
OLAF_CENTRAL_DIR=""

if [ -n "$AI_OLAF_TEAM_DIR" ] && [ -d "$AI_OLAF_TEAM_DIR/base-agents" ]; then
    OLAF_CENTRAL_DIR="$AI_OLAF_TEAM_DIR"
elif [ -d "$HOME/ai-olaf-team/base-agents" ]; then
    OLAF_CENTRAL_DIR="$HOME/ai-olaf-team"
else
    # Betiğin kendi bulunduğu klasör üzerinden üst dizini kontrol et
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    if [ -d "$SCRIPT_DIR/../base-agents" ]; then
        OLAF_CENTRAL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
    fi
fi

if [ -z "$OLAF_CENTRAL_DIR" ] || [ ! -d "$OLAF_CENTRAL_DIR/base-agents" ]; then
    echo -e "${COLOR_RED}❌ HATA: AI Olaf Team merkezi repo dizini bulunamadı!${COLOR_RESET}"
    echo -e "Lütfen repo dizinini şu şekilde belirtin: export AI_OLAF_TEAM_DIR=/path/to/ai-olaf-team"
    exit 1
fi

echo -e "${COLOR_GREEN}✓ Merkezi Ekip Dizini:${COLOR_RESET} $OLAF_CENTRAL_DIR"

TARGET_DIR="$(pwd)"
PROJECT_NAME="$(basename "$TARGET_DIR")"
echo -e "${COLOR_GREEN}✓ Hedef Proje Dizini:${COLOR_RESET}  $TARGET_DIR"
echo -e "${COLOR_GREEN}✓ Hedef Proje Adı:${COLOR_RESET}     $PROJECT_NAME"

# Git deposu ve commit edilmemiş dosya kontrolü
if [ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" = "true" ]; then
    UNCOMMITTED=$(git status --porcelain 2>/dev/null || true)
    if [ -n "$UNCOMMITTED" ]; then
        echo -e "\n${COLOR_BOLD}${COLOR_YELLOW}⚠️  UYARI: Projenizde henüz commit edilmemiş değişiklikler var!${COLOR_RESET}"
        echo -e "${COLOR_YELLOW}   Olaf entegrasyonu öncesinde mevcut işlerinizi commit etmeniz veya stash yapmanız önerilir:${COLOR_RESET}"
        echo "$UNCOMMITTED" | head -n 5 | while read -r line; do
            echo "     $line"
        done
        TOTAL_DIRTY=$(echo "$UNCOMMITTED" | wc -l)
        if [ "$TOTAL_DIRTY" -gt 5 ]; then
            echo "     ... ve diğer dosyalar ($TOTAL_DIRTY dosya)"
        fi
        echo -e "${COLOR_YELLOW}   (Entegrasyon devam ediyor, ancak Olaf dosyaları ile kendi değişikliklerinizi ayırmaya dikkat edin)${COLOR_RESET}\n"
    else
        echo -e "${COLOR_GREEN}✓ Git Durumu:${COLOR_RESET} Temiz çalışma alanı (Tüm mevcut kodlar commit edilmiş)"
    fi
fi

# 2. .olaf DİZİN YAPISINI OLUŞTUR
IS_UPDATE=false
if [ -d "$TARGET_DIR/.olaf" ]; then
    IS_UPDATE=true
    echo -e "\n${COLOR_CYAN}${COLOR_BOLD}🔄 MEVCUT PROJE TESPİT EDİLDİ: AI Olaf Team Güncelleme Modunda...${COLOR_RESET}"
    echo -e "   ✓ Seçili ajanların DNA'ları güncelleniyor (.olaf/custom/ ve elle değişiklik yedekleri korunur)."
    echo -e "   ✓ Kurallar (.olaf/OLAF.md), iş akışları (.olaf/workflows) ve IDE köprüleri senkronize ediliyor."
    echo -e "   ✓ Projeye özel öğrenilmiş hafıza (.olaf/learned-skills/) korunuyor."
else
    echo -e "\n${COLOR_BLUE}📂 .olaf Hafıza ve Yetenek Dizinleri Oluşturuluyor...${COLOR_RESET}"
fi
mkdir -p "$TARGET_DIR/.olaf/base-agents"
mkdir -p "$TARGET_DIR/.olaf/learned-skills"
mkdir -p "$TARGET_DIR/.olaf/memory"
mkdir -p "$TARGET_DIR/.olaf/contexts"
mkdir -p "$TARGET_DIR/.olaf/outputs"
mkdir -p "$TARGET_DIR/.olaf/templates"

# 2a. SÜRÜM, AJAN KATALOĞU VE KAYITLI AYARLAR
OLAF_VERSION="$(tr -d '[:space:]' < "$OLAF_CENTRAL_DIR/VERSION" 2>/dev/null || true)"
[ -n "$OLAF_VERSION" ] || OLAF_VERSION="0.0.0"
OLAF_COMMIT="$(git -C "$OLAF_CENTRAL_DIR" rev-parse --short HEAD 2>/dev/null || echo "-")"
CATALOG_FILE="$OLAF_CENTRAL_DIR/core/agents.tsv"
PROFILES_FILE="$OLAF_CENTRAL_DIR/core/profiles.conf"
MODELS_FILE="$OLAF_CENTRAL_DIR/core/models.conf"
CONFIG_FILE="$TARGET_DIR/.olaf/config"
OLAF_DIR="$TARGET_DIR/.olaf"

# Katalog: anahtar, no, model, rol, açıklama (bash 3.2 uyumlu: paralel diziler)
CAT_KEYS=(); CAT_NUMS=(); CAT_TIERS=(); CAT_ROLES=(); CAT_DESCS=()
while IFS=$'\t' read -r k n t r d || [ -n "$k" ]; do
    case "$k" in ''|'#'*) continue ;; esac
    CAT_KEYS+=("$k"); CAT_NUMS+=("$n"); CAT_TIERS+=("$t"); CAT_ROLES+=("$r"); CAT_DESCS+=("$d")
done < "$CATALOG_FILE"

cat_index() {
    local i
    for i in "${!CAT_KEYS[@]}"; do
        [ "${CAT_KEYS[$i]}" = "$1" ] && { echo "$i"; return 0; }
    done
    return 1
}

config_get() {
    [ -f "$CONFIG_FILE" ] || return 0
    sed -n "s/^$1=//p" "$CONFIG_FILE" | head -n 1
}

# Anahtarı günceller; dosyadaki diğer satırlar (model.* gibi kullanıcı ayarları) korunur
config_set() {
    local key="$1" val="$2"
    if [ -f "$CONFIG_FILE" ]; then
        grep -v "^$key=" "$CONFIG_FILE" > "$CONFIG_FILE.olaf-tmp" || true
        mv "$CONFIG_FILE.olaf-tmp" "$CONFIG_FILE"
    fi
    printf '%s=%s\n' "$key" "$val" >> "$CONFIG_FILE"
}

config_unset() {
    [ -f "$CONFIG_FILE" ] || return 0
    grep -v "^$1=" "$CONFIG_FILE" > "$CONFIG_FILE.olaf-tmp" || true
    mv "$CONFIG_FILE.olaf-tmp" "$CONFIG_FILE"
}

# Ajan seçimi: --agents > --profile > kayıtlı seçim > full; ardından --add / --remove
in_list() { case ",$2," in *",$1,"*) return 0 ;; esac; return 1; }
SELECTED_PROFILE=""
RAW_AGENTS=""
if [ -n "$AGENTS_ARG" ]; then
    SELECTED_PROFILE="custom"; RAW_AGENTS="$AGENTS_ARG"
elif [ -n "$PROFILE_ARG" ]; then
    RAW_AGENTS="$(sed -n "s/^$PROFILE_ARG=//p" "$PROFILES_FILE" | head -n 1)"
    if [ -z "$RAW_AGENTS" ]; then
        echo -e "${COLOR_RED}❌ HATA: Bilinmeyen profil: $PROFILE_ARG${COLOR_RESET}"
        echo "   Mevcut profiller: $(grep -v '^#' "$PROFILES_FILE" | cut -d= -f1 | tr '\n' ' ')"
        exit 1
    fi
    SELECTED_PROFILE="$PROFILE_ARG"
elif [ -n "$(config_get agents)" ]; then
    SELECTED_PROFILE="$(config_get profile)"; RAW_AGENTS="$(config_get agents)"
else
    SELECTED_PROFILE="full"; RAW_AGENTS="*"
fi
[ "$RAW_AGENTS" = "*" ] && RAW_AGENTS="$(IFS=,; echo "${CAT_KEYS[*]}")"
RAW_AGENTS="$(echo "$RAW_AGENTS" | tr -d '@ ')"
[ -n "$ADD_ARG" ] && RAW_AGENTS="$RAW_AGENTS,$(echo "$ADD_ARG" | tr -d '@ ')"
REMOVE_LIST="$(echo "$REMOVE_ARG" | tr -d '@ ')"
for a in $(echo "$RAW_AGENTS,$REMOVE_LIST" | tr ',' ' '); do
    if ! cat_index "$a" >/dev/null; then
        echo -e "${COLOR_YELLOW}⚠️  Bilinmeyen ajan yok sayıldı: $a${COLOR_RESET}"
    fi
done
if in_list pm "$REMOVE_LIST"; then
    echo -e "${COLOR_YELLOW}⚠️  @pm orkestra şefidir, kaldırılamaz.${COLOR_RESET}"
fi
# Katalog sırasıyla nihai liste
SELECTED_AGENTS=()
for k in "${CAT_KEYS[@]}"; do
    if [ "$k" = "pm" ] || { in_list "$k" "$RAW_AGENTS" && ! in_list "$k" "$REMOVE_LIST"; }; then
        SELECTED_AGENTS+=("$k")
    fi
done
SELECTED_CSV="$(IFS=,; echo "${SELECTED_AGENTS[*]}")"
if [ -n "$ADD_ARG$REMOVE_ARG" ] && [ "$SELECTED_PROFILE" != "custom" ]; then
    # Profilden sapıldıysa artık özel seçimdir
    PROFILE_LIST="$(sed -n "s/^$SELECTED_PROFILE=//p" "$PROFILES_FILE" | head -n 1)"
    [ "$PROFILE_LIST" = "*" ] && PROFILE_LIST="$(IFS=,; echo "${CAT_KEYS[*]}")"
    [ "$PROFILE_LIST" = "$SELECTED_CSV" ] || SELECTED_PROFILE="custom"
fi
is_selected() { in_list "$1" "$SELECTED_CSV"; }

# 2a-2. MODEL SEÇİMİ
# Öncelik: @pm → model.pm > model.orchestrator > katalog; diğerleri → model.<ajan> > model.default > katalog
# Değer: small | medium | large | inherit | auto | gerçek model adı. Araca göre çeviri: core/models.conf
# auto (ya da ayar yok): katalog katmanı; review geçmişi kötüyse bir üst katman (scripts/olaf-model.sh)
AUTO_TIERS=""   # satır: araç:ajan<TAB>katman
if [ -f "$OLAF_DIR/memory/model-log.tsv" ]; then
    for tool in claude gemini cursor copilot codex; do
        AUTO_TIERS="$AUTO_TIERS$(bash "$OLAF_CENTRAL_DIR/scripts/olaf-model.sh" tiers --ide "$tool" --root "$TARGET_DIR" --catalog "$CATALOG_FILE" | sed "s/^/$tool:/" || true)"$'\n'
    done
fi
agent_tier() {   # agent_tier <ajan> [araç]  (araç verilmezse geçmiş katılmaz: temel katman ya da elle seçilen model)
    local i v tool="${2:-}"
    if [ "$1" = "pm" ]; then
        v="$(config_get model.pm)"; [ -n "$v" ] || v="$(config_get model.orchestrator)"
    else
        v="$(config_get "model.$1")"; [ -n "$v" ] || v="$(config_get model.default)"
    fi
    if [ -n "$v" ] && [ "$v" != auto ]; then echo "$v"; return; fi
    if [ -n "$tool" ]; then
        v="$(printf '%s' "$AUTO_TIERS" | sed -n "s/^$tool:$1	//p")"
        if [ -n "$v" ]; then echo "$v"; return; fi
    fi
    i="$(cat_index "$1")" && echo "${CAT_TIERS[$i]}"
}

valid_model_value() {
    case "$1" in
        *[!A-Za-z0-9._:/@\[\]-]*) return 1 ;;
    esac
    return 0
}

# orchestrator|pm → model.orchestrator, default → model.default, <ajan> → model.<ajan>; boş değer siler
set_model() {
    local key="$1" val="$2"
    case "$key" in
        orchestrator|orkestrator|pm) key="orchestrator"; config_unset model.pm ;;
        default|others|diger) key="default" ;;
        *)
            if ! cat_index "$key" >/dev/null; then
                echo -e "${COLOR_YELLOW}⚠️  Bilinmeyen ajan, model ayarı yok sayıldı: $key${COLOR_RESET}"
                return 0
            fi ;;
    esac
    if ! valid_model_value "$val"; then
        echo -e "${COLOR_YELLOW}⚠️  Geçersiz model adı yok sayıldı: $val${COLOR_RESET}"
        return 0
    fi
    if [ -z "$val" ]; then config_unset "model.$key"; else config_set "model.$key" "$val"; fi
}

if [ -n "$MODEL_ARG" ]; then
    OLD_IFS="$IFS"; IFS=','
    for pair in $MODEL_ARG; do
        IFS="$OLD_IFS"
        pair="$(echo "$pair" | tr -d ' @')"
        [ -n "$pair" ] || continue
        case "$pair" in
            *=*) set_model "${pair%%=*}" "${pair#*=}" ;;
            *) echo -e "${COLOR_YELLOW}⚠️  --model biçimi ajan=model olmalı, yok sayıldı: $pair${COLOR_RESET}" ;;
        esac
    done
    IFS="$OLD_IFS"
fi

# Etkileşimli seçici (--models). Girdi stdin'den okunur; tek komutlu kurulum /dev/tty bağlar.
ASKED_MODEL=""
ask_model() {   # ask_model <soru> <şu anki> <boş=öneriye dön izni: yes|no>
    local label="$1" cur="$2" reset="$3" ans=""
    echo -e "${COLOR_BOLD}$label${COLOR_RESET} (şu an: ${COLOR_CYAN}$cur${COLOR_RESET})"
    echo "   1) large   en güçlü   (Claude: opus,   Gemini: pro)"
    echo "   2) medium  dengeli    (Claude: sonnet, Gemini: flash)"
    echo "   3) small   hızlı/ucuz (Claude: haiku,  Gemini: flash-lite)"
    echo "   4) inherit IDE'de seçili ana model"
    [ "$reset" = yes ] && echo "   0) otomatik (önerilen: ajanın katmanı + hata geçmişi)"
    echo "   ya da model adını yazın (ör. claude-opus-5-5, sonnet, gemini-3-pro-preview); Enter = değiştirme"
    while :; do
        printf '   > '
        IFS= read -r ans || ans=""
        ans="$(echo "$ans" | tr -d ' ')"
        case "$ans" in
            '') ASKED_MODEL="-"; return 0 ;;
            1) ASKED_MODEL="large" ;;
            2) ASKED_MODEL="medium" ;;
            3) ASKED_MODEL="small" ;;
            4) ASKED_MODEL="inherit" ;;
            0) if [ "$reset" = yes ]; then ASKED_MODEL=""; else echo "   Geçersiz seçim."; continue; fi ;;
            *) if valid_model_value "$ans"; then ASKED_MODEL="$ans"; else echo "   Geçersiz model adı."; continue; fi ;;
        esac
        return 0
    done
}

if $MODELS_INTERACTIVE; then
    echo -e "\n${COLOR_MAGENTA}${COLOR_BOLD}🧠 MODEL SEÇİMİ${COLOR_RESET}"
    ask_model "Orkestratör (@pm, /pm) modeli" "$(agent_tier pm)" no
    [ "$ASKED_MODEL" = "-" ] || set_model orchestrator "$ASKED_MODEL"
    CUR_DEFAULT="$(config_get model.default)"
    ask_model "Diğer tüm ajanların modeli" "${CUR_DEFAULT:-otomatik}" yes
    [ "$ASKED_MODEL" = "-" ] || set_model default "$ASKED_MODEL"
    printf "Ajanları tek tek ayarlamak ister misiniz? [e/H] "
    IFS= read -r ans || ans=""
    case "$ans" in
        e|E|y|Y|evet|yes)
            echo "   Her ajan için: Enter = değiştirme, 1-4 veya model adı, '-' = genel ayara dön"
            for key in "${SELECTED_AGENTS[@]}"; do
                [ "$key" = "pm" ] && continue
                printf '   @%-9s [%s] > ' "$key" "$(agent_tier "$key")"
                IFS= read -r ans || ans=""
                ans="$(echo "$ans" | tr -d ' ')"
                case "$ans" in
                    '') ;;
                    -) set_model "$key" "" ;;
                    1) set_model "$key" large ;;
                    2) set_model "$key" medium ;;
                    3) set_model "$key" small ;;
                    4) set_model "$key" inherit ;;
                    *) set_model "$key" "$ans" ;;
                esac
            done ;;
    esac
    echo -e "${COLOR_GREEN}✓ Model seçimleri .olaf/config dosyasına kaydedildi.${COLOR_RESET}"
fi

# Model değerini bir aracın anlayacağı ada çevirir. Katman → core/models.conf;
# başka bir model ailesine ait ad (ör. Claude için gemini-*) → inherit (aracın ana modeli)
model_family() {
    case "$(echo "$1" | tr '[:upper:]' '[:lower:]')" in
        haiku*|sonnet*|opus*|fable*|best|*claude*|*anthropic*) echo claude ;;
        gemini*|gemma*|pro|flash|flash-lite|auto|auto-*) echo gemini ;;
        gpt*|o[0-9]*|codex*|chatgpt*) echo openai ;;
        *) echo other ;;
    esac
}
# Sonuç IDE_MODEL değişkenine yazılır (uyarıların tekrarlanmaması için alt kabukta çağırmayın)
FOREIGN_WARNED=""
IDE_MODEL=""
ide_model() {   # ide_model <araç> <değer>
    local ide="$1" v="$2" m="" fam ok=false
    case "$v" in ''|inherit) IDE_MODEL="inherit"; return 0 ;; esac
    # Katman ya da kısa ad: .olaf/config tier.<araç>.<katman> > core/models.conf
    case "$v" in small|medium|large) m="$(config_get "tier\.$ide\.$v")" ;; esac
    case "$v" in
        *[!a-z-]*) ;;
        *) [ -n "$m" ] || m="$(sed -n "s/^$ide\.$v=//p" "$MODELS_FILE" 2>/dev/null | head -n 1)" ;;
    esac
    if [ -n "$m" ]; then IDE_MODEL="$m"; return 0; fi
    case "$v" in small|medium|large) IDE_MODEL="inherit"; return 0 ;; esac
    fam="$(model_family "$v")"
    case "$ide" in
        cursor|copilot)   # birden çok sağlayıcı; yalnızca başka aracın kısa adları geçersizdir
            case "$v" in haiku|sonnet|opus|fable|best|pro|flash|flash-lite) ;; *) ok=true ;; esac ;;
        codex) case "$fam" in openai|other) ok=true ;; esac ;;
        *) case "$fam" in other|"$ide") ok=true ;; esac ;;
    esac
    if $ok; then
        # Aynı Claude modeli Copilot'ta noktalı, Cursor'da tireli yazılır (claude-opus-5.5 / claude-opus-5-5)
        case "$ide" in
            copilot) v="$(printf '%s' "$v" | sed -E 's/^(claude-[a-z]+-[0-9]+)-([0-9]{1,2})$/\1.\2/')" ;;
            cursor) v="$(printf '%s' "$v" | sed -E 's/^(claude-[a-z]+-[0-9]+)\.([0-9]{1,2})$/\1-\2/')" ;;
        esac
        IDE_MODEL="$v"; return 0
    fi
    case " $FOREIGN_WARNED " in
        *" $ide:$v "*) ;;
        *) FOREIGN_WARNED="$FOREIGN_WARNED $ide:$v"
           echo -e "${COLOR_YELLOW}   ⚠️  '$v' bir $ide modeli değil; $ide tarafında ana model (inherit) kullanılacak.${COLOR_RESET}" ;;
    esac
    IDE_MODEL="inherit"
}

# 2b. ELLE DEĞİŞTİRİLMİŞ DOSYALARIN YEDEĞİ (önceki kurulumun özetine göre)
hash_file() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d' ' -f1
    else
        shasum -a 256 "$1" | cut -d' ' -f1
    fi
}
MANIFEST_FILE="$OLAF_DIR/manifest.sha256"
BACKUP_STAMP="$(date '+%Y%m%d-%H%M%S')"
BACKUP_DIR="$OLAF_DIR/custom/backup/$BACKUP_STAMP"
BACKED_UP=0
if [ -f "$MANIFEST_FILE" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
        h="${line%%  *}"; rel="${line#*  }"
        [ -n "$rel" ] && [ "$h" != "$line" ] || continue
        f="$OLAF_DIR/$rel"
        if [ -f "$f" ] && [ "$(hash_file "$f")" != "$h" ]; then
            mkdir -p "$(dirname "$BACKUP_DIR/$rel")"
            cp -f "$f" "$BACKUP_DIR/$rel"
            BACKED_UP=$((BACKED_UP + 1))
        fi
    done < "$MANIFEST_FILE"
fi
if [ "$BACKED_UP" -gt 0 ]; then
    echo -e "${COLOR_YELLOW}⚠️  Elle değiştirilmiş $BACKED_UP Olaf dosyası güncellemeden önce yedeklendi: .olaf/custom/backup/$BACKUP_STAMP/${COLOR_RESET}"
    echo -e "${COLOR_YELLOW}   Kalıcı ekler için .olaf/custom/<ajan>.md kullanın; o klasöre güncelleme dokunmaz.${COLOR_RESET}"
fi
mkdir -p "$OLAF_DIR/custom"

# Şablonları kopyala
if [ -d "$OLAF_CENTRAL_DIR/templates" ]; then
    cp -r "$OLAF_CENTRAL_DIR/templates/"*.md "$TARGET_DIR/.olaf/templates/" 2>/dev/null || true
fi

# Seçilen ajanların DNA dosyalarını kopyala (train/ ve ref/ ekleri dahil); seçilmeyenleri kaldır
for i in "${!CAT_KEYS[@]}"; do
    k="${CAT_KEYS[$i]}"; n="${CAT_NUMS[$i]}"
    for src in "$OLAF_CENTRAL_DIR/base-agents/$n-$k-agent.md" \
               "$OLAF_CENTRAL_DIR/base-agents/train/$n-$k-agent.md" \
               "$OLAF_CENTRAL_DIR/base-agents/ref/$n-"*.md; do
        [ -f "$src" ] || continue
        rel="${src#"$OLAF_CENTRAL_DIR/"}"
        dst="$OLAF_DIR/$rel"
        if is_selected "$k"; then
            mkdir -p "$(dirname "$dst")"
            cp -f "$src" "$dst"
        else
            rm -f -- "$dst"
        fi
    done
done
for d in train ref; do
    rmdir "$OLAF_DIR/base-agents/$d" 2>/dev/null || true
done

# 3. SEÇİLEN AJANLAR İÇİN LEARNED-SKILLS DOSYALARINI BAŞLAT (mevcut hafıza korunur)
TEMPLATE_SKILL="$OLAF_CENTRAL_DIR/templates/learned-skill-template.md"
CURRENT_DATE="$(date '+%Y-%m-%d %H:%M:%S')"

for key in "${SELECTED_AGENTS[@]}"; do
    i="$(cat_index "$key")"; role="${CAT_ROLES[$i]}"; tag="@$key"
    SKILL_FILE="$TARGET_DIR/.olaf/learned-skills/${key}-skills.md"
    
    if [ ! -f "$SKILL_FILE" ]; then
        if [ -f "$TEMPLATE_SKILL" ]; then
            KEY_UPPER=$(echo "$key" | tr '[:lower:]' '[:upper:]')
            sed -e "s|{{AGENT_NAME}}|${KEY_UPPER} AGENT|g" \
                -e "s|{{AGENT_ROLE}}|$role|g" \
                -e "s|{{AGENT_TAG}}|$tag|g" \
                -e "s|{{LAST_UPDATED}}|$CURRENT_DATE|g" \
                -e "s|{{TRAINING_STATUS}}|EĞİTİM BEKLİYOR|g" \
                "$TEMPLATE_SKILL" > "$SKILL_FILE"
        fi
    fi
done

# 4. ACTIVE SPRINT VE PROJECT BRAIN DOSYALARINI BAŞLAT
if [ ! -f "$TARGET_DIR/.olaf/memory/active-sprint.md" ]; then
    TEMPLATE_SPRINT="$OLAF_CENTRAL_DIR/templates/active-sprint-template.md"
    if [ -f "$TEMPLATE_SPRINT" ]; then
        sed -e "s|{{SPRINT_TITLE}}|Sprint 01 - Proje Kurulumu ve Başlangıç|g" \
            -e "s|{{SPRINT_START_DATE}}|$CURRENT_DATE|g" \
            -e "s|{{SPRINT_GOAL}}|Projenin analizi, mimari temelleri ve ilk sürüm hedefleri|g" \
            "$TEMPLATE_SPRINT" > "$TARGET_DIR/.olaf/memory/active-sprint.md"
    fi
fi

# 5. PROJE TÜRÜNÜ TESPİT ET (BROWNFIELD / GREENFIELD)
echo -e "\n${COLOR_BLUE}🔍 Proje Röntgeni Çekiliyor ve Kod Taraması Yapılıyor...${COLOR_RESET}"

SRC_COUNT=$(find . -maxdepth 10 -type f \( \
    -name "*.cs" -o -name "*.java" -o -name "*.kt" -o -name "*.kts" -o \
    -name "*.dart" -o -name "*.swift" -o -name "*.ts" -o -name "*.tsx" -o \
    -name "*.js" -o -name "*.jsx" -o -name "*.py" -o -name "*.go" -o \
    -name "*.rs" -o -name "*.php" -o -name "*.cpp" -o -name "*.c" -o \
    -name "*.vue" -o -name "*.svelte" -o -name "package.json" -o \
    -name "pom.xml" -o -name "*.csproj" -o -name "*.sln" -o \
    -name "build.gradle" -o -name "build.gradle.kts" -o -name "AndroidManifest.xml" -o \
    -name "pubspec.yaml" -o -name "Cargo.toml" -o -name "go.mod" -o -name "requirements.txt" -o \
    -name "*.gd" -o -name "project.godot" -o -name "*.uproject" \
\) ! -path "*/.olaf/*" ! -path "*/.git/*" ! -path "*/.claude/*" ! -path "*/.cursor/*" ! -path "*/.agents/*" ! -path "*/.gemini/*" ! -path "*/.godot/*" ! -path "*/node_modules/*" ! -path "*/bin/*" ! -path "*/obj/*" ! -path "*/build/*" ! -path "*/.gradle/*" 2>/dev/null | wc -l)

IS_BROWNFIELD=false
if [ "$SRC_COUNT" -gt 0 ]; then
    IS_BROWNFIELD=true
fi

# 6. RÖNTGEN ANALİZİ VE PROJECT BRAIN DOLDURMA
DETECTED_STACK=""
DETECTED_FILES=""

if [ "$IS_BROWNFIELD" = true ]; then
    PROJECT_TYPE="BROWNFIELD (Mevcut Kod Tabanı)"
    TRAINING_STATUS="EĞİTİM GEREKLİ (/olaf-train çalıştırılmalı)"
    echo -e "${COLOR_YELLOW}⚡ Proje Türü:${COLOR_RESET} $PROJECT_TYPE ($SRC_COUNT kaynak dosya/paket tespit edildi)"
    
    # Bayrak dosyasını oluştur
    echo "Bu projede mevcut kaynak kodlar tespit edildi. Lütfen /olaf-train komutunu çalıştırarak ajanları eğitin." > "$TARGET_DIR/.olaf/memory/TRAINING_REQUIRED.flag"
    
    # Derin Röntgen Bilgilerini Topla
    echo -e "${COLOR_BLUE}📋 Paket ve Teknoloji Analizi Yapılıyor...${COLOR_RESET}"
    
    # Android (Kotlin / Java / Gradle)
    if [ -d "android" ] || [ -f "app/build.gradle" ] || [ -f "android/app/build.gradle" ] || find . -maxdepth 5 -name "AndroidManifest.xml" 2>/dev/null | grep -q .; then
        if find . -maxdepth 8 -name "*.kt" 2>/dev/null | grep -q .; then
            DETECTED_STACK+="- Mobil: Android Projesi tespit edildi (Kotlin (Android Native))."$'\n'
        else
            DETECTED_STACK+="- Mobil: Android Projesi tespit edildi (Java (Android Native))."$'\n'
        fi
        DETECTED_STACK+="  * Gradle derleme altyapısı ve Android manifest mevcut."$'\n'
    fi

    # Flutter
    if [ -f "pubspec.yaml" ]; then
        DETECTED_STACK+="- Mobil/Cross-Platform: Flutter projesi tespit edildi (pubspec.yaml)."$'\n'
    fi

    # iOS
    if [ -f "Podfile" ] || ls *.xcodeproj 1> /dev/null 2>&1; then
        DETECTED_STACK+="- Mobil: iOS Projesi tespit edildi (Xcode / CocoaPods)."$'\n'
    fi

    # .NET / C#
    if ls *.sln 1> /dev/null 2>&1 || ls *.csproj 1> /dev/null 2>&1 || find . -maxdepth 4 -name "*.csproj" 2>/dev/null | grep -q .; then
        DETECTED_STACK+="- Backend: .NET / C# tespit edildi."$'\n'
        CSPROJ_FILES=$(find . -maxdepth 4 -name "*.csproj" 2>/dev/null | head -n 5)
        for csproj in $CSPROJ_FILES; do
            DETECTED_STACK+="  * Proje: $csproj"$'\n'
        done
    fi
    
    # Node / Web / Mobil
    if [ -f "package.json" ]; then
        DETECTED_STACK+="- JavaScript/TypeScript Ekosistemi tespit edildi (package.json)."$'\n'
        if grep -q "react-native" package.json 2>/dev/null || grep -q "expo" package.json 2>/dev/null; then
            DETECTED_STACK+="  * Mobil: React Native / Expo tespit edildi."$'\n'
        fi
        if grep -q "react" package.json 2>/dev/null; then
            DETECTED_STACK+="  * Web: React tespit edildi."$'\n'
        elif grep -q "@angular" package.json 2>/dev/null; then
            DETECTED_STACK+="  * Web: Angular tespit edildi."$'\n'
        elif grep -q "vue" package.json 2>/dev/null; then
            DETECTED_STACK+="  * Web: Vue.js tespit edildi."$'\n'
        fi
    fi
    
    # Java
    if [ -f "pom.xml" ] || [ -f "build.gradle" ] || [ -f "build.gradle.kts" ]; then
        DETECTED_STACK+="- Java Ekosistemi tespit edildi (Maven/Gradle)."$'\n'
    fi
    
    # Python
    if [ -f "requirements.txt" ] || [ -f "pyproject.toml" ]; then
        DETECTED_STACK+="- Python Ekosistemi tespit edildi."$'\n'
    fi

    # Go
    if [ -f "go.mod" ]; then
        DETECTED_STACK+="- Backend: Go Ekosistemi tespit edildi (go.mod)."$'\n'
    fi

    # Rust
    if [ -f "Cargo.toml" ]; then
        DETECTED_STACK+="- Sistem/Backend: Rust Ekosistemi tespit edildi (Cargo.toml)."$'\n'
    fi

    # PHP
    if [ -f "composer.json" ]; then
        DETECTED_STACK+="- Web/Backend: PHP Ekosistemi tespit edildi (composer.json)."$'\n'
    fi
    
    # Docker
    if [ -f "Dockerfile" ] || [ -f "docker-compose.yml" ]; then
        DETECTED_STACK+="- DevOps: Docker / Docker Compose mevcut."$'\n'
    fi
    
    # GitHub Actions
    if [ -d ".github/workflows" ]; then
        DETECTED_STACK+="- CI/CD: GitHub Actions iş akışları mevcut."$'\n'
    fi

    # Klasör Ağacı Özeti (node_modules, .git hariç)
    TREE_SUMMARY=$(find . -maxdepth 2 -not -path '*/.*' -not -path './node_modules*' -not -path './bin*' -not -path './obj*' | sort | head -n 35)

else
    PROJECT_TYPE="GREENFIELD (Sıfırdan Proje)"
    TRAINING_STATUS="HAZIR (Sıfırdan Mimari Başlatılabilir)"
    echo -e "${COLOR_GREEN}🌱 Proje Türü:${COLOR_RESET} $PROJECT_TYPE (Boş proje dizini)"
    rm -f "$TARGET_DIR/.olaf/memory/TRAINING_REQUIRED.flag"
    DETECTED_STACK="Henüz kod eklenmedi. Sıfırdan mimari kurgusu için @pm hazır bekliyor."
    TREE_SUMMARY="."
fi

# project-brain.md dosyasını şablondan doldur (Yalnızca yeni projede; mevcut mimari hafıza korunur)
if [ ! -f "$TARGET_DIR/.olaf/memory/project-brain.md" ]; then
    TEMPLATE_BRAIN="$OLAF_CENTRAL_DIR/templates/project-brain-template.md"
    if [ -f "$TEMPLATE_BRAIN" ]; then
        sed -e "s|{{PROJECT_NAME}}|$PROJECT_NAME|g" \
            -e "s|{{PROJECT_TYPE}}|$PROJECT_TYPE|g" \
            -e "s|{{CREATED_AT}}|$CURRENT_DATE|g" \
            -e "s|{{LAST_UPDATED}}|$CURRENT_DATE|g" \
            -e "s|{{TRAINING_STATUS}}|$TRAINING_STATUS|g" \
            -e "s|{{PROJECT_GOAL}}|$PROJECT_NAME projesinin hedefleri ve isterleri|g" \
            -e "s|{{TARGET_AUDIENCE}}|Kullanıcılar ve Sistem İstemcileri|g" \
            "$TEMPLATE_BRAIN" > "$TARGET_DIR/.olaf/memory/project-brain.md"
            
        # Tespit edilen bilgileri ekle
        cat << EOF >> "$TARGET_DIR/.olaf/memory/project-brain.md"

---

## KEY: init-scan
### 🔎 OLAF-INIT İLK RÖNTGEN BULGULARI:
$DETECTED_STACK

### 📁 TESPİT EDİLEN KLASÖR AĞACI:
\`\`\`text
$TREE_SUMMARY
\`\`\`
EOF
    fi
else
    echo -e "${COLOR_GREEN}✓ Proje Beyni (project-brain.md) mevcut, mimari hafıza korundu.${COLOR_RESET}"
fi

# 6b. TEKNOLOJİ PAKETLERİ (stacks/): tespit veya --stack ile seçim
# Kimlikler stacks/stacks.tsv içindedir. Her paketin yalnızca ajanlara ait bölümleri
# .olaf/stack/<ajan>.md dosyalarına yazılır; ajan yalnızca kendi dosyasını okur (az token).
STACKS_DIR="$OLAF_CENTRAL_DIR/stacks"
STK_IDS=(); STK_NAMES=()
if [ -f "$STACKS_DIR/stacks.tsv" ]; then
    while IFS=$'\t' read -r sid sarea sname || [ -n "$sid" ]; do
        case "$sid" in ''|'#'*) continue ;; esac
        STK_IDS+=("$sid"); STK_NAMES+=("$sname")
    done < "$STACKS_DIR/stacks.tsv"
fi
stack_name() {
    local i
    for i in "${!STK_IDS[@]}"; do
        [ "${STK_IDS[$i]}" = "$1" ] && { echo "${STK_NAMES[$i]}"; return 0; }
    done
    return 1
}
# Yaygın adları paket kimliğine çevirir (ör. spring → java, nextjs → react)
stack_alias() {
    case "$1" in
        .net|net|csharp|c#|aspnet|asp.net|aspnetcore) echo dotnet ;;
        spring|springboot|spring-boot|jvm) echo java ;;
        nodejs|node.js|express|nestjs|nest|fastify) echo node ;;
        django|fastapi|flask|py) echo python ;;
        golang) echo go ;;
        laravel|symfony) echo php ;;
        rails|ror) echo ruby ;;
        next|nextjs|next.js) echo react ;;
        nuxt|nuxtjs|vuejs|vue.js) echo vue ;;
        sveltekit) echo svelte ;;
        rn|expo|reactnative|react_native) echo react-native ;;
        compose|jetpack-compose) echo android ;;
        swift|swiftui) echo ios ;;
        dart) echo flutter ;;
        *) echo "$1" ;;
    esac
}
# Projenin kök ve 3 alt klasör derinliğindeki manifest dosyalarından teknolojileri bulur
detect_stacks() {
    local files has=" " f
    files="$(find . -maxdepth 4 \( -name node_modules -o -name .git -o -name .olaf -o -name vendor -o -name dist -o -name build \
        -o -name bin -o -name obj -o -name Pods -o -name .venv -o -name venv -o -name .dart_tool -o -name .gradle -o -name target -o -name .godot -o -name Library -o -name .claude \) -prune \
        -o -type f \( -name '*.csproj' -o -name '*.fsproj' -o -name '*.sln' -o -name pom.xml -o -name 'build.gradle' -o -name 'build.gradle.kts' \
        -o -name package.json -o -name pyproject.toml -o -name 'requirements*.txt' -o -name Pipfile -o -name setup.py -o -name manage.py \
        -o -name go.mod -o -name Cargo.toml -o -name composer.json -o -name Gemfile -o -name pubspec.yaml -o -name project.pbxproj -o -name Package.swift \
        -o -name project.godot -o -name '*.uproject' -o -name ProjectVersion.txt \) -print 2>/dev/null)"
    [ -n "$files" ] || return 0
    add() { case "$has" in *" $1 "*) ;; *) has="$has$1 " ;; esac; }
    while IFS= read -r f; do
        case "$f" in
            *.csproj|*.fsproj|*.sln) add dotnet ;;
            */pom.xml) add java ;;
            */build.gradle|*/build.gradle.kts)
                if grep -qE 'springframework|io\.ktor|quarkus|micronaut' "$f" 2>/dev/null; then add java; fi
                if grep -q 'com.android' "$f" 2>/dev/null; then add android-gradle; fi ;;
            */package.json)
                local front=no
                if grep -qE '"(react-native|expo)"' "$f"; then add react-native; front=yes
                elif grep -q '"react"' "$f"; then add react; front=yes; fi
                if grep -q '"@angular/core"' "$f"; then add angular; front=yes; fi
                if grep -qE '"(vue|nuxt)"' "$f"; then add vue; front=yes; fi
                if grep -qE '"(svelte|@sveltejs/kit)"' "$f"; then add svelte; front=yes; fi
                if grep -qE '"(express|fastify|@nestjs/core|koa|hono|@hapi/hapi|next|nuxt|@sveltejs/kit)"' "$f" || [ "$front" = no ]; then add node; fi ;;
            */pyproject.toml|*/requirements*.txt|*/Pipfile|*/setup.py|*/manage.py) add python ;;
            */go.mod) add go ;;
            */Cargo.toml) add rust ;;
            */composer.json) add php ;;
            */Gemfile) add ruby ;;
            */pubspec.yaml) if grep -q 'flutter' "$f" 2>/dev/null; then add flutter; fi ;;
            */project.pbxproj|*/Package.swift) add ios-xcode ;;
            */project.godot) add godot ;;
            *.uproject) add unreal ;;
            */ProjectSettings/ProjectVersion.txt) add unity ;;
        esac
    done <<< "$files"
    # Flutter ve React Native kendi android/ios klasörlerini taşır: yerel sayılmaz
    case "$has" in
        *" flutter "*|*" react-native "*) ;;
        *) case "$has" in *" android-gradle "*) add android ;; esac
           case "$has" in *" ios-xcode "*) add ios ;; esac ;;
    esac
    # Godot/Unity C# projelerindeki .csproj/.sln oyun motorunundur: .NET (ASP.NET) backend kuralları yüklenmez
    case "$has" in *" godot "*|*" unity "*) has="${has/ dotnet / }" ;; esac
    local id out=""
    for id in "${STK_IDS[@]}"; do
        case "$has" in *" $id "*) out="${out:+$out,}$id" ;; esac
    done
    echo "$out"
}
# Virgüllü listeyi temizler: küçük harf, takma adlar, tekrarlar; bilinenler katalog sırasıyla, bilinmeyenler sonda
normalize_stacks() {
    local raw item known="" unknown="" id
    raw="$(echo "$1" | tr '[:upper:]' '[:lower:]' | tr -d ' ')"
    local OLD_IFS="$IFS"; IFS=','
    for item in $raw; do
        IFS="$OLD_IFS"
        [ -n "$item" ] || continue
        case "$item" in
            *[!a-z0-9.+#_-]*) echo -e "${COLOR_YELLOW}⚠️  Geçersiz teknoloji adı yok sayıldı: $item${COLOR_RESET}" >&2; continue ;;
        esac
        item="$(stack_alias "$item")"
        if stack_name "$item" >/dev/null; then
            in_list "$item" "$known" || known="${known:+$known,}$item"
        else
            in_list "$item" "$unknown" || unknown="${unknown:+$unknown,}$item"
        fi
    done
    IFS="$OLD_IFS"
    local out=""
    for id in "${STK_IDS[@]}"; do
        in_list "$id" "$known" && out="${out:+$out,}$id"
    done
    [ -n "$unknown" ] && out="${out:+$out,}$unknown"
    echo "$out"
}

DETECTED_IDS="$(detect_stacks)"
STACK_MODE="$(config_get stack.mode)"
case "$STACK_ARG" in
    '') [ "$STACK_MODE" = manual ] || STACK_MODE=auto ;;
    auto) STACK_MODE=auto ;;
    none) STACK_MODE=manual ;;
    *) STACK_MODE=manual ;;
esac
if [ "$STACK_MODE" = auto ]; then
    STACK_CSV="$DETECTED_IDS"
elif [ "$STACK_ARG" = none ]; then
    STACK_CSV=""
elif [ -n "$STACK_ARG" ]; then
    STACK_CSV="$(normalize_stacks "$STACK_ARG")"
else
    STACK_CSV="$(config_get stack)"
fi
config_set stack "$STACK_CSV"
config_set stack.mode "$STACK_MODE"

# .olaf/stack/<ajan>.md: seçilen paketlerden yalnızca o ajanın bölümleri
rm -rf -- "${OLAF_DIR:?}/stack"
STACK_FILES=()
STACK_NO_PACK=""
if [ -n "$STACK_CSV" ]; then
    for sid in $(echo "$STACK_CSV" | tr ',' ' '); do
        [ -f "$STACKS_DIR/$sid.md" ] || STACK_NO_PACK="${STACK_NO_PACK:+$STACK_NO_PACK, }$sid"
    done
    for key in "${SELECTED_AGENTS[@]}"; do
        body=""
        for sid in $(echo "$STACK_CSV" | tr ',' ' '); do
            [ -f "$STACKS_DIR/$sid.md" ] || continue
            sec="$(awk -v k="## KEY: $key" '
                $0==k {on=1; next}
                on && /^#/ {exit}
                on {lines[++n]=$0}
                END {while (n>0 && lines[n] ~ /^[[:space:]]*$/) n--; s=1; while (s<=n && lines[s] ~ /^[[:space:]]*$/) s++; for (i=s;i<=n;i++) print lines[i]}' "$STACKS_DIR/$sid.md")"
            [ -n "$sec" ] || continue
            body="$body"$'\n'"## $(stack_name "$sid")"$'\n'"$sec"$'\n'
        done
        [ -n "$body" ] || continue
        mkdir -p "$OLAF_DIR/stack"
        printf '# @%s teknoloji kuralları (olaf-init üretir; kalıcı ekler için .olaf/custom/%s.md)\n%s' "$key" "$key" "$body" > "$OLAF_DIR/stack/$key.md"
        STACK_FILES+=("stack/$key.md")
    done
fi
[ -f "$STACKS_DIR/stacks.tsv" ] && cp -f "$STACKS_DIR/stacks.tsv" "$OLAF_DIR/stacks.tsv"
STACK_LABEL="${STACK_CSV//,/, }"
[ -n "$STACK_LABEL" ] || STACK_LABEL="henüz seçilmedi"

# 7. ÇEKİRDEK KURALLAR, İŞ AKIŞLARI VE BETİKLER (.olaf/ İÇİNE)
echo -e "\n${COLOR_BLUE}📦 Kurallar, iş akışları ve betikler .olaf/ klasörüne kopyalanıyor...${COLOR_RESET}"

# Ana protokol (tek kaynak): .olaf/OLAF.md
# {{AGENT_LIST}} satırı yalnızca kurulu ajanlarla doldurulur (her mesajda yüklendiği için kısa tutulur)
AGENT_LINE=""
for key in "${SELECTED_AGENTS[@]}"; do
    i="$(cat_index "$key")"
    AGENT_LINE="${AGENT_LINE:+$AGENT_LINE · }@$key ${CAT_NUMS[$i]}"
done
if [ -f "$OLAF_CENTRAL_DIR/core/OLAF.md" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
        if [ "$line" = "{{AGENT_LIST}}" ]; then
            printf '%s\n' "$AGENT_LINE"
        else
            printf '%s\n' "${line//\{\{STACK\}\}/$STACK_LABEL}"
        fi
    done < "$OLAF_CENTRAL_DIR/core/OLAF.md" > "$OLAF_DIR/OLAF.md"
fi
# Kurulu ajanlar ve etkin model katmanları (ajanlar ve /pm burayı okur)
{
    printf '# Kurulu ajanlar (olaf-init üretir; modeli değiştirmek için: olaf-init --models veya --model <ajan>=<model>)\n'
    printf '# ajan\tno\tmodel\trol\n'
    for key in "${SELECTED_AGENTS[@]}"; do
        i="$(cat_index "$key")"
        printf '%s\t%s\t%s\t%s\n' "$key" "${CAT_NUMS[$i]}" "$(agent_tier "$key")" "${CAT_ROLES[$i]}"
    done
} > "$OLAF_DIR/agents.tsv"
cp -f "$MODELS_FILE" "$OLAF_DIR/models.conf"   # olaf-model katmanı aracın model adına buradan çevirir
# İhtiyaç anında okunan ek kural dosyaları (varsa): .olaf/rules/
if [ -d "$OLAF_CENTRAL_DIR/core/rules" ]; then
    mkdir -p "$TARGET_DIR/.olaf/rules"
    cp -f "$OLAF_CENTRAL_DIR/core/rules/"*.md "$TARGET_DIR/.olaf/rules/" 2>/dev/null || true
fi

# Slash iş akışları: .olaf/workflows/
mkdir -p "$TARGET_DIR/.olaf/workflows"
cp -f "$OLAF_CENTRAL_DIR/workflows/"*.md "$TARGET_DIR/.olaf/workflows/"

# Worktree, hafıza sorgu ve commit koruma betikleri: .olaf/scripts/
mkdir -p "$TARGET_DIR/.olaf/scripts"
for s in olaf-worktree.sh olaf-worktree.ps1 olaf-query-memory.sh olaf-query-memory.ps1 olaf-token-report.sh olaf-token-report.ps1 olaf-status.sh olaf-status.ps1 olaf-doctor.sh olaf-doctor.ps1 olaf-pre-commit-guard.sh \
         olaf-board.sh olaf-board.ps1 olaf-budget.sh olaf-budget.ps1 olaf-knowledge.sh olaf-knowledge.ps1 olaf-stats.sh olaf-stats.ps1 olaf-spec.sh olaf-spec.ps1 olaf-model.sh olaf-model.ps1 olaf-build-hide.sh; do
    if [ -f "$OLAF_CENTRAL_DIR/scripts/$s" ]; then
        cp -f "$OLAF_CENTRAL_DIR/scripts/$s" "$TARGET_DIR/.olaf/scripts/$s"
    fi
done
chmod +x "$TARGET_DIR/.olaf/scripts/"*.sh 2>/dev/null || true

# Ajan kalite testleri (/olaf-eval): .olaf/evals/ (results/ ve work/ korunur; örnek çözümler dağıtılmaz)
if [ -d "$OLAF_CENTRAL_DIR/evals/tasks" ]; then
    rm -rf "$TARGET_DIR/.olaf/evals/tasks" "$TARGET_DIR/.olaf/evals/fixtures" "$TARGET_DIR/.olaf/evals/lib"
    mkdir -p "$TARGET_DIR/.olaf/evals"
    cp -R "$OLAF_CENTRAL_DIR/evals/tasks" "$OLAF_CENTRAL_DIR/evals/fixtures" "$OLAF_CENTRAL_DIR/evals/lib" "$TARGET_DIR/.olaf/evals/"
    rm -rf "$TARGET_DIR/.olaf/evals/tasks/"*/reference "$TARGET_DIR/.olaf/evals/tasks/"*/reference.answer.md
    cp -f "$OLAF_CENTRAL_DIR/evals/olaf-eval.sh" "$OLAF_CENTRAL_DIR/evals/olaf-eval.ps1" "$OLAF_CENTRAL_DIR/evals/README.md" "$TARGET_DIR/.olaf/evals/"
    chmod +x "$TARGET_DIR/.olaf/evals/olaf-eval.sh" 2>/dev/null || true
fi

# .olaf/ klasörü kendi kendini git'ten gizler (projenin .gitignore dosyasına dokunulmaz)
printf '# AI Olaf Team: bu klasörün tamamı yereldir, commit edilmez.\n*\n' > "$TARGET_DIR/.olaf/.gitignore"

# 8. IDE KÖPRÜLERİ (VARSAYILAN: YALNIZCA AGENTS.md)
OLAF_MARK_BEGIN="<!-- >>> AI OLAF TEAM (olaf-init tarafından yönetilir) >>> -->"
OLAF_MARK_END="<!-- <<< AI OLAF TEAM <<< -->"
LEGACY_MARK="AI OLAF TEAM - MERKEZİ ORKESTRASYON"
MANAGED_FILE="$TARGET_DIR/.olaf/managed-paths"
MANAGED_PATHS=()

POINTER_BLOCK="$OLAF_MARK_BEGIN
# AI Olaf Team

Bu projede AI Olaf Team (16 uzman ajan) kuruludur. Tüm kurallar, ajanlar, iş akışları ve hafıza \`.olaf/\` klasöründedir.

- Göreve başlamadan önce \`.olaf/OLAF.md\` dosyasını oku ve oradaki protokole uy.
- \`/pm\`, \`/olaf-train\`, \`/report\` gibi slash komutları \`.olaf/workflows/<komut>.md\` dosyalarındadır; kullanıcı böyle bir komut yazdığında ilgili dosyayı okuyup adımlarını uygula.
- \`.olaf/\` içeriğini ve bu bloğu asla commit etme.
$OLAF_MARK_END"

# Dosyanın git tarafından izlenip izlenmediğini kontrol eder
is_tracked() {
    git -C "$TARGET_DIR" ls-files --error-unmatch -- "$1" >/dev/null 2>&1
}

# Bir dosyadan Olaf işaretli bloğu çıkarır; dosyada başka bir şey kalmazsa siler
strip_olaf_block() {
    local file="$1"
    [ -f "$file" ] || return 0
    if grep -qF "$OLAF_MARK_BEGIN" "$file"; then
        awk -v b="$OLAF_MARK_BEGIN" -v e="$OLAF_MARK_END" '
            $0==b {skip=1; next}
            skip && $0==e {skip=0; next}
            !skip {print}' "$file" > "$file.olaf-tmp"
        # Bloğun önüne eklenen boş satırları da kırp
        awk '{lines[NR]=$0} END {n=NR; while (n>0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i=1;i<=n;i++) print lines[i]}' \
            "$file.olaf-tmp" > "$file"
        rm -f -- "${file:?}.olaf-tmp"
        if ! grep -q '[^[:space:]]' "$file"; then
            rm -f -- "${file:?}"
        fi
    fi
}

# Projenin kendi CLAUDE.md dosyası var mı (Olaf bloğu dışında içerik)?
has_own_claude_md() {
    local f
    for f in "$TARGET_DIR/CLAUDE.md" "$TARGET_DIR/.claude/CLAUDE.md"; do
        [ -f "$f" ] || continue
        if awk -v b="$OLAF_MARK_BEGIN" -v e="$OLAF_MARK_END" '$0==b{skip=1;next} skip&&$0==e{skip=0;next} !skip && /[^[:space:]]/{found=1} END{exit found?0:1}' "$f"; then
            return 0
        fi
    done
    return 1
}

# Bir köprü dosyasına işaretçi bloğunu yazar (kullanıcının kendi içeriği korunur)
write_pointer() {
    local rel="$1"
    local file="$TARGET_DIR/$rel"
    mkdir -p "$(dirname "$file")"
    if [ -f "$file" ] && grep -qF "$LEGACY_MARK" "$file"; then
        # Eski sürümün tam kopyası: tamamen Olaf'a ait, yenisiyle değiştirilir
        rm -f -- "${file:?}"
    fi
    strip_olaf_block "$file"
    if [ -f "$file" ]; then
        # Kullanıcının kendi dosyası: blok sona eklenir, dosya Olaf'a ait sayılmaz
        printf '\n%s\n' "$POINTER_BLOCK" >> "$file"
        if is_tracked "$rel"; then
            echo -e "${COLOR_YELLOW}   ⚠️  $rel git tarafından izleniyor; Olaf bloğu sona eklendi, commit ederken bu bloğu dışarıda bırakın.${COLOR_RESET}"
        fi
    else
        printf '%s\n' "$POINTER_BLOCK" > "$file"
        MANAGED_PATHS+=("$rel")
    fi
    echo -e "${COLOR_GREEN}   ✓ $rel${COLOR_RESET}"
}

# Antigravity yerel slash komutları: .agents/workflows/ altında küçük yönlendirme dosyaları
write_antigravity_workflows() {
    local dir="$TARGET_DIR/.agents/workflows"
    mkdir -p "$dir"
    local wf name
    for wf in "$OLAF_CENTRAL_DIR/workflows/"*.md; do
        name="$(basename "$wf" .md)"
        cat > "$dir/$name.md" << WF_EOF
---
description: AI Olaf Team /$name iş akışı
---
$OLAF_MARK_BEGIN
\`.olaf/workflows/$name.md\` dosyasını oku ve oradaki adımları sırasıyla uygula. Kullanıcının bu komutla birlikte yazdığı metni görevin girdisi olarak kullan.
$OLAF_MARK_END
WF_EOF
        MANAGED_PATHS+=(".agents/workflows/$name.md")
    done
    echo -e "${COLOR_GREEN}   ✓ .agents/workflows/ (Antigravity slash komutları)${COLOR_RESET}"
}

# Olaf'ın .agent(s)/workflows altına yazdığı dosyaları kaldırır (kullanıcınınkilere dokunmaz)
remove_antigravity_workflows() {
    local dir wf name target
    for dir in "$TARGET_DIR/.agents/workflows" "$TARGET_DIR/.agent/workflows"; do
        [ -d "$dir" ] || continue
        for wf in "$OLAF_CENTRAL_DIR/workflows/"*.md; do
            name="$(basename "$wf")"
            target="$dir/$name"
            if [ -f "$target" ] && { grep -qF "$OLAF_MARK_BEGIN" "$target" || cmp -s "$wf" "$target" || head -n 1 "$target" | grep -qE "^# .*/${name%.md}([^a-z-]|$)"; }; then
                rm -f -- "${target:?}"
            fi
        done
        rmdir "$dir" 2>/dev/null || true
        rmdir "$(dirname "$dir")" 2>/dev/null || true
    done
}

# İş akışı dosyasının ilk satırından kısa başlık: "# 🚀 /olaf-train - Otonom ..." → "Otonom ..."
workflow_title() {
    head -n 1 "$1" | sed -E -e 's/^#[[:space:]]*//' -e 's/^[^/]*\/[a-z-]+[[:space:]]*//' -e 's/^(—|–|-|:)[[:space:]]*//' | tr -d '"'
}

# Model katmanını Claude Code takma adına çevirir
claude_model() {
    case "$1" in
        small) echo "haiku" ;;
        medium) echo "sonnet" ;;
        large) echo "opus" ;;
        *) echo "$1" ;;
    esac
}

# Agent Skills standardında (SKILL.md) slash komutları: <dizin>/<komut>/SKILL.md
write_workflow_skills() {
    local base="$1" label="$2" wf name file model_line=""
    # /pm ve /orchestrate-parallel orkestratör modeliyle çalışır: önerilen large, inherit = ana model (yalnızca Claude Code)
    if [ "$base" = ".claude/skills" ]; then
        ide_model claude "$(agent_tier pm claude)"
        [ "$IDE_MODEL" = inherit ] || model_line="model: $IDE_MODEL"
    fi
    for wf in "$OLAF_CENTRAL_DIR/workflows/"*.md; do
        name="$(basename "$wf" .md)"
        file="$TARGET_DIR/$base/$name/SKILL.md"
        if [ -f "$file" ] && ! grep -qF "$OLAF_MARK_BEGIN" "$file"; then
            echo -e "${COLOR_YELLOW}   ⚠️  $base/$name/SKILL.md size ait, dokunulmadı.${COLOR_RESET}"
            continue
        fi
        mkdir -p "$(dirname "$file")"
        cat > "$file" << SKILL_EOF
---
name: $name
description: "AI Olaf Team /$name iş akışı — $(workflow_title "$wf")"
disable-model-invocation: true$(case "$name" in pm|orchestrate-parallel) [ -n "$model_line" ] && printf '\n%s' "$model_line" ;; esac)
---
$OLAF_MARK_BEGIN
\`.olaf/workflows/$name.md\` dosyasını oku ve oradaki adımları sırasıyla uygula. Kullanıcının bu komutla birlikte yazdığı metni görevin girdisi olarak kullan. Genel protokol: \`.olaf/OLAF.md\`.
$OLAF_MARK_END
SKILL_EOF
        MANAGED_PATHS+=("$base/$name/SKILL.md")
    done
    echo -e "${COLOR_GREEN}   ✓ $base/ ($label)${COLOR_RESET}"
}

# Olaf'ın yazdığı SKILL.md dosyalarını kaldırır (kullanıcınınkilere dokunmaz)
remove_workflow_skills() {
    local base="$TARGET_DIR/$1" f
    [ -d "$base" ] || return 0
    for f in "$base"/*/SKILL.md; do
        [ -f "$f" ] || continue
        if grep -qF "$OLAF_MARK_BEGIN" "$f"; then
            rm -f -- "$f"
            rmdir "$(dirname "$f")" 2>/dev/null || true
        fi
    done
    rmdir "$base" 2>/dev/null || true
    rmdir "$(dirname "$base")" 2>/dev/null || true
}

# Alt ajan gövdesi (Claude Code ve Gemini CLI aynı ince yönlendirmeyi kullanır)
subagent_body() {   # subagent_body <ajan> <katalog-indeksi>
    local key="$1" i="$2"
    cat << AGENT_EOF
$OLAF_MARK_BEGIN
Sen AI Olaf Team'in @$key ajanısın (${CAT_ROLES[$i]}). İşe başlamadan önce sırayla oku ve uy:
1. \`.olaf/base-agents/${CAT_NUMS[$i]}-$key-agent.md\` (rolün, kuralların, çıktı biçimin)
2. \`.olaf/learned-skills/$key-skills.md\` (bu projeye özel hafızan; büyükse yalnızca gereken bölümü oku)
3. \`.olaf/stack/$key.md\` ve \`.olaf/custom/$key.md\` (varsa; projenin teknoloji kuralları ve kullanıcının kalıcı ekleri)
4. Sana verilen görev brief'i (\`.olaf/contexts/TASK-XX-brief.md\`)
Genel protokol \`.olaf/OLAF.md\` dosyasındadır. Ana sohbetin geçmişini görmezsin; eksik bilgiyi bu dosyalardan al.
$OLAF_MARK_END
AGENT_EOF
}

# Claude Code alt ajanları: .claude/agents/olaf-<ajan>.md (ince yönlendirme + model)
write_claude_agents() {
    local dir="$TARGET_DIR/.claude/agents" key i file
    mkdir -p "$dir"
    for key in "${SELECTED_AGENTS[@]}"; do
        i="$(cat_index "$key")"
        file="$dir/olaf-$key.md"
        ide_model claude "$(agent_tier "$key" claude)"
        {
            printf -- '---\nname: olaf-%s\ndescription: "AI Olaf Team @%s (%s). %s"\nmodel: %s\n---\n' \
                "$key" "$key" "${CAT_ROLES[$i]}" "${CAT_DESCS[$i]}" "$IDE_MODEL"
            subagent_body "$key" "$i"
        } > "$file"
        MANAGED_PATHS+=(".claude/agents/olaf-$key.md")
    done
    echo -e "${COLOR_GREEN}   ✓ .claude/agents/olaf-*.md (${#SELECTED_AGENTS[@]} alt ajan, ajan başına model)${COLOR_RESET}"
}

# Diğer araçların alt ajanları (inherit ise model satırı yazılmaz):
#   gemini .gemini/agents/olaf-X.md · cursor .cursor/agents/olaf-X.md
#   copilot .github/agents/olaf-X.agent.md · codex .codex/agents/olaf-X.toml
tool_agent_top() { case "$1" in copilot) echo ".github" ;; *) echo ".$1" ;; esac; }
tool_agent_ext() { case "$1" in copilot) echo "agent.md" ;; codex) echo "toml" ;; *) echo "md" ;; esac; }
write_tool_agents() {   # write_tool_agents <araç> <görünen ad>
    local tool="$1" label="$2" rel ext key i file m desc
    rel="$(tool_agent_top "$tool")/agents"; ext="$(tool_agent_ext "$tool")"
    mkdir -p "$TARGET_DIR/$rel"
    for key in "${SELECTED_AGENTS[@]}"; do
        i="$(cat_index "$key")"
        file="$TARGET_DIR/$rel/olaf-$key.$ext"
        if [ -f "$file" ]; then   # Olaf'ınkiler az önce silindi: kalan dosya kullanıcınındır
            echo -e "${COLOR_YELLOW}   ⚠️  $rel/olaf-$key.$ext size ait, dokunulmadı.${COLOR_RESET}"; continue
        fi
        ide_model "$tool" "$(agent_tier "$key" "$tool")"; m="$IDE_MODEL"
        desc="AI Olaf Team @$key (${CAT_ROLES[$i]}). ${CAT_DESCS[$i]}"
        if [ "$tool" = codex ]; then
            {
                printf 'name = "olaf-%s"\ndescription = "%s"\n' "$key" "$desc"
                [ "$m" = inherit ] || printf 'model = "%s"\n' "$m"
                printf "developer_instructions = '''\n"; subagent_body "$key" "$i"; printf "'''\n"
            } > "$file"
        else
            {
                printf -- '---\nname: olaf-%s\ndescription: "%s"\n' "$key" "$desc"
                [ "$m" = inherit ] || printf 'model: %s\n' "$m"
                printf -- '---\n'
                subagent_body "$key" "$i"
            } > "$file"
        fi
        MANAGED_PATHS+=("$rel/olaf-$key.$ext")
    done
    echo -e "${COLOR_GREEN}   ✓ $rel/olaf-*.$ext (${#SELECTED_AGENTS[@]} $label alt ajanı, ajan başına model)${COLOR_RESET}"
}

# Yalnızca Olaf işaretli dosyaları siler; klasörler yalnızca boş kaldıysa kaldırılır
remove_tool_agents() {
    local top ext f
    top="$(tool_agent_top "$1")"; ext="$(tool_agent_ext "$1")"
    [ -d "${TARGET_DIR:?}/${top:?}/agents" ] || return 0
    for f in "${TARGET_DIR:?}/${top:?}/agents"/olaf-*."$ext"; do
        [ -f "$f" ] || continue
        if grep -qF "$OLAF_MARK_BEGIN" "$f"; then rm -f -- "${f:?}"; fi
    done
    rmdir "${TARGET_DIR:?}/${top:?}/agents" 2>/dev/null || true
    rmdir "${TARGET_DIR:?}/${top:?}" 2>/dev/null || true
}

remove_claude_agents() {
    local dir="$TARGET_DIR/.claude/agents" f
    [ -d "$dir" ] || return 0
    for f in "$dir"/olaf-*.md; do
        [ -f "$f" ] || continue
        grep -qF "$OLAF_MARK_BEGIN" "$f" && rm -f -- "$f"
    done
    rmdir "$dir" 2>/dev/null || true
    rmdir "$TARGET_DIR/.claude" 2>/dev/null || true
}

# Claude Code kancaları: .claude/settings.local.json (Claude Code bu dosyayı zaten git dışında tutar)
#   SessionStart: okunmamış oturum devrini bağlama ekler; UserPromptSubmit: token bütçesini denetler.
#   Eşik altında kanca hiçbir şey yazmaz, yani mesaj başına token maliyeti yoktur.
CLAUDE_HOOKS_CONTENT='{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "startup|clear|compact",
        "hooks": [
          {
            "type": "command",
            "command": "bash \"$CLAUDE_PROJECT_DIR/.olaf/scripts/olaf-budget.sh\" --hook start"
          }
        ]
      }
    ],
    "UserPromptSubmit": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash \"$CLAUDE_PROJECT_DIR/.olaf/scripts/olaf-budget.sh\" --hook prompt"
          }
        ]
      }
    ]
  }
}'
# update_claude_hooks write|remove : dosya yoksa Olaf'ınkini yazar; kullanıcının dosyası varsa
# (ör. izin listesi) jq ile yalnızca Olaf kancalarını ekler/çıkarır, diğer ayarlara dokunmaz.
update_claude_hooks() {
    local mode="$1" f="$TARGET_DIR/.claude/settings.local.json" filter
    if [ "$mode" = write ] && [ ! -f "$f" ]; then
        mkdir -p "$TARGET_DIR/.claude"
        printf '%s\n' "$CLAUDE_HOOKS_CONTENT" > "$f"
        MANAGED_PATHS+=(".claude/settings.local.json")
        echo -e "${COLOR_GREEN}   ✓ .claude/settings.local.json (token bütçesi ve oturum devri kancaları)${COLOR_RESET}"
        return 0
    fi
    [ -f "$f" ] || return 0
    if [ "$(cat "$f")" = "$CLAUDE_HOOKS_CONTENT" ]; then
        if [ "$mode" = remove ]; then rm -f -- "${f:?}"; else MANAGED_PATHS+=(".claude/settings.local.json"); fi
        return 0
    fi
    if ! command -v jq >/dev/null 2>&1; then
        if [ "$mode" = write ] && ! grep -q 'olaf-budget.sh' "$f"; then
            echo -e "${COLOR_YELLOW}   ⚠️  .claude/settings.local.json zaten var ve jq yok: token bütçesi kancası eklenmedi (README: Token bütçesi).${COLOR_RESET}"
        fi
        return 0
    fi
    filter='def strip: map(select(tostring | contains("olaf-budget.sh") | not));
        .hooks = (.hooks // {})
        | .hooks.SessionStart = ((.hooks.SessionStart // []) | strip)
        | .hooks.UserPromptSubmit = ((.hooks.UserPromptSubmit // []) | strip)'
    if [ "$mode" = write ]; then
        filter="$filter"' | .hooks.SessionStart += $h.hooks.SessionStart | .hooks.UserPromptSubmit += $h.hooks.UserPromptSubmit'
    fi
    filter="$filter"' | if (.hooks.SessionStart | length) == 0 then del(.hooks.SessionStart) else . end
        | if (.hooks.UserPromptSubmit | length) == 0 then del(.hooks.UserPromptSubmit) else . end
        | if (.hooks | length) == 0 then del(.hooks) else . end'
    if jq --argjson h "$CLAUDE_HOOKS_CONTENT" "$filter" "$f" > "$f.olaf-tmp" 2>/dev/null; then
        if [ "$(jq -c . "$f.olaf-tmp")" = "{}" ]; then rm -f -- "${f:?}" "$f.olaf-tmp"; else mv "$f.olaf-tmp" "$f"; fi
        [ "$mode" = write ] && echo -e "${COLOR_GREEN}   ✓ .claude/settings.local.json içine Olaf kancaları eklendi (diğer ayarlar korundu)${COLOR_RESET}"
    else
        rm -f -- "$f.olaf-tmp"
        echo -e "${COLOR_YELLOW}   ⚠️  .claude/settings.local.json okunamadı (geçersiz JSON?); kancalar eklenmedi.${COLOR_RESET}"
    fi
    return 0
}

VSCODE_TASKS_CONTENT='{
  "version": "2.0.0",
  "tasks": [
    {
      "label": "Olaf Team: Projeyi Tara ve Güncelle",
      "type": "shell",
      "command": "olaf-init",
      "problemMatcher": [],
      "group": {
        "kind": "build",
        "isDefault": true
      },
      "presentation": {
        "echo": true,
        "reveal": "always",
        "focus": false,
        "panel": "shared"
      }
    }
  ]
}'

# Seçilen köprüler: --ide > kayıtlı seçim > eski kurulumdan geçiş > varsayılan (agents)
if [ -z "$IDE_ARG" ]; then
    IDE_ARG="$(config_get ide)"
fi
if [ -z "$IDE_ARG" ]; then
    IDE_ARG="agents"
    # Eski sürümle kurulmuş projede Antigravity slash komutları kullanılıyordu; kırılmasın
    if [ -f "$TARGET_DIR/.agent/workflows/pm.md" ] || [ -f "$TARGET_DIR/.agents/workflows/pm.md" ]; then
        IDE_ARG="agents,antigravity"
    fi
fi
if [ "$IDE_ARG" = "all" ]; then
    IDE_ARG="agents,antigravity,claude,skills,gemini,copilot,cursor,codex,vscode"
fi
# Cursor ve Codex genel protokolü AGENTS.md'den okur
case ",$IDE_ARG," in
    *,agents,*) ;;
    *,cursor,*|*,codex,*) IDE_ARG="agents,$IDE_ARG" ;;
esac
config_set ide "$IDE_ARG"
config_set profile "$SELECTED_PROFILE"
config_set agents "$SELECTED_CSV"

ide_selected() {
    case ",$IDE_ARG," in *",$1,"*) return 0 ;; esac
    return 1
}

for ide in $(echo "$IDE_ARG" | tr ',' ' '); do
    case "$ide" in
        agents|antigravity|claude|skills|gemini|copilot|cursor|codex|vscode|none) ;;
        *) echo -e "${COLOR_YELLOW}⚠️  Bilinmeyen --ide değeri yok sayıldı: $ide${COLOR_RESET}" ;;
    esac
done

# Eski sürümlerin dağıttığı dosyaları temizle (yalnızca Olaf'a ait olanlar)
LEGACY_CLEANED=0
for rel in GEMINI.md AGENTS.md CLAUDE.md .cursorrules .clinerules .idx/airules.md .gemini/styleguide.md .github/copilot-instructions.md; do
    f="$TARGET_DIR/$rel"
    if [ -f "$f" ] && grep -qF "$LEGACY_MARK" "$f"; then
        rm -f -- "${f:?}"
        LEGACY_CLEANED=$((LEGACY_CLEANED + 1))
    fi
done
for d in .idx .gemini; do
    rmdir "$TARGET_DIR/$d" 2>/dev/null || true
done
remove_antigravity_workflows
TASKS_FILE="$TARGET_DIR/.vscode/tasks.json"
if [ -f "$TASKS_FILE" ] && [ "$(cat "$TASKS_FILE")" = "$VSCODE_TASKS_CONTENT" ] && ! ide_selected vscode; then
    rm -f -- "${TASKS_FILE:?}"
    rmdir "$TARGET_DIR/.vscode" 2>/dev/null || true
fi
# Eski sürümün projenin .gitignore dosyasına eklediği bloğu kaldır
GITIGNORE_FILE="$TARGET_DIR/.gitignore"
if [ -f "$GITIGNORE_FILE" ] && grep -q ">>> AI OLAF TEAM - LOCAL WORKSPACE" "$GITIGNORE_FILE"; then
    awk '/^# >>> AI OLAF TEAM - LOCAL WORKSPACE/{skip=1; next}
         skip && /^# <<< AI OLAF TEAM - LOCAL WORKSPACE/{skip=0; next}
         !skip{print}' "$GITIGNORE_FILE" > "$GITIGNORE_FILE.olaf-tmp"
    # Bloğun önüne eklenmiş boş satırları da kırp
    awk '{lines[NR]=$0} END {n=NR; while (n>0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i=1;i<=n;i++) print lines[i]}' \
        "$GITIGNORE_FILE.olaf-tmp" > "$GITIGNORE_FILE"
    rm -f -- "${GITIGNORE_FILE:?}.olaf-tmp"
    if ! grep -q '[^[:space:]]' "$GITIGNORE_FILE"; then
        rm -f -- "${GITIGNORE_FILE:?}"
    fi
    LEGACY_CLEANED=$((LEGACY_CLEANED + 1))
fi
if [ "$LEGACY_CLEANED" -gt 0 ]; then
    echo -e "${COLOR_GREEN}✓ Eski sürümden kalan dağınık Olaf dosyaları temizlendi.${COLOR_RESET}"
fi

echo -e "${COLOR_BLUE}🌉 IDE köprüleri kuruluyor (--ide $IDE_ARG)...${COLOR_RESET}"
for pair in "agents:AGENTS.md" "claude:CLAUDE.md" "gemini:GEMINI.md" "copilot:.github/copilot-instructions.md"; do
    key="${pair%%:*}"
    rel="${pair#*:}"
    if ide_selected "$key"; then
        write_pointer "$rel"
    else
        strip_olaf_block "$TARGET_DIR/$rel"
    fi
done
rmdir "$TARGET_DIR/.github" 2>/dev/null || true
# Claude Code, projede CLAUDE.md varken AGENTS.md'yi okumaz. --ide claude seçilmediyse işaretçi
# git'e girmeyen CLAUDE.local.md dosyasına yazılır (izlenen CLAUDE.md'ye dokunulmaz).
if ide_selected agents && ! ide_selected claude && has_own_claude_md; then
    write_pointer "CLAUDE.local.md"
    CLAUDE_LOCAL_NOTE=true
else
    strip_olaf_block "$TARGET_DIR/CLAUDE.local.md"
fi

if ide_selected antigravity; then
    write_antigravity_workflows
fi

# Yerel formatlar: önce eski çıktıyı temizle (ajan/profil değişmiş olabilir), sonra seçiliyse yeniden yaz
if ! ide_selected claude; then update_claude_hooks remove; fi
remove_claude_agents
for tool in gemini cursor copilot codex; do remove_tool_agents "$tool"; done
remove_workflow_skills ".claude/skills"
remove_workflow_skills ".agents/skills"
if ide_selected claude; then
    write_claude_agents
    write_workflow_skills ".claude/skills" "Claude Code slash komutları"
    update_claude_hooks write
fi
if ide_selected gemini; then write_tool_agents gemini "Gemini CLI"; fi
if ide_selected cursor; then write_tool_agents cursor "Cursor"; fi
if ide_selected copilot; then write_tool_agents copilot "Copilot"; fi
if ide_selected codex; then write_tool_agents codex "Codex"; fi
if ide_selected skills; then
    write_workflow_skills ".agents/skills" "Agent Skills: Codex ve SKILL.md okuyan araçlar"
fi

if ide_selected vscode; then
    if [ ! -f "$TASKS_FILE" ]; then
        mkdir -p "$TARGET_DIR/.vscode"
        printf '%s\n' "$VSCODE_TASKS_CONTENT" > "$TASKS_FILE"
    fi
    if [ "$(cat "$TASKS_FILE")" = "$VSCODE_TASKS_CONTENT" ]; then
        MANAGED_PATHS+=(".vscode/tasks.json")
    fi
    echo -e "${COLOR_GREEN}   ✓ .vscode/tasks.json${COLOR_RESET}"
fi

if [ "${#MANAGED_PATHS[@]}" -eq 0 ]; then
    : > "$MANAGED_FILE"
    echo -e "${COLOR_GREEN}   ✓ Proje kökünde yeni dosya oluşturulmadı (yalnızca .olaf/).${COLOR_RESET}"
else
    printf '%s\n' "${MANAGED_PATHS[@]}" > "$MANAGED_FILE"
fi

# 9. GİT İZOLASYONU (YEREL EXCLUDE; PROJENİN .gitignore DOSYASINA DOKUNULMAZ)
if [ -d "$TARGET_DIR/.git" ]; then
    echo -e "\n${COLOR_BLUE}🛡️  Git İzolasyonu Yapılandırılıyor (.git/info/exclude)...${COLOR_RESET}"
    mkdir -p "$TARGET_DIR/.git/info"
    EXCLUDE_FILE="$TARGET_DIR/.git/info/exclude"
    touch "$EXCLUDE_FILE"
    # Önceki Olaf bloğunu (eski sürümünki dahil) kaldırıp güncel listeyi yaz
    awk '/^# >>> AI OLAF TEAM/{skip=1; next} skip && /^# <<< AI OLAF TEAM/{skip=0; next} !skip{print}' \
        "$EXCLUDE_FILE" > "$EXCLUDE_FILE.olaf-tmp" && mv "$EXCLUDE_FILE.olaf-tmp" "$EXCLUDE_FILE"
    {
        echo "# >>> AI OLAF TEAM - LOCAL ISOLATION (olaf-init tarafından yönetilir) >>>"
        echo "/.olaf/"
        for p in "${MANAGED_PATHS[@]}"; do
            echo "/$p"
        done
        echo "# <<< AI OLAF TEAM - LOCAL ISOLATION <<<"
    } >> "$EXCLUDE_FILE"
    echo -e "${COLOR_GREEN}✓ .git/info/exclude güncellendi (yalnızca bu bilgisayarda geçerli, repoya yansımaz).${COLOR_RESET}"

    # Daha önce git takibine girmiş Olaf dosyalarını takipten çıkar (dosyalar diskte kalır)
    TRACKED_OLAF=$(git -C "$TARGET_DIR" ls-files -- .olaf "${MANAGED_PATHS[@]}" 2>/dev/null || true)
    if [ -n "$TRACKED_OLAF" ]; then
        git -C "$TARGET_DIR" rm --cached -r --quiet --ignore-unmatch -- .olaf "${MANAGED_PATHS[@]}" 2>/dev/null || true
        echo -e "${COLOR_GREEN}✓ Daha önce git takibine girmiş Olaf dosyaları takipten çıkarıldı.${COLOR_RESET}"
    fi
fi

# 10. GİT HOOKS ENTEGRASYONU (PRE-COMMIT GUARD VE POST-COMMIT BEYİN GÜNCELLEYİCİ)
# İşaretler arasındaki hook bloğunu kaldırıp güncel hâlini dosyanın sonuna ekler
upsert_hook_block() {
    local hook="$1" marker="$2" block="$3"
    if [ -f "$hook" ]; then
        if grep -qF "# >>> $marker >>>" "$hook"; then
            awk -v b="# >>> $marker >>>" -v e="# <<< $marker <<<" '
                $0==b {skip=1; next}
                skip && $0==e {skip=0; next}
                !skip {print}' "$hook" > "$hook.olaf-tmp"
            # Sondaki boş satırları kırp ve hook dosyasının izinlerini koruyarak geri yaz
            awk '{lines[NR]=$0} END {n=NR; while (n>0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i=1;i<=n;i++) print lines[i]}' \
                "$hook.olaf-tmp" > "$hook"
            rm -f -- "${hook:?}.olaf-tmp"
        fi
        printf '\n%s\n' "$block" >> "$hook"
    else
        printf '#!/usr/bin/env bash\n%s\n' "$block" > "$hook"
    fi
    chmod +x "$hook" 2>/dev/null || true
}

if [ -d "$TARGET_DIR/.git" ]; then
    echo -e "${COLOR_BLUE}🔗 Git Hooks Entegre Ediliyor (Pre-Commit Guard & Post-Commit Sync)...${COLOR_RESET}"
    mkdir -p "$TARGET_DIR/.git/hooks"

    # 1) PRE-COMMIT: asıl mantık .olaf/scripts/olaf-pre-commit-guard.sh içinde; olaf-update ile kendiliğinden güncellenir
    PRE_GUARD=$(cat << 'EOF'
# >>> AI OLAF TEAM PRE-COMMIT GUARD >>>
if [ -f ".olaf/scripts/olaf-pre-commit-guard.sh" ]; then
    bash ".olaf/scripts/olaf-pre-commit-guard.sh" || exit 1
fi
# <<< AI OLAF TEAM PRE-COMMIT GUARD <<<
EOF
)
    upsert_hook_block "$TARGET_DIR/.git/hooks/pre-commit" "AI OLAF TEAM PRE-COMMIT GUARD" "$PRE_GUARD"
    echo -e "${COLOR_GREEN}✓ pre-commit koruma kancası hazır.${COLOR_RESET}"

    # 2) POST-COMMIT: Brain dosyasındaki son commit bilgisini günceller
    POST_SYNC=$(cat << 'EOF'
# >>> AI OLAF TEAM POST-COMMIT SYNC >>>
if [ -f ".olaf/memory/project-brain.md" ]; then
    LAST_HASH=$(git log -1 --format="%h" 2>/dev/null)
    LAST_MSG=$(git log -1 --format="%s" 2>/dev/null)
    LAST_DATE=$(git log -1 --format="%cd" --date=format:'%Y-%m-%d %H:%M:%S' 2>/dev/null)

    # awk + ENVIRON: commit mesajındaki / & \ gibi karakterler bozmaz
    OLAF_H="$LAST_HASH" OLAF_M="$LAST_MSG" OLAF_D="$LAST_DATE" awk '
        function put(k, v) { i = index($0, k); if (i) $0 = substr($0, 1, i - 1) k " " v }
        { put("Son Commit ID:", ENVIRON["OLAF_H"]); put("Son Commit Mesajı:", ENVIRON["OLAF_M"]); put("Son Değişiklik Tarihi:", ENVIRON["OLAF_D"]); print }
    ' .olaf/memory/project-brain.md > .olaf/memory/project-brain.tmp 2>/dev/null && \
        mv .olaf/memory/project-brain.tmp .olaf/memory/project-brain.md 2>/dev/null || true
fi
# <<< AI OLAF TEAM POST-COMMIT SYNC <<<
EOF
)
    upsert_hook_block "$TARGET_DIR/.git/hooks/post-commit" "AI OLAF TEAM POST-COMMIT SYNC" "$POST_SYNC"
    echo -e "${COLOR_GREEN}✓ post-commit kancası hazır.${COLOR_RESET}"

    # 3) POST-CHECKOUT / POST-MERGE: git .dockerignore gibi bir dosyayı yeniden yazdıysa Olaf bloğunu geri koyar
    BUILD_SYNC=$(cat << 'EOF'
# >>> AI OLAF TEAM BUILD HIDE >>>
if [ -f ".olaf/scripts/olaf-build-hide.sh" ]; then
    bash ".olaf/scripts/olaf-build-hide.sh" --quiet >/dev/null 2>&1 || true
fi
# <<< AI OLAF TEAM BUILD HIDE <<<
EOF
)
    upsert_hook_block "$TARGET_DIR/.git/hooks/post-checkout" "AI OLAF TEAM BUILD HIDE" "$BUILD_SYNC"
    upsert_hook_block "$TARGET_DIR/.git/hooks/post-merge" "AI OLAF TEAM BUILD HIDE" "$BUILD_SYNC"
fi

# 10b. BUILD GİZLEME (Docker imajı, npm paketi vb.; ayrıntı: scripts/olaf-build-hide.sh)
echo -e "\n${COLOR_BLUE}📦 Olaf build çıktılarından gizleniyor...${COLOR_RESET}"
bash "$TARGET_DIR/.olaf/scripts/olaf-build-hide.sh" || echo -e "${COLOR_YELLOW}   ⚠️  Build gizleme tamamlanamadı.${COLOR_RESET}"

# 10a. SÜRÜM VE DOSYA ÖZETİ (olaf-status ve olaf-update elle yapılan değişiklikleri buradan anlar)
manifest_rels() {
    local f i k n
    echo "OLAF.md"
    echo "agents.tsv"
    echo "models.conf"
    if [ -f "$OLAF_DIR/stacks.tsv" ]; then echo "stacks.tsv"; fi
    for f in "${STACK_FILES[@]}"; do echo "$f"; done
    for f in "$OLAF_CENTRAL_DIR/core/rules/"*.md; do if [ -f "$f" ]; then echo "rules/$(basename "$f")"; fi; done
    for f in "$OLAF_CENTRAL_DIR/workflows/"*.md; do if [ -f "$f" ]; then echo "workflows/$(basename "$f")"; fi; done
    for f in "$OLAF_CENTRAL_DIR/templates/"*.md; do if [ -f "$f" ]; then echo "templates/$(basename "$f")"; fi; done
    for f in "$OLAF_DIR/scripts/"*; do if [ -f "$f" ]; then echo "scripts/$(basename "$f")"; fi; done
    for k in "${SELECTED_AGENTS[@]}"; do
        i="$(cat_index "$k")"; n="${CAT_NUMS[$i]}"
        for f in "$OLAF_DIR/base-agents/$n-$k-agent.md" "$OLAF_DIR/base-agents/train/$n-$k-agent.md" "$OLAF_DIR/base-agents/ref/$n-"*.md; do
            if [ -f "$f" ]; then echo "${f#"$OLAF_DIR/"}"; fi
        done
    done
    return 0
}
NEW_RELS="$(manifest_rels)"
# Önceki kurulumda olup artık dağıtılmayan Olaf dosyalarını kaldır (değiştirilmişse yukarıda yedeklendi)
if [ -f "$MANIFEST_FILE" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
        rel="${line#*  }"
        [ -n "$rel" ] && [ "$rel" != "$line" ] || continue
        if ! printf '%s\n' "$NEW_RELS" | grep -qxF -- "$rel"; then
            rm -f -- "${OLAF_DIR:?}/$rel"
        fi
    done < "$MANIFEST_FILE"
fi
printf '%s\n' "$NEW_RELS" | while IFS= read -r rel; do
    if [ -f "$OLAF_DIR/$rel" ]; then printf '%s  %s\n' "$(hash_file "$OLAF_DIR/$rel")" "$rel"; fi
done > "$MANIFEST_FILE"

VERSION_FILE="$OLAF_DIR/version"
INSTALLED_AT="$(sed -n 's/^installed_at=//p' "$VERSION_FILE" 2>/dev/null | head -n 1)"
[ -n "$INSTALLED_AT" ] || INSTALLED_AT="$CURRENT_DATE"
OLD_VERSION="$(sed -n 's/^version=//p' "$VERSION_FILE" 2>/dev/null | head -n 1)"
printf 'version=%s\ncommit=%s\ninstalled_at=%s\nupdated_at=%s\n' "$OLAF_VERSION" "$OLAF_COMMIT" "$INSTALLED_AT" "$CURRENT_DATE" > "$VERSION_FILE"

# Proje türüne göre profil önerisi (yalnızca bilgi; seçimi değiştirmez)
SUGGESTED_PROFILE=""
if [ "$IS_BROWNFIELD" = true ]; then
    case ",$STACK_CSV," in *,godot,*|*,unity,*|*,unreal,*) SUGGESTED_PROFILE="game" ;; esac
fi
if [ "$IS_BROWNFIELD" = true ] && [ -z "$SUGGESTED_PROFILE" ]; then
    case "$DETECTED_STACK" in
        *Mobil*) SUGGESTED_PROFILE="mobile" ;;
        *"Web: "*|*Angular*|*Vue*) SUGGESTED_PROFILE="web" ;;
        *Backend*|*Java*|*Python*) SUGGESTED_PROFILE="backend" ;;
    esac
fi

# 11. BAŞARI RAPORU VE KULLANICI BİLGİLENDİRMESİ
if [ "$IS_UPDATE" = true ]; then
    HEADER_TITLE="    🎉 AI OLAF TEAM BAŞARIYLA GÜNCELLENDİ!                            "
else
    HEADER_TITLE="    🎉 AI OLAF TEAM BAŞARIYLA ENTEGRE EDİLDİ!                            "
fi
echo -e "\n${COLOR_GREEN}${COLOR_BOLD}=========================================================================="
echo "$HEADER_TITLE"
echo -e "==========================================================================${COLOR_RESET}"
echo -e "📁 Proje Adı       : ${COLOR_CYAN}$PROJECT_NAME${COLOR_RESET}"
echo -e "🏷️  Proje Türü      : ${COLOR_YELLOW}$PROJECT_TYPE${COLOR_RESET}"
echo -e "🏷️  Sürüm          : ${COLOR_CYAN}$OLAF_VERSION ($OLAF_COMMIT)${COLOR_RESET}${OLD_VERSION:+ (önceki: $OLD_VERSION)}"
echo -e "👥 Kurulu Ajanlar  : ${COLOR_GREEN}${#SELECTED_AGENTS[@]}/${#CAT_KEYS[@]} (profil: $SELECTED_PROFILE)${COLOR_RESET} $(printf '@%s ' "${SELECTED_AGENTS[@]}")"
echo -e "📦 Kurulum Klasörü : ${COLOR_CYAN}.olaf/ (kurallar, ajanlar, iş akışları, hafıza, betikler)${COLOR_RESET}"
BRIDGE_SUMMARY=""
for p in "${MANAGED_PATHS[@]}"; do
    case "$p" in
        .agents/workflows/*) p=".agents/workflows/" ;;
        .agents/skills/*) p=".agents/skills/" ;;
        .claude/agents/*) p=".claude/agents/" ;;
        .claude/skills/*) p=".claude/skills/" ;;
        .gemini/agents/*|.cursor/agents/*|.github/agents/*|.codex/agents/*) p="$(dirname "$p")/" ;;
    esac
    case " $BRIDGE_SUMMARY " in *" $p "*) ;; *) BRIDGE_SUMMARY="${BRIDGE_SUMMARY:+$BRIDGE_SUMMARY }$p" ;; esac
done
echo -e "🌉 Kök Köprüler    : ${COLOR_CYAN}${BRIDGE_SUMMARY:-yok}${COLOR_RESET} (--ide $IDE_ARG)"
if [ "${CLAUDE_LOCAL_NOTE:-false}" = true ]; then
    echo -e "   ${COLOR_CYAN}Projede CLAUDE.md var: Claude Code AGENTS.md'yi okumadığı için Olaf işaretçisi CLAUDE.local.md'ye yazıldı (git'e girmez). Alt ajanlar ve /pm komutu için: olaf-init --ide agents,claude${COLOR_RESET}"
fi
MODEL_OTHERS="$(config_get model.default)"
if [ -n "$STACK_CSV" ]; then
    echo -e "🧩 Teknoloji       : ${COLOR_CYAN}$STACK_LABEL${COLOR_RESET} ($STACK_MODE; değiştirmek için: olaf-init --stack <liste>)"
    [ -z "$STACK_NO_PACK" ] || echo -e "   ${COLOR_YELLOW}Paketi olmayan teknoloji: $STACK_NO_PACK (ajanlar genel kurallarla çalışır)${COLOR_RESET}"
else
    echo -e "🧩 Teknoloji       : ${COLOR_YELLOW}henüz seçilmedi${COLOR_RESET} (sohbette /stack ile öneri al veya: olaf-init --stack <liste>)"
fi
echo -e "🧠 Modeller        : ${COLOR_CYAN}orkestratör=$(agent_tier pm), diğerleri=${MODEL_OTHERS:-otomatik (ajan ve hata geçmişine göre)}${COLOR_RESET} (değiştirmek için: olaf-init --models)"
echo -e "🛡️  Git İzolasyonu  : ${COLOR_GREEN}Tam Korumalı (.olaf/.gitignore + .git/info/exclude; projenin .gitignore dosyasına dokunulmadı)${COLOR_RESET}"

if [ -n "$SUGGESTED_PROFILE" ] && [ "$SELECTED_PROFILE" = "full" ]; then
    echo -e "\n💡 Bu proje için yalnızca gereken ajanları kurmak isterseniz: ${COLOR_CYAN}olaf-init --profile $SUGGESTED_PROFILE${COLOR_RESET} (öğrenilmiş hafıza silinmez)"
fi

if [ "$IS_BROWNFIELD" = true ]; then
    echo -e "\n${COLOR_YELLOW}${COLOR_BOLD}👉 SIRADAKİ ADIM (ÖNEMLİ):${COLOR_RESET}"
    echo -e "Projenizde mevcut kodlar tespit edildi! Yapay zekâ sohbetinizde (Claude Code, Antigravity, Cursor, VS Code...):"
    echo -e "   ${COLOR_CYAN}${COLOR_BOLD}/olaf-train${COLOR_RESET}"
    echo -e "komutunu çalıştırarak kurulu ajanların projeyi öğrenmesini sağlayın."
else
    echo -e "\n${COLOR_GREEN}${COLOR_BOLD}👉 SIRADAKİ ADIM:${COLOR_RESET}"
    echo -e "Sıfırdan proje geliştirme hazır! Yapay zekâ sohbetinizde (Claude Code, Antigravity, Cursor, VS Code...):"
    if [ -z "$STACK_CSV" ]; then
        echo -e "   ${COLOR_CYAN}${COLOR_BOLD}/stack [projeyi bir cümleyle anlatın]${COLOR_RESET}  (teknoloji ve mimari önerisi; istediğiniz teknolojiyi de yazabilirsiniz)"
    fi
    echo -e "   ${COLOR_CYAN}${COLOR_BOLD}/pm [yapmak istediğiniz proje veya özellik]${COLOR_RESET}"
    echo -e "yazarak ekibi hemen yönetmeye başlayabilirsiniz."
fi
echo ""
