#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Kurulum Doktoru (olaf-doctor)
# ==============================================================================
# Ortamı (merkezi repo, araçlar, global komutlar) ve projedeki .olaf kurulumunu
# denetler: eksik/bozuk dosyalar, geçersiz .olaf/config satırları, kayıp IDE
# köprüleri, git koruması, yarım kalmış kilit ve geçici dosyalar.
# --fix ile onarılabilenleri onarır (hafıza ve .olaf/custom asla silinmez;
# değiştirilen config önce .olaf/custom/backup/ altına yedeklenir).
#
# Kullanım:  olaf-doctor [--fix] [--root <proje>]
# Çıkış kodu: 0 = hata yok (uyarı olabilir), 1 = en az bir hata var
# ==============================================================================
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT=""
FIX=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --fix) FIX=true; shift ;;
        --root) ROOT="${2:-}"; shift 2 ;;
        -h|--help) sed -n 2,14p "$0"; exit 0 ;;
        *) echo "Bilinmeyen parametre: $1 (yardım için --help)" >&2; exit 2 ;;
    esac
done
if [[ -z "$ROOT" ]]; then
    if [[ "$(basename "$(dirname "$SCRIPT_DIR")")" == ".olaf" ]]; then
        ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
    else
        ROOT="$(pwd)"
    fi
fi
cd "$ROOT" || { echo "Klasör bulunamadı: $ROOT" >&2; exit 2; }
O=".olaf"

ERRORS=0; WARNINGS=0; FIXABLE=0; MANUAL=0
NEED_INIT=false; NEED_ALIAS=false; NEED_CONFIG=false
ok()    { echo "[ OK  ] $*"; }
warn()  { WARNINGS=$((WARNINGS + 1)); echo "[UYARI] $*"; }
err()   { ERRORS=$((ERRORS + 1)); echo "[HATA ] $*"; }
fixed() { echo "[ONAR ] $*"; }
# Sorun türü: init = olaf-init ile yenilenir, alias = global komutlar yeniden kurulur,
# direct = doktor kendisi düzeltir, manual = elle düzeltilmeli
mark() {
    case "$1" in
        init) NEED_INIT=true; FIXABLE=$((FIXABLE + 1)) ;;
        alias) NEED_ALIAS=true; FIXABLE=$((FIXABLE + 1)) ;;
        direct) FIXABLE=$((FIXABLE + 1)) ;;
        manual) MANUAL=$((MANUAL + 1)) ;;
    esac
}
kv() { [[ -f "$1" ]] && sed -n "s/^$2=//p" "$1" | head -n 1 || true; }
in_list() { case ",$2," in *",$1,"*) return 0 ;; esac; return 1; }
hash_file() {
    if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
    else shasum -a 256 "$1" | cut -d' ' -f1; fi
}
first5() { printf '%s\n' "$@" | head -n 5 | tr '\n' ' ' | sed 's/ $//'; [[ $# -gt 5 ]] && printf ' ... (+%d)' $(($# - 5)); return 0; }

echo "== AI Olaf Team doktoru: $(basename "$ROOT") =="
echo "-- Ortam"

# --- Merkezi repo: AI_OLAF_TEAM_DIR > ~/ai-olaf-team > bu betiğin repo kökü
central_ok() { [[ -f "$1/VERSION" && -d "$1/base-agents" && -f "$1/core/agents.tsv" && -f "$1/scripts/olaf-init.sh" ]]; }
CENTRAL=""
if [[ -n "${AI_OLAF_TEAM_DIR:-}" ]] && ! central_ok "$AI_OLAF_TEAM_DIR"; then
    err "AI_OLAF_TEAM_DIR geçersiz bir klasörü gösteriyor: $AI_OLAF_TEAM_DIR (değişkeni düzeltin veya kurulum komutunu yeniden çalıştırın)"
    mark manual
fi
for c in "${AI_OLAF_TEAM_DIR:-}" "$HOME/ai-olaf-team" "$SCRIPT_DIR/.."; do
    if [[ -n "$c" ]] && central_ok "$c"; then CENTRAL="$(cd "$c" && pwd)"; break; fi
done
C_VER=""
if [[ -z "$CENTRAL" ]]; then
    err "Merkezi ai-olaf-team reposu bulunamadı veya eksik (VERSION, base-agents/, core/agents.tsv, scripts/olaf-init). Yeniden kurmak için: curl -fsSL https://raw.githubusercontent.com/cemserdar/ai-olaf-team/main/install.sh | bash"
    mark manual
else
    C_VER="$(tr -d '[:space:]' < "$CENTRAL/VERSION")"
    ok "Merkezi repo: $C_VER"
    if command -v git >/dev/null 2>&1 && [[ -d "$CENTRAL/.git" ]] && [[ -n "$(git -C "$CENTRAL" status --porcelain 2>/dev/null)" ]]; then
        warn "Merkezi repoda commit edilmemiş değişiklik var; 'olaf-update --pull' güncellemeyi atlar (git -C <repo> status)"
        mark manual
    fi
fi

# --- Araçlar
if command -v git >/dev/null 2>&1; then ok "git kurulu"; else err "git bulunamadı (Olaf git ile kurulur ve güncellenir)"; mark manual; fi
if ! command -v sha256sum >/dev/null 2>&1 && ! command -v shasum >/dev/null 2>&1; then
    err "sha256sum/shasum bulunamadı (dosya özeti çıkarılamaz)"; mark manual
fi
if command -v jq >/dev/null 2>&1; then ok "jq kurulu"; else warn "jq yok: olaf-stats, token bütçesi ve .claude/settings.local.json birleştirme çalışmaz (apt/brew install jq)"; mark manual; fi

# --- Global komutlar (~/.local/bin)
CMDS_MISSING=(); CMDS_BROKEN=()
for cmd in olaf-init olaf-update olaf-status olaf-doctor; do
    w="$HOME/.local/bin/$cmd"
    if [[ ! -f "$w" ]]; then CMDS_MISSING+=("$cmd"); continue; fi
    p="$(sed -n 's/^export AI_OLAF_TEAM_DIR="\(.*\)"$/\1/p' "$w" | head -n 1)"
    if [[ -n "$p" ]] && ! central_ok "$p"; then CMDS_BROKEN+=("$cmd"); fi
done
if [[ ${#CMDS_BROKEN[@]} -gt 0 ]]; then
    err "Global komutlar silinmiş veya taşınmış bir repoyu gösteriyor: $(first5 "${CMDS_BROKEN[@]}")"; mark alias
fi
if [[ ${#CMDS_MISSING[@]} -gt 0 ]]; then
    warn "Global komut eksik: $(first5 "${CMDS_MISSING[@]}") (~/.local/bin)"; mark alias
fi
if [[ ${#CMDS_BROKEN[@]} -eq 0 && ${#CMDS_MISSING[@]} -eq 0 ]]; then
    ok "Global komutlar kurulu (olaf-init, olaf-update, olaf-status, olaf-doctor)"
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) warn "~/.local/bin PATH'te değil; yeni bir terminal açın veya: source ~/.bashrc"; mark manual ;;
    esac
fi

# ------------------------------------------------------------------------------
echo "-- Proje: $ROOT"
if [[ ! -d "$O" ]]; then
    err "Bu klasörde AI Olaf Team kurulu değil. Kurmak için: olaf-init"
    echo ""
    echo "Özet: $ERRORS hata, $WARNINGS uyarı."
    exit 1
fi

# --- Katalog ve profiller (önce merkezi repodan, yoksa projedeki kopyadan)
CATALOG="$O/agents.tsv"
[[ -n "$CENTRAL" ]] && CATALOG="$CENTRAL/core/agents.tsv"
CAT_KEYS=""
if [[ -f "$CATALOG" ]]; then
    CAT_KEYS="$(awk -F'\t' '$1!="" && $1 !~ /^#/ {printf "%s%s", (n++ ? "," : ""), $1}' "$CATALOG")"
fi
PROFILES="custom"
if [[ -n "$CENTRAL" && -f "$CENTRAL/core/profiles.conf" ]]; then
    PROFILES="$PROFILES,$(grep -v '^#' "$CENTRAL/core/profiles.conf" | cut -d= -f1 | grep . | tr '\n' ',' | sed 's/,$//')"
fi
IDES="agents,antigravity,claude,skills,gemini,copilot,cursor,codex,vscode,none,all"

# --- .olaf/config
CONFIG="$O/config"
NEW_CONFIG=()
if [[ ! -f "$CONFIG" ]]; then
    err ".olaf/config yok (seçimler kayıp; olaf-update varsayılanlara döner)"; mark direct; mark init; NEED_CONFIG=true
else
    CONFIG_BAD=0; SEEN=","
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"
        if [[ -z "${line//[[:space:]]/}" || "$line" == \#* ]]; then NEW_CONFIG+=("$line"); continue; fi
        if [[ "$line" != *=* ]]; then
            err ".olaf/config: geçersiz satır '$line' (anahtar=değer olmalı)"; CONFIG_BAD=$((CONFIG_BAD + 1)); continue
        fi
        key="${line%%=*}"; val="${line#*=}"
        if in_list "$key" "${SEEN#,}"; then
            warn ".olaf/config: '$key' birden fazla kez yazılmış; yalnızca ilki geçerli"; CONFIG_BAD=$((CONFIG_BAD + 1)); continue
        fi
        SEEN="$SEEN$key,"
        case "$key" in
            ide)
                good=""; badv=""
                for i in ${val//,/ }; do if in_list "$i" "$IDES"; then good="${good:+$good,}$i"; else badv="${badv:+$badv,}$i"; fi; done
                if [[ -n "$badv" ]]; then
                    err ".olaf/config: bilinmeyen ide değeri '$badv' (geçerli: ${IDES//,/, })"; CONFIG_BAD=$((CONFIG_BAD + 1))
                    [[ -n "$good" ]] && NEW_CONFIG+=("ide=$good"); continue
                fi ;;
            profile)
                if [[ -n "$val" ]] && ! in_list "$val" "$PROFILES"; then
                    err ".olaf/config: bilinmeyen profil '$val' (geçerli: ${PROFILES//,/, })"; CONFIG_BAD=$((CONFIG_BAD + 1))
                    NEW_CONFIG+=("profile=custom"); continue
                fi ;;
            agents)
                if [[ -n "$CAT_KEYS" ]]; then
                    good=""; badv=""
                    for i in ${val//,/ }; do i="${i#@}"; if in_list "$i" "$CAT_KEYS"; then good="${good:+$good,}$i"; else badv="${badv:+$badv,}$i"; fi; done
                    if [[ -n "$badv" ]]; then
                        err ".olaf/config: bilinmeyen ajan '$badv'"; CONFIG_BAD=$((CONFIG_BAD + 1))
                        in_list pm "$good" || good="pm${good:+,$good}"
                        NEW_CONFIG+=("agents=$good"); continue
                    fi
                fi ;;
            stack) ;;
            stack.mode)
                if [[ "$val" != auto && "$val" != manual ]]; then
                    err ".olaf/config: stack.mode '$val' olamaz (auto veya manual)"; CONFIG_BAD=$((CONFIG_BAD + 1)); continue
                fi ;;
            model.*)
                a="${key#model.}"
                if ! in_list "$a" "orchestrator,default,pm,$CAT_KEYS"; then
                    err ".olaf/config: '$key' bilinmeyen ajan için model ayarı"; CONFIG_BAD=$((CONFIG_BAD + 1)); continue
                fi
                if [[ -z "$val" || ! "$val" =~ ^[A-Za-z0-9._:/@-]+$ ]]; then
                    err ".olaf/config: '$key' değeri geçersiz: '$val' (small, medium, large, inherit veya model adı)"; CONFIG_BAD=$((CONFIG_BAD + 1)); continue
                fi ;;
            tier.*)
                if [[ ! "$key" =~ ^tier\.(claude|gemini|cursor|copilot|codex)\.(small|medium|large)$ || ! "$val" =~ ^[A-Za-z0-9._:/@-]+$ ]]; then
                    err ".olaf/config: '$key=$val' geçersiz (biçim: tier.<claude|gemini|cursor|copilot|codex>.<small|medium|large>=<model>)"; CONFIG_BAD=$((CONFIG_BAD + 1)); continue
                fi ;;
            budget.limit)
                if [[ ! "$val" =~ ^[0-9]+$ ]]; then
                    err ".olaf/config: budget.limit sayı olmalı: '$val' (0 = kapalı)"; CONFIG_BAD=$((CONFIG_BAD + 1)); continue
                fi ;;
            budget.warn)
                if [[ ! "$val" =~ ^[0-9]+$ ]] || (( 10#$val < 1 || 10#$val > 100 )); then
                    err ".olaf/config: budget.warn 1-100 arası olmalı: '$val'"; CONFIG_BAD=$((CONFIG_BAD + 1)); continue
                fi ;;
            build.hide)
                if [[ "$val" != on && "$val" != off ]]; then
                    err ".olaf/config: build.hide '$val' olamaz (on veya off)"; CONFIG_BAD=$((CONFIG_BAD + 1)); continue
                fi ;;
            *)
                warn ".olaf/config: bilinmeyen ayar '$key' (yazım hatası olabilir; Olaf bu satırı kullanmaz)"; mark manual ;;
        esac
        NEW_CONFIG+=("$line")
    done < "$CONFIG"
    if [[ $CONFIG_BAD -gt 0 ]]; then
        mark direct; mark init; NEED_CONFIG=true
    else
        ok ".olaf/config geçerli"
    fi
fi

# --- Sürüm ve dosya özeti
INST_VER="$(kv "$O/version" version)"
if [[ -z "$INST_VER" ]]; then
    warn ".olaf/version yok veya boş (sürüm bilinmiyor)"; mark init
elif [[ -n "$C_VER" && "$INST_VER" != "$C_VER" ]]; then
    warn "Kurulu sürüm $INST_VER, merkezi repo $C_VER: güncellemek için olaf-update"; mark manual
else
    ok "Kurulu sürüm: $INST_VER"
fi

MISSING=(); MODIFIED=()
if [[ -f "$O/manifest.sha256" ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
        h="${line%%  *}"; rel="${line#*  }"
        [[ -n "$rel" && "$rel" != "$line" ]] || continue
        if [[ ! -f "$O/$rel" ]]; then MISSING+=("$rel")
        elif [[ "$(hash_file "$O/$rel")" != "$h" ]]; then MODIFIED+=("$rel"); fi
    done < "$O/manifest.sha256"
else
    warn ".olaf/manifest.sha256 yok (elle değişiklikler izlenemiyor)"; mark init
    for rel in OLAF.md agents.tsv workflows/pm.md scripts/olaf-pre-commit-guard.sh; do
        [[ -f "$O/$rel" ]] || MISSING+=("$rel")
    done
fi
if [[ ${#MISSING[@]} -gt 0 ]]; then
    err "${#MISSING[@]} Olaf dosyası eksik: $(first5 "${MISSING[@]}")"; mark init
fi
if [[ ${#MODIFIED[@]} -gt 0 ]]; then
    warn "${#MODIFIED[@]} Olaf dosyası elle değiştirilmiş: $(first5 "${MODIFIED[@]}") (olaf-update yedekleyip yeniler; kalıcı ek için .olaf/custom/<ajan>.md)"; mark manual
fi
if [[ ${#MISSING[@]} -eq 0 && ${#MODIFIED[@]} -eq 0 && -f "$O/manifest.sha256" ]]; then
    ok "Olaf dosyaları tam ve değişmemiş"
fi

# --- Hafıza dosyaları
MEM_MISSING=()
for f in memory/project-brain.md memory/active-sprint.md; do [[ -f "$O/$f" ]] || MEM_MISSING+=("$f"); done
if [[ -f "$O/agents.tsv" ]]; then
    while IFS=$'\t' read -r k _rest || [[ -n "$k" ]]; do
        [[ -z "$k" || "$k" == \#* ]] && continue
        [[ -f "$O/learned-skills/$k-skills.md" ]] || MEM_MISSING+=("learned-skills/$k-skills.md")
    done < "$O/agents.tsv"
fi
if [[ ${#MEM_MISSING[@]} -gt 0 ]]; then
    warn "Hafıza dosyası eksik: $(first5 "${MEM_MISSING[@]}") (boş şablonla yeniden oluşturulur)"; mark init
else
    ok "Hafıza dosyaları yerinde"
fi

# --- IDE köprüleri
MARK_BEGIN="<!-- >>> AI OLAF TEAM (olaf-init tarafından yönetilir) >>> -->"
BRIDGE_BAD=()
if [[ -f "$O/managed-paths" ]]; then
    while IFS= read -r p || [[ -n "$p" ]]; do
        p="${p%$'\r'}"; [[ -z "$p" ]] && continue
        if [[ ! -e "$p" ]]; then BRIDGE_BAD+=("$p (yok)"); continue; fi
        case "$p" in
            AGENTS.md|CLAUDE.md|CLAUDE.local.md|GEMINI.md|.github/copilot-instructions.md)
                grep -qF "$MARK_BEGIN" "$p" || BRIDGE_BAD+=("$p (Olaf bloğu silinmiş)") ;;
        esac
    done < "$O/managed-paths"
    if [[ ${#BRIDGE_BAD[@]} -gt 0 ]]; then
        err "IDE köprüsü bozuk: $(first5 "${BRIDGE_BAD[@]}")"; mark init
    else
        ok "IDE köprüleri yerinde (ide=$(kv "$CONFIG" ide))"
    fi
else
    warn ".olaf/managed-paths yok (köprüler denetlenemiyor)"; mark init
fi

# --- Claude Code: projede CLAUDE.md varsa AGENTS.md okunmaz
case ",$(kv "$CONFIG" ide)," in
    *,agents,*)
        own_claude=false
        for f in CLAUDE.md .claude/CLAUDE.md; do
            [[ -f "$f" ]] || continue
            if awk -v b="$MARK_BEGIN" -v e="<!-- <<< AI OLAF TEAM <<< -->" '$0==b{skip=1;next} skip&&$0==e{skip=0;next} !skip&&/[^[:space:]]/{found=1} END{exit found?0:1}' "$f"; then own_claude=true; fi
        done
        if [[ "$own_claude" == true ]] && ! grep -qsF "$MARK_BEGIN" CLAUDE.md && ! grep -qsF "$MARK_BEGIN" CLAUDE.local.md; then
            warn "Projede CLAUDE.md var: Claude Code AGENTS.md'yi okumaz, Olaf görünmez (onarım CLAUDE.local.md'ye işaretçi yazar)"; mark init
        fi ;;
esac

# --- Claude Code ayar dosyası (yalnızca --ide claude)
IDE_VAL="$(kv "$CONFIG" ide)"
SETTINGS=".claude/settings.local.json"
if in_list claude "$IDE_VAL" || in_list all "$IDE_VAL"; then
    if [[ -f "$SETTINGS" ]]; then
        JSON_OK=unknown
        if command -v jq >/dev/null 2>&1; then
            if jq -e . "$SETTINGS" >/dev/null 2>&1; then JSON_OK=yes; else JSON_OK=no; fi
        fi
        if [[ "$JSON_OK" == no ]]; then
            err "$SETTINGS geçersiz JSON: Claude Code ayarları ve Olaf kancaları okunmuyor (dosyayı elle düzeltin)"; mark manual
        elif [[ "$(kv "$CONFIG" budget.limit)" != 0 ]] && ! grep -q 'olaf-budget.sh' "$SETTINGS"; then
            warn "$SETTINGS içinde Olaf token bütçesi kancası yok"; mark init
        else
            ok "$SETTINGS geçerli"
        fi
    elif [[ "$(kv "$CONFIG" budget.limit)" != 0 ]]; then
        warn "$SETTINGS yok: token bütçesi kancası kurulu değil"; mark init
    fi
fi

# --- Git koruması
if [[ -d .git ]] && command -v git >/dev/null 2>&1; then
    if grep -qx '/.olaf/' .git/info/exclude 2>/dev/null; then ok ".git/info/exclude .olaf/ klasörünü gizliyor"
    else warn ".git/info/exclude içinde Olaf bloğu yok (.olaf/ git'te görünebilir)"; mark init; fi
    HOOK=.git/hooks/pre-commit
    if [[ -f "$HOOK" ]] && grep -q 'AI OLAF TEAM PRE-COMMIT GUARD' "$HOOK"; then
        if [[ -x "$HOOK" ]]; then ok "pre-commit koruma kancası kurulu"
        else warn "pre-commit kancası çalıştırılabilir değil (git onu atlıyor)"; mark direct; fi
    else
        warn "pre-commit koruma kancası yok (Olaf dosyaları yanlışlıkla commit edilebilir)"; mark init
    fi
    TRACKED="$(git ls-files -- .olaf 2>/dev/null | head -n 50)"
    if [[ -n "$TRACKED" ]]; then
        err "$(printf '%s\n' "$TRACKED" | wc -l | tr -d ' ') .olaf dosyası git takibinde (commit'e girer; --fix takipten çıkarır, ardından commit edin)"; mark init
    fi
fi

# --- Build çıktıları (Docker imajı, npm paketi)
if [[ -f "$O/scripts/olaf-build-hide.sh" ]]; then
    BUILD_BAD="$(bash "$O/scripts/olaf-build-hide.sh" --check 2>/dev/null)"
    BUILD_FILES="$(sed -n 's/^eksik //p' <<< "$BUILD_BAD" | paste -sd ' ' -)"
    if [[ -n "$BUILD_FILES" ]]; then
        warn "Olaf dosyaları build çıktısına girebilir: $BUILD_FILES güncel değil"; mark init
    elif [[ -z "$BUILD_BAD" ]]; then
        ok "Olaf build çıktılarından gizli"
    fi
    BUILD_CLEAN="$(sed -n 's/^temizle //p' <<< "$BUILD_BAD" | paste -sd ' ' -)"
    BUILD_COPY="$(sed -n 's/^kopya //p' <<< "$BUILD_BAD" | paste -sd ' ' -)"
    BUILD_SCRIPT="$(sed -n 's/^betik //p' <<< "$BUILD_BAD" | paste -sd ' ' -)"
    if [[ -n "$BUILD_CLEAN" ]]; then warn "Build çıktısına kopyalanmış Olaf dosyaları var: $BUILD_CLEAN"; mark init; fi
    if [[ -n "$BUILD_COPY" ]]; then warn "Olaf'ın kopyası var, build çıktısı olduğu anlaşılamadı: $BUILD_COPY"; mark manual; fi
    if [[ -n "$BUILD_SCRIPT" ]]; then warn "Proje klasörünü toptan kopyalayan betik: $BUILD_SCRIPT (.olaf ve köprü dosyalarını hariç tutun)"; mark manual; fi
fi

# --- Yarım kalmış kilit ve geçici dosyalar
LOCK="$O/memory/.board.lock"
STALE_LOCK=false
if [[ -d "$LOCK" ]] && [[ -n "$(find "$LOCK" -maxdepth 0 -mmin +10 2>/dev/null)" ]]; then
    STALE_LOCK=true; warn "Görev panosu kilidi 10 dakikadan eski (yarım kalmış işlem; olaf-board 'meşgul' der)"; mark direct
fi
TMPS=()
while IFS= read -r f; do [[ -n "$f" ]] && TMPS+=("$f"); done < <(find "$O" -type f \( -name '*.olaf-tmp' -o -path "$O/memory/*.tmp" \) 2>/dev/null | sort)
for f in AGENTS.md CLAUDE.md GEMINI.md .git/info/exclude; do [[ -f "$f.olaf-tmp" ]] && TMPS+=("$f.olaf-tmp"); done
if [[ ${#TMPS[@]} -gt 0 ]]; then
    warn "Yarım kalmış işlemden geçici dosya: $(first5 "${TMPS[@]}")"; mark direct
fi

# ------------------------------------------------------------------------------
echo ""
if ! $FIX; then
    echo "Özet: $ERRORS hata, $WARNINGS uyarı."
    if [[ $FIXABLE -gt 0 ]]; then echo "Otomatik onarılabilir: $FIXABLE sorun → olaf-doctor --fix"; fi
    if [[ $ERRORS -eq 0 && $WARNINGS -eq 0 ]]; then echo "Her şey yolunda."; fi
    [[ $ERRORS -eq 0 ]]; exit $?
fi
if [[ $FIXABLE -eq 0 ]]; then
    echo "Özet: $ERRORS hata, $WARNINGS uyarı. Otomatik onarılacak bir şey yok."
    [[ $ERRORS -eq 0 ]]; exit $?
fi

echo "-- Onarım"
STAMP="$(date '+%Y%m%d-%H%M%S')-doctor"
if $NEED_CONFIG; then
    BK="$O/custom/backup/$STAMP"
    mkdir -p "$BK"
    if [[ -f "$CONFIG" ]]; then
        cp -f "$CONFIG" "$BK/config"
        printf '%s\n' "${NEW_CONFIG[@]}" > "$CONFIG"
        fixed ".olaf/config düzeltildi (eskisi: $BK/config)"
    else
        # Kayıp config'i kurulu ajanlardan ve köprülerden yeniden kur
        AG=""; [[ -f "$O/agents.tsv" ]] && AG="$(awk -F'\t' '$1!="" && $1 !~ /^#/ {printf "%s%s", (n++ ? "," : ""), $1}' "$O/agents.tsv")"
        IDE_G=""
        add_ide() { in_list "$1" "$IDE_G" || IDE_G="${IDE_G:+$IDE_G,}$1"; }
        if [[ -f "$O/managed-paths" ]]; then
            while IFS= read -r p || [[ -n "$p" ]]; do
                case "$p" in
                    AGENTS.md) add_ide agents ;; .agents/workflows/*) add_ide antigravity ;;
                    CLAUDE.md|.claude/*) add_ide claude ;; .agents/skills/*) add_ide skills ;;
                    GEMINI.md|.gemini/*) add_ide gemini ;; .github/copilot-instructions.md|.github/agents/*) add_ide copilot ;;
                    .cursor/*) add_ide cursor ;; .codex/*) add_ide codex ;;
                    .vscode/*) add_ide vscode ;;
                esac
            done < "$O/managed-paths"
            [[ -n "$IDE_G" ]] || IDE_G=none
        fi
        : > "$CONFIG"
        [[ -n "$IDE_G" ]] && echo "ide=$IDE_G" >> "$CONFIG"
        [[ -n "$AG" ]] && printf 'profile=custom\nagents=%s\n' "$AG" >> "$CONFIG"
        fixed ".olaf/config yeniden oluşturuldu (kurulu ajanlar${IDE_G:+ ve köprüler: $IDE_G}; model ayarlarını yeniden yapın: olaf-init --models)"
    fi
fi
if $STALE_LOCK; then rm -rf -- "$LOCK"; fixed "Eski görev panosu kilidi kaldırıldı"; fi
if [[ ${#TMPS[@]} -gt 0 ]]; then rm -f -- "${TMPS[@]}"; fixed "${#TMPS[@]} geçici dosya silindi"; fi
HOOK=.git/hooks/pre-commit
if [[ -f "$HOOK" && ! -x "$HOOK" ]] && grep -q 'AI OLAF TEAM PRE-COMMIT GUARD' "$HOOK"; then chmod +x "$HOOK"; fixed "pre-commit kancası çalıştırılabilir yapıldı"; fi

if $NEED_ALIAS; then
    if [[ -n "$CENTRAL" ]] && bash "$CENTRAL/scripts/install-global-alias.sh" > /dev/null 2>&1; then
        fixed "Global komutlar yeniden kuruldu (~/.local/bin)"
    else
        echo "[HATA ] Global komutlar kurulamadı (merkezi repo bulunamadı)"
    fi
fi
if $NEED_INIT; then
    if [[ -z "$CENTRAL" ]]; then
        echo "[HATA ] Kurulum yenilenemedi: merkezi repo yok"
    else
        LOG="$(mktemp)"
        if AI_OLAF_TEAM_DIR="$CENTRAL" bash "$CENTRAL/scripts/olaf-init.sh" < /dev/null > "$LOG" 2>&1; then
            fixed "Kurulum kayıtlı seçimlerle yenilendi (eksik dosyalar, köprüler, git koruması; hafıza ve .olaf/custom korunur)"
        else
            echo "[HATA ] olaf-init başarısız; son satırlar:"; tail -n 8 "$LOG" | sed 's/^/        /'
        fi
        rm -f -- "$LOG"
    fi
fi

echo ""
echo "== Onarım sonrası kontrol =="
bash "$SCRIPT_DIR/olaf-doctor.sh" --root "$ROOT" | sed 1d
exit "${PIPESTATUS[0]}"
