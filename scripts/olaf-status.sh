#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Kurulum Durumu (olaf-status)
# ==============================================================================
# Projedeki Olaf kurulumunu özetler: sürüm (ve güncelleme olup olmadığı), profil
# ve kurulu ajanlar, model katmanları, IDE köprüleri, eğitim durumu, elle
# değiştirilmiş dosyalar, özelleştirmeler ve hafıza boyutu. Hiçbir dosyayı değiştirmez.
#
# Kullanım:  olaf-status [--root <proje>] [--fetch]
#   --fetch : merkezi repoda 'git fetch' çalıştırıp uzak sürümle de karşılaştırır
# ==============================================================================
set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT=""
FETCH=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift 2 ;;
        --fetch) FETCH=true; shift ;;
        -h|--help) sed -n 2,11p "$0"; exit 0 ;;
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
cd "$ROOT"
O=".olaf"
if [[ ! -d "$O" ]]; then
    echo "Bu klasörde AI Olaf Team kurulu değil ($ROOT). Kurmak için: olaf-init" >&2
    exit 1
fi

kv() { [[ -f "$1" ]] && sed -n "s/^$2=//p" "$1" | head -n 1 || true; }
hash_file() {
    if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
    else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

# Merkezi repo: AI_OLAF_TEAM_DIR > ~/ai-olaf-team > bu betiğin repo kökü
CENTRAL=""
for c in "${AI_OLAF_TEAM_DIR:-}" "$HOME/ai-olaf-team" "$SCRIPT_DIR/.."; do
    if [[ -n "$c" && -f "$c/VERSION" && -d "$c/base-agents" ]]; then
        CENTRAL="$(cd "$c" && pwd)"; break
    fi
done

echo "== AI Olaf Team durumu: $(basename "$ROOT") =="

# --- Sürüm
INST_VER="$(kv "$O/version" version)"
INST_COMMIT="$(kv "$O/version" commit)"
if [[ -z "$INST_VER" ]]; then
    echo "Sürüm        : bilinmiyor (sürüm takibinden önceki kurulum; 'olaf-update' ile yenileyin)"
else
    echo "Sürüm        : $INST_VER ($INST_COMMIT), kurulum $(kv "$O/version" installed_at), son güncelleme $(kv "$O/version" updated_at)"
fi
if [[ -n "$CENTRAL" ]]; then
    C_VER="$(tr -d '[:space:]' < "$CENTRAL/VERSION")"
    C_COMMIT="$(git -C "$CENTRAL" rev-parse --short HEAD 2>/dev/null || echo "-")"
    if [[ "$C_VER" != "$INST_VER" || ( "$C_COMMIT" != "-" && "$C_COMMIT" != "$INST_COMMIT" ) ]]; then
        echo "Merkezi repo : $C_VER ($C_COMMIT) → GÜNCELLEME VAR, uygulamak için: olaf-update"
    else
        echo "Merkezi repo : $C_VER ($C_COMMIT) → güncel"
    fi
    if $FETCH && git -C "$CENTRAL" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
        if git -C "$CENTRAL" fetch -q 2>/dev/null; then
            BEHIND="$(git -C "$CENTRAL" rev-list --count 'HEAD..@{u}' 2>/dev/null || echo 0)"
            if [[ "$BEHIND" -gt 0 ]]; then
                echo "Uzak repo    : $BEHIND yeni commit var → olaf-update --pull"
            else
                echo "Uzak repo    : merkezi repo uzaktakiyle aynı"
            fi
        else
            echo "Uzak repo    : git fetch başarısız (ağ?)"
        fi
    fi
else
    echo "Merkezi repo : bulunamadı (AI_OLAF_TEAM_DIR ayarlayın)"
fi

# --- Ajanlar ve model katmanları
PROFILE="$(kv "$O/config" profile)"
if [[ -f "$O/agents.tsv" ]]; then
    COUNT=0; LIST=""; TIERS=""
    while IFS=$'\t' read -r k _n t _r || [[ -n "$k" ]]; do
        [[ -z "$k" || "$k" == \#* ]] && continue
        COUNT=$((COUNT + 1)); LIST="$LIST @$k"; TIERS="$TIERS $k=$t"
    done < "$O/agents.tsv"
    echo "Ajanlar      : $COUNT kurulu (profil: ${PROFILE:-full}):$LIST"
    echo "Model katmanı:$TIERS"
else
    echo "Ajanlar      : $(find "$O/base-agents" -maxdepth 1 -name '*-agent.md' 2>/dev/null | wc -l | tr -d ' ') ajan dosyası (profil bilgisi yok)"
fi

# --- Teknoloji paketleri
STACK="$(kv "$O/config" stack)"
STACK_MODE="$(kv "$O/config" stack.mode)"
if [[ -n "$STACK" ]]; then
    echo "Teknoloji    : ${STACK//,/, } (${STACK_MODE:-auto})"
else
    echo "Teknoloji    : henüz seçilmedi (sohbette /stack veya olaf-init --stack <liste>)"
fi

# --- Köprüler
IDE="$(kv "$O/config" ide)"
BRIDGES=""
if [[ -f "$O/managed-paths" ]]; then
    while IFS= read -r p || [[ -n "$p" ]]; do
        [[ -z "$p" ]] && continue
        case "$p" in */SKILL.md) p="${p%/*/SKILL.md}/" ;; .claude/agents/*) p=".claude/agents/" ;; .agents/workflows/*) p=".agents/workflows/" ;; esac
        [[ " $BRIDGES " == *" $p "* ]] || BRIDGES="$BRIDGES $p"
        [[ -e "${p%/}" ]] || BRIDGES="$BRIDGES(EKSİK)"
    done < "$O/managed-paths"
fi
echo "Köprüler     :${BRIDGES:- yok} (ide=${IDE:-agents})"

# --- Eğitim
if [[ -f "$O/memory/TRAINING_REQUIRED.flag" ]]; then
    echo "Eğitim       : BEKLİYOR → sohbette /olaf-train çalıştırın"
else
    PENDING=0
    for k in $LIST; do
        f="$O/learned-skills/${k#@}-skills.md"
        if [[ -f "$f" ]] && grep -q "EĞİTİM BEKLİYOR" "$f"; then PENDING=$((PENDING + 1)); fi
    done
    if [[ "$PENDING" -gt 0 ]]; then
        echo "Eğitim       : tamam ($PENDING ajanın hafızası henüz boş şablon)"
    else
        echo "Eğitim       : tamam"
    fi
fi

# --- Elle değiştirilen / eksik dosyalar
MODIFIED=(); MISSING=()
if [[ -f "$O/manifest.sha256" ]]; then
    while IFS= read -r line || [[ -n "$line" ]]; do
        h="${line%%  *}"; rel="${line#*  }"
        [[ -n "$rel" && "$rel" != "$line" ]] || continue
        if [[ ! -f "$O/$rel" ]]; then MISSING+=("$rel")
        elif [[ "$(hash_file "$O/$rel")" != "$h" ]]; then MODIFIED+=("$rel"); fi
    done < "$O/manifest.sha256"
    if [[ ${#MODIFIED[@]} -eq 0 && ${#MISSING[@]} -eq 0 ]]; then
        echo "Değişiklik   : Olaf dosyalarında elle değişiklik yok"
    else
        for f in "${MODIFIED[@]}"; do echo "Değişiklik   : .olaf/$f elle değiştirilmiş (olaf-update yedekleyip yeniler; kalıcı ek için .olaf/custom/)"; done
        for f in "${MISSING[@]}"; do echo "Değişiklik   : .olaf/$f eksik (olaf-update geri yükler)"; done
    fi
fi

# --- Özelleştirmeler ve yedekler
CUSTOM=""; BACKUPS=0
if [[ -d "$O/custom" ]]; then
    CUSTOM=$(find "$O/custom" -maxdepth 1 -type f -name '*.md' | sed 's|.*/||' | sort | tr '\n' ' ' | sed 's/ $//')
fi
if [[ -d "$O/custom/backup" ]]; then
    BACKUPS=$(find "$O/custom/backup" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')
fi
if [[ "$BACKUPS" -gt 0 ]]; then CUSTOM="${CUSTOM:-yok} (yedek: $BACKUPS klasör, .olaf/custom/backup/)"; fi
echo "Özelleştirme : ${CUSTOM:-yok}"

# --- Aktif spec (olaf-spec)
if [[ -f "$O/specs/.active" && -f "$O/scripts/olaf-spec.sh" ]]; then
    SPEC_LINE="$(bash "$O/scripts/olaf-spec.sh" status --hook 2>/dev/null | sed 's/^\[olaf-spec\] //' || true)"
    [[ -n "$SPEC_LINE" ]] && echo "Spec         : $SPEC_LINE"
fi

# --- Hafıza boyutu
MEM_BYTES=$( { cat "$O"/memory/*.md "$O"/learned-skills/*.md 2>/dev/null || true; } | wc -c | tr -d ' ')
echo "Hafıza       : $((MEM_BYTES / 1024)) KB (~$((MEM_BYTES * 10 / 32)) token toplam; ayrıntı: .olaf/scripts/olaf-token-report.sh)"
