#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Oturum Token Bütçesi (olaf-budget)
# ==============================================================================
# Sohbetin o anki bağlam boyutunu (token) ölçer ve .olaf/config içindeki sınırla
# karşılaştırır. Claude Code'da kanca olarak çalışır: eşiğin altında hiçbir şey
# yazmaz (0 token); uyarı eşiğinde bir kez haber verir; sınır aşılınca ajana
# oturum devrini (.olaf/memory/handover.md) yazdırıp yeni sohbet önerir.
# Yeni oturum başında okunmamış devri otomatik olarak bağlama ekler.
#
# Kullanım:  .olaf/scripts/olaf-budget.sh [--transcript <jsonl>] [--root <proje>]
#            .olaf/scripts/olaf-budget.sh --hook prompt   (UserPromptSubmit kancası)
#            .olaf/scripts/olaf-budget.sh --hook start    (SessionStart kancası)
# Ayarlar (.olaf/config):  budget.limit=100000   (0 = kapalı)
#                          budget.warn=80         (sınırın yüzdesi)
# ==============================================================================
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOK=""; TRANSCRIPT=""; ROOT=""
while [ $# -gt 0 ]; do
    case "$1" in
        --hook) HOOK="$2"; shift 2 ;;
        --transcript) TRANSCRIPT="$2"; shift 2 ;;
        --root) ROOT="$2"; shift 2 ;;
        -h|--help) sed -n 2,17p "$0"; exit 0 ;;
        *) echo "Bilinmeyen parametre: $1" >&2; exit 2 ;;
    esac
done

if [ -z "$ROOT" ]; then
    if [ "$(basename "$(dirname "$SCRIPT_DIR")")" = ".olaf" ]; then
        ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
    elif [ -n "${CLAUDE_PROJECT_DIR:-}" ]; then
        ROOT="$CLAUDE_PROJECT_DIR"
    else
        ROOT="$(pwd)"
    fi
fi
MEM="$ROOT/.olaf/memory"
CONFIG="$ROOT/.olaf/config"
cfg() { [ -f "$CONFIG" ] && sed -n "s/^$1=//p" "$CONFIG" | head -n 1 | tr -d ' \r'; }
LIMIT="$(cfg budget.limit)"; case "$LIMIT" in ''|*[!0-9]*) LIMIT=100000 ;; esac
WARN_PCT="$(cfg budget.warn)"; case "$WARN_PCT" in ''|*[!0-9]*) WARN_PCT=80 ;; esac
WARN=$((LIMIT * WARN_PCT / 100))

# Claude Code oturum kaydındaki son ana sohbet yanıtının bağlam boyutu
# (girdi + önbelleğe yazılan + önbellekten okunan + çıktı). jq gerektirmez.
context_tokens() {   # context_tokens <jsonl>
    local line u n total=0 k
    line="$(grep '"type":"assistant"' "$1" 2>/dev/null | grep -v '"isSidechain":true' | grep '"usage":' | tail -n 1)"
    [ -n "$line" ] || { echo 0; return; }
    u="${line#*\"usage\":}"
    for k in input_tokens cache_creation_input_tokens cache_read_input_tokens output_tokens; do
        n="$(printf '%s' "$u" | grep -o "\"$k\":[0-9]*" | head -n 1 | cut -d: -f2)"
        total=$((total + ${n:-0}))
    done
    echo "$total"
}

# Projenin Claude Code kayıt klasörü: ~/.claude/projects/<yolun harf-rakam dışı karakterleri '-'>
claude_dir() {
    local base="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects" p
    p="$(cd "$ROOT" && pwd -W 2>/dev/null || pwd)"
    echo "$base/$(printf '%s' "$p" | sed 's/[^A-Za-z0-9]/-/g')"
}

kfmt() { echo "$(( ($1 + 500) / 1000 ))k"; }

if [ "$HOOK" = start ]; then
    H="$MEM/handover.md"
    if [ -f "$H" ] && ! head -n 1 "$H" | grep -q 'okundu:'; then
        echo "[olaf] Önceki oturumun devri (.olaf/memory/handover.md). Buradan devam et, dosyayı yeniden okuma:"
        cat "$H"
        { printf '<!-- okundu: %s -->\n' "$(date +%Y-%m-%d)"; cat "$H"; } > "$H.olaf-tmp" && mv "$H.olaf-tmp" "$H"
    fi
    # Aktif spec varsa tek satırlık işaret (spec'in kendisi değil): bağlam koptuğunda nereden okunacağı
    SP="$ROOT/.olaf/scripts/olaf-spec.sh"; [ -f "$SP" ] || SP="$(dirname "${BASH_SOURCE[0]}")/olaf-spec.sh"
    if [ -f "$ROOT/.olaf/specs/.active" ] && [ -f "$SP" ]; then
        L="$(bash "$SP" status --hook --root "$ROOT" 2>/dev/null || true)"
        [ -n "$L" ] && echo "$L (betik: .olaf/scripts/olaf-spec.sh; spec'i tam okuma)"
    fi
    exit 0
fi

if [ "$HOOK" = prompt ]; then
    [ "$LIMIT" -gt 0 ] || exit 0
    INPUT="$(cat)"
    TP="$(printf '%s' "$INPUT" | grep -o '"transcript_path" *: *"[^"]*"' | head -n 1 | sed 's/.*: *"//; s/"$//; s/\\\\/\\/g')"
    SID="$(printf '%s' "$INPUT" | grep -o '"session_id" *: *"[^"]*"' | head -n 1 | sed 's/.*: *"//; s/"$//')"
    [ -n "$TP" ] && [ -f "$TP" ] || exit 0
    TOK="$(context_tokens "$TP")"
    STATE="$MEM/.budget-state"
    LEVEL=0; LAST=0
    if [ -f "$STATE" ]; then
        read -r s_sid s_level s_last < "$STATE" || true
        if [ "$s_sid" = "${SID:-x}" ]; then LEVEL="${s_level:-0}"; LAST="${s_last:-0}"; fi
    fi
    NEW="$LEVEL"
    if [ "$TOK" -lt "$WARN" ]; then
        NEW=0   # /compact veya /clear sonrası seviye sıfırlanır
    elif [ "$TOK" -lt "$LIMIT" ]; then
        if [ "$LEVEL" -lt 1 ]; then
            echo "[olaf-budget] Bu sohbetin bağlamı ~$(kfmt "$TOK") token (sınır $(kfmt "$LIMIT")). Yeni büyük bir işe başlamadan önce mevcut işi toparla; sınırda oturum devri yapılacak."
            NEW=1; LAST="$TOK"
        fi
    else
        if [ "$LEVEL" -lt 2 ] || [ "$TOK" -ge $((LAST + 25000)) ]; then
            echo "[olaf-budget] Bağlam ~$(kfmt "$TOK") token, sınır $(kfmt "$LIMIT") aşıldı. Kullanıcının bu mesajını yanıtla, ardından oturum devrini yap: .olaf/rules/context-budget.md 'Oturum devri' adımlarıyla .olaf/memory/handover.md yaz (en fazla 300 kelime) ve kullanıcıya yeni sohbet açmasını öner (Claude Code: /clear). Devir yeni oturumda otomatik yüklenir."
            NEW=2; LAST="$TOK"
        fi
    fi
    if [ -d "$MEM" ] && { [ "$NEW" != "$LEVEL" ] || [ "$NEW" -gt 0 ]; }; then
        printf '%s %s %s\n' "${SID:-x}" "$NEW" "$LAST" > "$STATE"
    fi
    exit 0
fi

# Rapor modu
if [ -z "$TRANSCRIPT" ]; then
    D="$(claude_dir)"
    # shellcheck disable=SC2012
    [ -d "$D" ] && TRANSCRIPT="$(ls -t "$D"/*.jsonl 2>/dev/null | head -n 1)"
fi
if [ "$LIMIT" -gt 0 ]; then
    echo "Bütçe: sınır $LIMIT token, uyarı %$WARN_PCT ($WARN token)  [.olaf/config: budget.limit / budget.warn]"
else
    echo "Bütçe: kapalı (budget.limit=0)"
fi
if [ -z "$TRANSCRIPT" ] || [ ! -f "$TRANSCRIPT" ]; then
    echo "Claude Code oturum kaydı bulunamadı. Diğer IDE'lerde bağlam uyarısını IDE gösterir; yaklaşık 40 mesajda /context-handover yapın."
    exit 0
fi
TOK="$(context_tokens "$TRANSCRIPT")"
echo "Son oturum: $(basename "$TRANSCRIPT" .jsonl)"
if [ "$LIMIT" -gt 0 ]; then
    PCT=$((TOK * 100 / LIMIT))
    STATUS="✓ bütçe içinde"
    [ "$TOK" -ge "$WARN" ] && STATUS="⚠️  uyarı eşiği geçildi"
    [ "$TOK" -ge "$LIMIT" ] && STATUS="⚠️  sınır aşıldı: /context-handover ve yeni sohbet"
    echo "Bağlam: $TOK token (%$PCT)  $STATUS"
else
    echo "Bağlam: $TOK token"
fi
exit 0
