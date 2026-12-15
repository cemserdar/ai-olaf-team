#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Projeler Arası Ortak Bilgi (olaf-knowledge)
# ==============================================================================
# Bir projede öğrenilen ve başka projelerde de işe yarayacak dersleri proje
# dışında, kullanıcının ana klasöründe saklar: ~/.olaf/knowledge/<konu>.md
# (OLAF_HOME ile değiştirilebilir). Proje kapansa da bilgi kalır.
# Dosyalar "## KEY: <anahtar>" bölümlerinden oluşur; ajan tam dosyayı değil
# yalnızca aradığı bölümü okur (az token).
#
# Kullanım:  olaf-knowledge <komut> ...
#   search  <kelime...>                 bölümlerde ara (tüm kelimeler; en çok 10 sonuç)
#   get     <konu> [anahtar]            bölümü yazdır (anahtar yoksa anahtar listesi)
#   add     <konu> <anahtar> --text "…" [--tags a,b]   ekle / güncelle
#   promote <ajan> <bölüm> [--topic konu] [--key anahtar]
#           projedeki .olaf/learned-skills/<ajan>-skills.md bölümünü ortak bilgiye kopyalar
#   list                                konular ve bölüm sayıları
#   rm      <konu> <anahtar>            bölümü sil
#   Ortak: [--root <proje>] (promote ve kaynak etiketi için)
# ==============================================================================
set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KDIR="${OLAF_HOME:-$HOME/.olaf}/knowledge"
CMD="${1:-}"; [ $# -gt 0 ] && shift
POS=(); TEXT=""; TEXT_SET=false; TAGS=""; TOPIC=""; KEY=""; ROOT=""
while [ $# -gt 0 ]; do
    case "$1" in
        --text) TEXT="$2"; TEXT_SET=true; shift 2 ;;
        --tags) TAGS="$2"; shift 2 ;;
        --topic) TOPIC="$2"; shift 2 ;;
        --key) KEY="$2"; shift 2 ;;
        --root) ROOT="$2"; shift 2 ;;
        -h|--help) sed -n 2,22p "$0"; exit 0 ;;
        -*) echo "Bilinmeyen parametre: $1" >&2; exit 2 ;;
        *) POS+=("$1"); shift ;;
    esac
done

slug() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -d '@' | sed -e 's/[[:space:]]\{1,\}/-/g' -e 's/[^a-z0-9._-]//g'; }
need() { if [ -z "$1" ]; then echo "HATA: $2 gerekli." >&2; exit 2; fi; }

# Proje kökü (yalnızca promote ve kaynak etiketi için; yoksa sorun değil)
if [ -z "$ROOT" ]; then
    if [ "$(basename "$(dirname "$SCRIPT_DIR")")" = ".olaf" ]; then
        ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
    else
        d="$(pwd)"
        while [ "$d" != "/" ] && [ ! -d "$d/.olaf" ]; do d="$(dirname "$d")"; done
        [ -d "$d/.olaf" ] && ROOT="$d"
    fi
fi
PROJECT="-"; [ -n "$ROOT" ] && PROJECT="$(basename "$ROOT")"

# Bölümü yazar: varsa eskisi silinir, yenisi dosyanın sonuna eklenir
write_section() {   # write_section <konu> <anahtar> <metin>
    local topic="$1" key="$2" body="$3" f tagpart=""
    mkdir -p "$KDIR"
    f="$KDIR/$topic.md"
    [ -f "$f" ] || printf '# %s\n' "$topic" > "$f"
    [ -n "$TAGS" ] && tagpart=" · etiket: $TAGS"
    awk -v k="## KEY: $key" '
        /^## KEY: / { skip = ($0 == k) }
        !skip { L[++n] = $0 }
        END { while (n > 0 && L[n] ~ /^[ \t]*$/) n--; for (i = 1; i <= n; i++) print L[i] }' "$f" > "$f.olaf-tmp"
    {
        cat "$f.olaf-tmp"
        printf '\n## KEY: %s\n<!-- kaynak: %s · %s%s -->\n' "$key" "$PROJECT" "$(date +%Y-%m-%d)" "$tagpart"
        printf '%s\n' "$body" | awk '{L[++n]=$0} END {while (n > 0 && L[n] ~ /^[ \t]*$/) n--; for (i = 1; i <= n; i++) print L[i]}'
    } > "$f"
    rm -f "$f.olaf-tmp"
    echo "✓ $topic/$key kaydedildi ($f)"
}

# Bir dosyadan bölüm gövdesini (başlık ve kaynak satırı hariç) yazdırır
section_body() {   # section_body <dosya> <anahtar>
    awk -v k="## KEY: $2" '
        /^## KEY: / { on = ($0 == k); if (on) found = 1; next }
        on && /^<!-- (kaynak|updated):/ { next }
        on { L[++n] = $0 }
        END { while (n > 0 && L[n] ~ /^[ \t]*$/) n--; s = 1; while (s <= n && L[s] ~ /^[ \t]*$/) s++
              for (i = s; i <= n; i++) print L[i]; exit (found ? 0 : 1) }' "$1"
}

case "$CMD" in
    search)
        need "${POS[*]}" "Arama kelimesi"
        [ -d "$KDIR" ] || { echo "Ortak bilgi yok ($KDIR)."; exit 0; }
        set -- "$KDIR"/*.md
        [ -f "$1" ] || { echo "Ortak bilgi yok ($KDIR)."; exit 0; }
        awk -v q="$(printf '%s' "${POS[*]}" | tr '[:upper:]' '[:lower:]')" '
            function flush(   i, ok, w, first) {
                if (key == "") return
                ok = 1; for (i = 1; i <= nw; i++) if (index(buf, W[i]) == 0) ok = 0
                if (ok) { hits++; if (hits <= 10) {
                    first = summary; if (length(first) > 120) first = substr(first, 1, 117) "..."
                    printf "%s/%s: %s\n", topic, key, first } }
                key = ""
            }
            BEGIN { nw = split(q, W, /[ \t]+/) }
            FNR == 1 { flush(); topic = FILENAME; sub(/.*\//, "", topic); sub(/\.md$/, "", topic) }
            /^## KEY: / { flush(); key = substr($0, 9); buf = tolower(topic " " key); summary = ""; next }
            key != "" { buf = buf " " tolower($0)
                        if (summary == "" && $0 !~ /^<!--/ && $0 !~ /^[ \t]*$/) { summary = $0; sub(/^[-*] +/, "", summary) } }
            END { flush(); if (hits == 0) print "Sonuç yok."; else if (hits > 10) printf "(+%d sonuç daha; aramayı daraltın)\n", hits - 10 }
        ' "$@"
        ;;
    get)
        need "${POS[0]:-}" "Konu"
        topic="$(slug "${POS[0]}")"; f="$KDIR/$topic.md"
        [ -f "$f" ] || { echo "HATA: '$topic' konusu yok." >&2; exit 1; }
        if [ -n "${POS[1]:-}" ]; then
            section_body "$f" "$(slug "${POS[1]}")" || { echo "HATA: '$topic/${POS[1]}' bölümü yok." >&2; exit 1; }
        else
            echo "$topic: $(sed -n 's/^## KEY: //p' "$f" | tr '\n' ' ' | sed 's/ $//')"
        fi
        ;;
    add)
        need "${POS[0]:-}" "Konu"; need "${POS[1]:-}" "Anahtar"
        [ "$TEXT_SET" = true ] || { echo "HATA: --text gerekli." >&2; exit 2; }
        need "$TEXT" "--text"
        write_section "$(slug "${POS[0]}")" "$(slug "${POS[1]}")" "$TEXT"
        ;;
    promote)
        need "${POS[0]:-}" "Ajan"; need "${POS[1]:-}" "Bölüm"
        [ -n "$ROOT" ] || { echo "HATA: proje bulunamadı (--root verin)." >&2; exit 2; }
        agent="$(slug "${POS[0]}")"; sec="$(slug "${POS[1]}")"
        src="$ROOT/.olaf/learned-skills/$agent-skills.md"
        [ -f "$src" ] || { echo "HATA: $src yok." >&2; exit 1; }
        body="$(section_body "$src" "$sec")" || { echo "HATA: $src içinde '$sec' bölümü yok." >&2; exit 1; }
        [ -n "$body" ] || { echo "HATA: '$sec' bölümü boş." >&2; exit 1; }
        [ -n "$TOPIC" ] || TOPIC="$agent"
        [ -n "$KEY" ] || KEY="$PROJECT-$sec"
        write_section "$(slug "$TOPIC")" "$(slug "$KEY")" "$body"
        ;;
    list)
        [ -d "$KDIR" ] || { echo "Ortak bilgi yok ($KDIR)."; exit 0; }
        found=false
        for f in "$KDIR"/*.md; do
            [ -f "$f" ] || continue; found=true
            printf '%s (%s bölüm)\n' "$(basename "$f" .md)" "$(grep -c '^## KEY: ' "$f" || true)"
        done
        [ "$found" = true ] || echo "Ortak bilgi yok ($KDIR)."
        ;;
    rm)
        need "${POS[0]:-}" "Konu"; need "${POS[1]:-}" "Anahtar"
        topic="$(slug "${POS[0]}")"; key="$(slug "${POS[1]}")"; f="$KDIR/$topic.md"
        { [ -f "$f" ] && grep -qx "## KEY: $key" "$f"; } || { echo "HATA: '$topic/$key' yok." >&2; exit 1; }
        awk -v k="## KEY: $key" '
            /^## KEY: / { skip = ($0 == k) }
            !skip { L[++n] = $0 }
            END { while (n > 0 && L[n] ~ /^[ \t]*$/) n--; for (i = 1; i <= n; i++) print L[i] }' "$f" > "$f.olaf-tmp"
        mv "$f.olaf-tmp" "$f"
        if ! grep -q '^## KEY: ' "$f"; then rm -f "$f"; fi
        echo "✓ $topic/$key silindi"
        ;;
    ""|help) sed -n 2,22p "$0" ;;
    *) echo "Bilinmeyen komut: $CMD" >&2; exit 2 ;;
esac
