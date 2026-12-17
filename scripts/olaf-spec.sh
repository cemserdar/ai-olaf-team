#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Spec ile geliştirme (olaf-spec)
# ==============================================================================
# Her iş .olaf/specs/<ad>/ altında requirements.md, design.md, tasks.md ve
# decisions.md ile yazılır. Bölümlerin kimliği vardır (R-01, D-api, T-03, K-01);
# ajan bağlamı koptuğunda spec'in tamamını değil yalnızca görevini okur.
#
# Kullanım:  .olaf/scripts/olaf-spec.sh <komut> [seçenekler]
#   new <ad> [--goal "…"]          yeni spec (şablonlar) ve aktif yap
#   use <ad>                       aktif spec'i değiştir
#   status [--all] [--hook]        tek satır durum (--hook: spec yoksa sessiz)
#   show --task T-03               görev + bağlı R/D bölümleri + ilgili kararlar
#   show <R-02|R-02.1|D-api|T-03>  tek bölüm;  show --criteria  kabul kriterleri
#   show --full <requirements|design|tasks|decisions>   tam dosya (yalnızca yazarken)
#   check                          izlenebilirlik, kırık referans, boyut, onay sonrası değişiklik
#   approve [requirements|design|tasks|all]   aşamayı onayla (varsayılan: sıradaki)
#   gate                           kod yazılabilir mi (görevler onaylı ve değişiklik yok)
#   start T-03 | verify T-03 | done T-03 --note "…"   görev akışı
#   amend <R-02|D-api> [--note "…"]   değişiklik: bağlı görevler "Gözden geçir"
#   board                          görevleri active-sprint görev panosuna ekler
#   close                          tüm görevler bitti ve kriterler doğrulandıysa kapatır
#   archive                        kapatılan spec'leri .olaf/specs/archive/ altına taşır
#   export                         aktif spec'i docs/specs/<ad>/ altına kopyalar (git'e girer)
#   Ortak: [--spec <ad>] [--root <proje>]
# Çıkış kodları: 0 tamam, 1 check sorunu, 2 kullanım hatası, 4 sıra/koşul hatası,
#                5 kapı kapalı (koda geçme), 6 doğrulama komutu başarısız
# ==============================================================================
set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CMD="${1:-}"; [ $# -gt 0 ] && shift
ARG=""; GOAL=""; NOTE=""; ROOT=""; SPEC=""; TASK=""; FULL=""; ALL=false; HOOK=false; CRIT=false
while [ $# -gt 0 ]; do
    case "$1" in
        --goal) GOAL="$2"; shift 2 ;;
        --note) NOTE="$2"; shift 2 ;;
        --root) ROOT="$2"; shift 2 ;;
        --spec) SPEC="$2"; shift 2 ;;
        --task) TASK="$2"; shift 2 ;;
        --full) FULL="$2"; shift 2 ;;
        --criteria) CRIT=true; shift ;;
        --all) ALL=true; shift ;;
        --hook) HOOK=true; shift ;;
        -h|--help) sed -n 2,27p "$0"; exit 0 ;;
        -*) echo "Bilinmeyen parametre: $1" >&2; exit 2 ;;
        *) if [ -z "$ARG" ]; then ARG="$1"; shift; else echo "Fazla argüman: $1" >&2; exit 2; fi ;;
    esac
done
case "$CMD" in
    new|use|status|show|check|approve|gate|start|verify|done|amend|board|close|archive|export) ;;
    ""|-h|--help|help) sed -n 2,27p "$0"; exit 0 ;;
    *) echo "Bilinmeyen komut: $CMD" >&2; exit 2 ;;
esac

# Proje kökü: --root > betik .olaf/scripts içindeyse ../.. > yukarı doğru .olaf arayışı
if [ -z "$ROOT" ]; then
    if [ "$(basename "$(dirname "$SCRIPT_DIR")")" = ".olaf" ]; then
        ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
    else
        d="$(pwd)"
        while [ "$d" != "/" ] && [ ! -d "$d/.olaf" ]; do d="$(dirname "$d")"; done
        ROOT="$d"
    fi
fi
if [ ! -d "$ROOT/.olaf" ]; then
    $HOOK && exit 0
    echo "HATA: $ROOT/.olaf bulunamadı (önce olaf-init)." >&2; exit 2
fi
SPECS="$ROOT/.olaf/specs"
TODAY="$(date +%Y-%m-%d)"
PLACEHOLDER='<(kullanıcının yapabildiği şey|ne|neden|koşul|davranış|tablo/entity[^>]*|yapılacak iş|yazılabilecek dosyalar|test komutu ya da manuel|ne olunca bitmiş sayılır)>'
STAGES="taslak gereksinim-onaylı tasarım-onaylı görev-onaylı uygulamada doğrulandı"

die() { echo "HATA: $2" >&2; exit "$1"; }
# grep -q pipefail altında üreticiyi erken keser (SIGPIPE); has girdinin tamamını okur
has() { grep "$@" >/dev/null; }
stage_no() { local i=0 s; for s in $STAGES; do [ "$s" = "$1" ] && { echo "$i"; return; }; i=$((i + 1)); done; echo 0; }
upper_id() { local s; s="$(printf '%s' "$1" | tr -d '`[:space:]')"; printf '%s%s' "$(printf '%s' "${s:0:1}" | tr '[:lower:]' '[:upper:]')" "${s:1}"; }

# ---------------------------------------------------------------- aktif spec
if [ -z "$SPEC" ] && [ "$CMD" != new ] && [ "$CMD" != use ] && [ "$CMD" != archive ] && [ -f "$SPECS/.active" ]; then
    SPEC="$(head -n 1 "$SPECS/.active" | tr -d '\r[:space:]')"
fi
need_spec() {
    if [ -z "$SPEC" ]; then
        $HOOK && exit 0
        die 2 "aktif spec yok. Yeni: olaf-spec new <ad>  ·  var olanlar: olaf-spec status --all"
    fi
    DIR="$SPECS/$SPEC"
    if [ ! -d "$DIR" ]; then $HOOK && exit 0; die 2 "spec bulunamadı: $SPEC"; fi
    REQ="$DIR/requirements.md"; DES="$DIR/design.md"; TSK="$DIR/tasks.md"; DEC="$DIR/decisions.md"; IDX="$DIR/_index.md"
}

# --------------------------------------------------------------- dosya yardımcıları
# Bölüm listesi: "ID<TAB>başlangıç<TAB>bitiş" (bitiş: sonraki başlıktan önceki satır)
sec_list() {
    [ -f "$1" ] || return 0
    awk '
        { sub(/\r$/, "") }
        /^#{1,3}[ \t]/ {
            if (id != "") print id "\t" s "\t" NR - 1
            id = ""
            if (match($0, /^###[ \t]+(R-[0-9]+|D-[A-Za-z0-9_-]+|T-[0-9]+)([: \t]|$)/)) {
                t = $0; sub(/^###[ \t]+/, "", t); sub(/[: \t].*$/, "", t); id = t; s = NR
            }
        }
        END { if (id != "") print id "\t" s "\t" NR }
    ' "$1"
}
file_of() {
    case "$1" in R-*) echo "$REQ" ;; D-*) echo "$DES" ;; T-*) echo "$TSK" ;; K-*) echo "$DEC" ;; esac
}
# Bölüm metni (sondaki boş satırlar olmadan)
sec_text() {
    local f row
    f="$(file_of "$1")"; [ -f "$f" ] || return 1
    row="$(sec_list "$f" | awk -F'\t' -v id="$1" '$1 == id { print $2 " " $3; exit }')"
    [ -n "$row" ] || return 1
    # shellcheck disable=SC2086
    set -- $row
    sed -n "${1},${2}p" "$f" | sed 's/\r$//' | awk '{ a[NR] = $0 } END { n = NR; while (n > 0 && a[n] ~ /^[ \t]*$/) n--; for (i = 1; i <= n; i++) print a[i] }'
}
ids_of() { sec_list "$1" | cut -f1; }
# Görev alanı: "- Alan: değer"
field() { sec_text "$1" 2>/dev/null | awk -v k="$2" 'index($0, "- " k ":") == 1 { v = substr($0, length(k) + 4); sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v); print v; exit }'; }
title_of() { sec_text "$1" 2>/dev/null | head -n 1 | sed -E 's/^###[ \t]+[^: \t]+:?[ \t]*//'; }
refs_of() { field "$1" "$2" | tr ',;' '\n\n' | sed 's/[`[:space:]]//g' | grep -E '^[RDT]-' || true; }

# Görev alanını değiştir (yoksa son "- X:" satırının arkasına ekle)
set_field() {
    local id="$1" key="$2" val="$3" row
    row="$(sec_list "$TSK" | awk -F'\t' -v id="$id" '$1 == id { print $2 " " $3; exit }')"
    [ -n "$row" ] || die 2 "görev bulunamadı: $id"
    awk -v s="${row% *}" -v e="${row#* }" -v k="$key" -v v="$val" '
        { lines[NR] = $0 }
        END {
            hit = 0; last = 0
            for (i = s; i <= e; i++) {
                if (index(lines[i], "- " k ":") == 1) { lines[i] = "- " k ": " v; hit = 1 }
                if (lines[i] ~ /^- [^:]+:/) last = i
            }
            for (i = 1; i <= NR; i++) {
                print lines[i]
                if (!hit && i == (last ? last : s)) print "- " k ": " v
            }
        }
    ' "$TSK" > "$TSK.olaf-tmp" && mv "$TSK.olaf-tmp" "$TSK"
}

idx_get() { [ -f "$IDX" ] && awk -v k="$1" 'index($0, "- " k ":") == 1 { v = substr($0, length(k) + 4); sub(/^[ \t]+/, "", v); sub(/\r$/, "", v); print v; exit }' "$IDX"; }
idx_set() {
    awk -v k="$1" -v v="$2" '
        index($0, "- " k ":") == 1 { print "- " k ": " v; hit = 1; next }
        { print }
        END { if (!hit) print "- " k ": " v }
    ' "$IDX" > "$IDX.olaf-tmp" && mv "$IDX.olaf-tmp" "$IDX"
}

sha12() {
    if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -c1-12
    else shasum -a 256 | cut -c1-12; fi
}
# Bölüm parmak izi (görevlerde Durum ve Sonuç satırları hariç: ilerleme onayı bozmaz)
sec_hash() { sec_text "$1" | sed 's/[ \t]*$//' | grep -vE '^- (Durum|Sonuç):' | sha12; }
approved_file() { echo "$DIR/.approved-$1"; }
write_approved() {
    local f="$1" name="$2" id out=""
    for id in $(ids_of "$f"); do out="$out$id $(sec_hash "$id")"$'\n'; done
    printf '%s' "$out" > "$(approved_file "$name")"
}
# Onaydan sonra değişen bölümler: "R-02 değişti" / "R-05 yeni" / "R-03 silindi"
drift() {
    local f="$1" name="$2" af id h old
    af="$(approved_file "$name")"; [ -f "$af" ] || return 0
    for id in $(ids_of "$f"); do
        old="$(awk -v id="$id" '$1 == id { print $2; exit }' "$af")"
        if [ -z "$old" ]; then echo "$id yeni"
        else h="$(sec_hash "$id")"; [ "$h" = "$old" ] || echo "$id değişti"; fi
    done
    while read -r id _; do
        [ -n "$id" ] || continue
        ids_of "$f" | has -x "$id" || echo "$id silindi"
    done < "$af"
}
all_drift() {
    { drift "$REQ" requirements; drift "$DES" design; drift "$TSK" tasks; } | paste -sd, - | sed 's/,/, /g'
}

words() { sec_text "$1" | awk '{ n += NF } END { print n + 0 }'; }
is_done() { case "$1" in Tamamland*|Bitti*|BİTTİ*|Done*|done*) return 0 ;; *) return 1 ;; esac; }

# Sıradaki görev: Sürüyor olan aktif görev, yoksa bağımlılıkları bitmiş ilk bekleyen görev
next_task() {
    local act st t dep ok
    act="$(idx_get "Aktif görev")"
    if [ -n "$act" ] && [ "$act" != "-" ]; then
        st="$(field "$act" Durum)"; case "$st" in Sür*) echo "$act"; return ;; esac
    fi
    for t in $(ids_of "$TSK"); do
        st="$(field "$t" Durum)"
        is_done "$st" && continue
        case "$st" in Bloke*|Gözden*) continue ;; esac
        ok=1
        for dep in $(refs_of "$t" Bağımlılık); do
            is_done "$(field "$dep" Durum)" || ok=0
        done
        [ "$ok" = 1 ] && { echo "$t"; return; }
    done
}
count_tasks() {
    local t n=0 d=0
    for t in $(ids_of "$TSK"); do n=$((n + 1)); is_done "$(field "$t" Durum)" && d=$((d + 1)); done
    echo "$d/$n"
}

status_line() {
    local st nt ag dr line
    st="$(idx_get Aşama)"; [ -n "$st" ] || st="taslak"
    line="[olaf-spec] $SPEC · $st"
    case "$st" in
        taslak) line="$line · sıradaki: gereksinimler (@ba) ve onay · koda geçme" ;;
        gereksinim-onaylı) line="$line · sıradaki: tasarım (@architect) ve onay · koda geçme" ;;
        tasarım-onaylı) line="$line · sıradaki: görevler (@pm) ve onay · koda geçme" ;;
        doğrulandı) line="$line · kapatıldı (arşiv: /olaf-compact)" ;;
        *)
            nt="$(next_task)"
            line="$line · görevler $(count_tasks)"
            if [ -n "$nt" ]; then
                ag="$(field "$nt" Ajan)"
                line="$line · sıradaki $nt${ag:+ ($ag)} · oku: olaf-spec show --task $nt"
            elif [ -n "$(for t in $(ids_of "$TSK"); do case "$(field "$t" Durum)" in Gözden*) echo "$t" ;; esac; done)" ]; then
                line="$line · görevler değişiklik onayı bekliyor (olaf-spec check)"
            else
                line="$line · açık görev yok (kapanış: olaf-spec close)"
            fi ;;
    esac
    dr="$(all_drift)"
    [ -n "$dr" ] && line="$line · ⚠ onaydan sonra: $dr"
    [ -n "$(idx_get 'Bekleyen değişiklik')" ] && [ "$(idx_get 'Bekleyen değişiklik')" != "-" ] && line="$line · bekleyen değişiklik: $(idx_get 'Bekleyen değişiklik')"
    echo "$line"
}

# ---------------------------------------------------------------------- komutlar
cmd_new() {
    [ -n "$ARG" ] || die 2 "spec adı gerekli: olaf-spec new <ad>"
    printf '%s' "$ARG" | has -E '^[a-z0-9][a-z0-9-]{0,40}$' || die 2 "spec adı küçük harf, rakam ve '-' olmalı (ör. sifre-sifirlama)."
    SPEC="$ARG"; DIR="$SPECS/$SPEC"
    [ -e "$DIR" ] && die 4 "spec zaten var: $SPEC (aktif yapmak için: olaf-spec use $SPEC)"
    local tpl n src
    tpl="$ROOT/.olaf/templates"; [ -f "$tpl/spec-tasks-template.md" ] || tpl="$SCRIPT_DIR/../templates"
    [ -f "$tpl/spec-tasks-template.md" ] || die 2 "spec şablonları bulunamadı (olaf-update çalıştırın)."
    mkdir -p "$DIR"
    for n in requirements design tasks decisions; do
        src="$tpl/spec-$n-template.md"
        awk -v name="$SPEC" -v goal="${GOAL:--}" '{ gsub(/\{\{SPEC_NAME\}\}/, name); gsub(/\{\{SPEC_GOAL\}\}/, goal); sub(/\r$/, ""); print }' "$src" > "$DIR/$n.md"
    done
    printf '# SPEC: %s\n- Amaç: %s\n- Aşama: taslak\n- Aktif görev: -\n- Onay gereksinim: -\n- Onay tasarım: -\n- Onay görevler: -\n- Bekleyen değişiklik: -\n- Oluşturuldu: %s\n' \
        "$SPEC" "${GOAL:--}" "$TODAY" > "$DIR/_index.md"
    printf '%s\n' "$SPEC" > "$SPECS/.active"
    echo "✓ spec oluşturuldu: .olaf/specs/$SPEC/ (aktif). Sıradaki: @ba requirements.md yazar, sonra kullanıcı onayı."
}

cmd_use() {
    [ -n "$ARG" ] || die 2 "spec adı gerekli."
    [ -d "$SPECS/$ARG" ] || die 2 "spec bulunamadı: $ARG"
    printf '%s\n' "$ARG" > "$SPECS/.active"; SPEC="$ARG"; need_spec; status_line
}

cmd_status() {
    if $ALL; then
        local d n act=""
        [ -f "$SPECS/.active" ] && act="$(head -n 1 "$SPECS/.active" | tr -d '\r[:space:]')"
        n=0
        for d in "$SPECS"/*/; do
            [ -f "$d/_index.md" ] || continue
            SPEC="$(basename "$d")"; need_spec; n=$((n + 1))
            if [ "$SPEC" = "$act" ]; then printf '* '; else printf '  '; fi
            status_line | sed 's/^\[olaf-spec\] //'
        done
        [ "$n" -gt 0 ] || echo "Spec yok. Yeni: olaf-spec new <ad>"
        return
    fi
    need_spec
    if $HOOK && [ "$(idx_get Aşama)" = doğrulandı ]; then exit 0; fi
    status_line
}

print_sec() { echo; sec_text "$1" | sed -E '1s/^###/##/'; }

cmd_show() {
    need_spec
    if [ -n "$FULL" ]; then
        case "$FULL" in requirements|design|tasks|decisions) cat "$DIR/$FULL.md" ;; *) die 2 "--full requirements|design|tasks|decisions" ;; esac
        return
    fi
    if $CRIT; then
        local id
        for id in $(ids_of "$REQ"); do
            echo "$(sec_text "$id" | head -n 1 | sed -E 's/^###/##/')"
            sec_text "$id" | grep -E "^- $id\.[0-9]+:" || echo "(kabul kriteri yok)"
        done
        return
    fi
    [ -n "$TASK" ] || [ -n "$ARG" ] || die 2 "show --task T-03 | show <R-02|R-02.1|D-api|T-03|K-01> | show --criteria | show --full <dosya>"
    if [ -z "$TASK" ]; then
        local id; id="$(upper_id "$ARG")"
        case "$id" in
            K-*) grep -E "^- $id:" "$DEC" 2>/dev/null || die 2 "karar bulunamadı: $id" ;;
            R-*.*) sec_text "${id%%.*}" | head -n 1 | sed -E 's/^###/##/' || die 2 "bulunamadı: $id"
                   sec_text "${id%%.*}" | grep -E "^- ${id//./\\.}:" || die 2 "kriter bulunamadı: $id" ;;
            *) sec_text "$id" | sed -E '1s/^###/##/' || die 2 "bölüm bulunamadı: $id" ;;
        esac
        return
    fi
    local t r refs="" k st rest
    t="$(upper_id "$TASK")"
    sec_text "$t" >/dev/null 2>&1 || die 2 "görev bulunamadı: $t"
    st="$(idx_get Aşama)"
    echo "# $SPEC / $t (aşama: ${st:-taslak})"
    print_sec "$t"
    local short=""
    for r in $(refs_of "$t" Bağlı); do
        if ! sec_text "$r" >/dev/null 2>&1; then echo; echo "## $r: (bulunamadı: olaf-spec check)"; continue; fi
        refs="$refs $r"
        case "$r" in
            R-*)   # Gereksinimde yalnızca başlık ve kabul kriterleri; açıklama metni istenirse ayrıca okunur
                echo; sec_text "$r" | head -n 1 | sed -E 's/^###/##/'
                sec_text "$r" | grep -E "^- $r\.[0-9]+:" || true
                [ "$(sec_text "$r" | sed 1d | grep -cvE "^- $r\.[0-9]+:|^[[:space:]]*$" || true)" -gt 0 ] && short="$short, $r" ;;
            *) print_sec "$r" ;;
        esac
    done
    # İlgili kararlar: görevi ya da bağlı bölümlerden birini anan K satırları
    if [ -f "$DEC" ]; then
        k="$(grep -E '^- K-[0-9]+:' "$DEC" | sed 's/\r$//' | while IFS= read -r line; do
                for r in $t $refs; do
                    if printf '%s' "$line" | has -E "(^|[^A-Za-z0-9_-])$r([^A-Za-z0-9_.-]|$)"; then echo "$line"; break; fi
                done
             done)"
        [ -n "$k" ] && { echo; echo "## Kararlar"; echo "$k"; }
    fi
    rest="$( { ids_of "$REQ"; ids_of "$DES"; } | while read -r r; do
                case " $refs " in *" $r "*) ;; *) printf '%s, ' "$r" ;; esac
             done | sed 's/, $//')"
    echo
    if [ -n "$rest" ]; then echo "(okunmadı: $rest · gerekirse yalnızca birini: olaf-spec show <ID>)"; fi
    if [ -n "$short" ]; then echo "(yalnızca kriterler gösterildi: ${short#, } · açıklaması: olaf-spec show <R>)"; fi
}

# check: sorunları ve uyarıları toplar; ERR > 0 ise çıkış 1
cmd_check() {
    need_spec
    local errs="" warns="" id n r t dup st cov
    add_err() { errs="$errs  ✗ $1"$'\n'; }
    add_warn() { warns="$warns  ⚠ $1"$'\n'; }
    for f in "$REQ" "$DES" "$TSK"; do
        for id in $(ids_of "$f"); do
            sec_text "$id" | has -E "$PLACEHOLDER" && add_err "$id: şablon metni duruyor (<…> alanlarını doldur)"
        done
        dup="$(ids_of "$f" | sort | uniq -d | paste -sd, -)"
        [ -n "$dup" ] && add_err "$(basename "$f"): aynı kimlik birden fazla: $dup"
    done
    st="$(stage_no "$(idx_get Aşama)")"
    [ -n "$(ids_of "$REQ")" ] || add_err "requirements.md: hiç R bölümü yok"
    for id in $(ids_of "$REQ"); do
        sec_text "$id" | has -E "^- $id\.[0-9]+:" || add_err "$id: kabul kriteri yok (- $id.1: … OLDUĞUNDA … YAPMALI)"
        n="$(words "$id")"; [ "$n" -le 150 ] || add_warn "$id: $n kelime (sınır 150)"
    done
    if [ "$st" -ge 1 ]; then [ -n "$(ids_of "$DES")" ] || add_err "design.md: hiç D bölümü yok"; fi
    for id in $(ids_of "$DES"); do
        n="$(words "$id")"; [ "$n" -le 400 ] || add_warn "$id: $n kelime (sınır 400)"
    done
    if [ "$st" -ge 2 ]; then [ -n "$(ids_of "$TSK")" ] || add_err "tasks.md: hiç T bölümü yok"; fi
    for t in $(ids_of "$TSK"); do
        [ -n "$(refs_of "$t" Bağlı | grep '^R-')" ] || add_err "$t: hiçbir gereksinime bağlı değil (- Bağlı: R-…)"
        for r in $(refs_of "$t" Bağlı) $(refs_of "$t" Bağımlılık); do
            sec_text "$r" >/dev/null 2>&1 || add_err "$t: kırık referans $r"
        done
        [ -n "$(field "$t" Doğrulama)" ] || add_warn "$t: Doğrulama alanı yok (komut ya da manuel)"
        n="$(words "$t")"; [ "$n" -le 120 ] || add_warn "$t: $n kelime (sınır 120)"
        # show --task maliyeti (görev + bağlı bölümler, ~3,2 bayt = 1 token)
        n=0; for r in "$t" $(refs_of "$t" Bağlı); do n=$((n + $(sec_text "$r" 2>/dev/null | wc -c))); done
        n=$(( (n * 10 + 16) / 32 )); [ "$n" -le 800 ] || add_warn "$t: show --task ~$n token (hedef 800): görevi böl ya da daha az bölüme bağla"
    done
    if [ -n "$(ids_of "$TSK")" ]; then
        cov="$(for t in $(ids_of "$TSK"); do refs_of "$t" Bağlı; done | sort -u)"
        for id in $(ids_of "$REQ"); do
            printf '%s\n' "$cov" | has -x "$id" || add_err "$id: hiçbir görev karşılamıyor"
        done
    fi
    local d; d="$(all_drift)"
    [ -n "$d" ] && add_err "onaydan sonra değişti: $d (yalnızca bunları kullanıcıya göster, sonra olaf-spec approve)"
    if [ -n "$errs" ]; then
        printf 'check %s: %s sorun\n%s%s' "$SPEC" "$(printf '%s' "$errs" | grep -c '✗')" "$errs" "$warns"
        exit 1
    fi
    printf '✓ check %s: sorun yok (%s R, %s D, %s T)\n%s' "$SPEC" \
        "$(ids_of "$REQ" | grep -c . || true)" "$(ids_of "$DES" | grep -c . || true)" "$(ids_of "$TSK" | grep -c . || true)" "$warns"
}

# Onaylanmamış/değişmiş bölüm kontrolünü check'in sessiz hâliyle yapar
check_quiet() { ( cmd_check ) >/dev/null 2>&1; }

approve_one() {
    local what="$1" st; st="$(stage_no "$(idx_get Aşama)")"
    case "$what" in
        requirements)
            write_approved "$REQ" requirements; idx_set "Onay gereksinim" "$TODAY"
            [ "$st" -lt 1 ] && idx_set Aşama gereksinim-onaylı
            echo "✓ gereksinimler onaylandı ($(ids_of "$REQ" | paste -sd, - | sed 's/,/, /g'))" ;;
        design)
            [ -f "$(approved_file requirements)" ] || die 4 "önce gereksinimler onaylanmalı."
            [ -n "$(ids_of "$DES")" ] || die 1 "design.md: hiç D bölümü yok."
            write_approved "$DES" design; idx_set "Onay tasarım" "$TODAY"
            [ "$st" -lt 2 ] && idx_set Aşama tasarım-onaylı
            echo "✓ tasarım onaylandı ($(ids_of "$DES" | paste -sd, - | sed 's/,/, /g'))" ;;
        tasks)
            [ -f "$(approved_file design)" ] || die 4 "önce tasarım onaylanmalı."
            write_approved "$TSK" tasks; idx_set "Onay görevler" "$TODAY"
            [ "$st" -lt 3 ] && idx_set Aşama görev-onaylı
            echo "✓ görevler onaylandı ($(ids_of "$TSK" | grep -c .) görev). Ajanlar koda geçebilir: olaf-spec board ve olaf-spec start <T>" ;;
    esac
}

cmd_approve() {
    need_spec
    local what="$ARG" st t
    st="$(stage_no "$(idx_get Aşama)")"
    if [ -z "$what" ]; then
        case "$st" in 0) what=requirements ;; 1) what=design ;; 2) what=tasks ;; *)
            # Uygulama sırasında: yalnızca değişen dosyaları yeniden onayla
            what=""
            [ -n "$(drift "$REQ" requirements)" ] && what="$what requirements"
            [ -n "$(drift "$DES" design)" ] && what="$what design"
            [ -n "$(drift "$TSK" tasks)" ] && what="$what tasks"
            if [ -z "$what" ]; then
                case "$(idx_get 'Bekleyen değişiklik')" in ""|-) echo "Onay bekleyen değişiklik yok."; return ;; esac
                echo "✓ bekleyen değişiklik metin değişmeden onaylandı."
            fi ;;
        esac
    fi
    [ "$what" = all ] && what="requirements design tasks"
    for w in $what; do
        case "$w" in requirements|design|tasks) ;; *) die 2 "approve requirements|design|tasks|all" ;; esac
    done
    # Sıra: tasarım gereksinimden, görevler tasarımdan sonra onaylanır
    local prev=""
    for w in $what; do
        case "$w" in
            design) [ -f "$(approved_file requirements)" ] || [ "$prev" = requirements ] || die 4 "önce gereksinimler onaylanmalı." ;;
            tasks) [ -f "$(approved_file design)" ] || [ "$prev" = design ] || die 4 "önce tasarım onaylanmalı." ;;
        esac
        prev="$w"
    done
    # Onaydan önce check: yalnızca onaylanan dosyaların yapısal hataları engeller
    local out; out="$(cmd_check 2>&1)" || true
    for w in $what; do
        local pat
        case "$w" in requirements) pat='^  ✗ (R-|requirements)' ;; design) pat='^  ✗ (D-|design)' ;; tasks) pat='^  ✗ (T-|tasks|R-[0-9]+: hiçbir görev)' ;; esac
        if printf '%s\n' "$out" | has -E "$pat"; then
            printf '%s\n' "$out" | grep -E "$pat" >&2
            die 1 "$w onaylanamadı: önce yukarıdaki sorunları düzelt."
        fi
        approve_one "$w"
    done
    # Onaylanan değişiklik sonrası "Gözden geçir" görevleri yeniden beklemeye alınır
    if [ "$(stage_no "$(idx_get Aşama)")" -ge 3 ] && [ -z "$(all_drift)" ]; then
        for t in $(ids_of "$TSK"); do
            case "$(field "$t" Durum)" in Gözden*) set_field "$t" Durum Bekliyor ;; esac
        done
        idx_set "Bekleyen değişiklik" "-"
    fi
}

cmd_gate() {
    need_spec
    local st d; st="$(stage_no "$(idx_get Aşama)")"; d="$(all_drift)"
    if [ "$st" -lt 3 ]; then echo "✗ kapı kapalı: aşama $(idx_get Aşama). Görevler onaylanmadan kod yazılmaz." ; exit 5; fi
    if [ -n "$d" ]; then echo "✗ kapı kapalı: onaydan sonra değişti: $d. Kullanıcı onayı gerekli (olaf-spec approve)."; exit 5; fi
    echo "✓ kapı açık: $SPEC görevleri onaylı."
}

board_id() { printf '%s-%s' "$SPEC" "$1" | tr '[:lower:]' '[:upper:]'; }
board() {
    local b="$ROOT/.olaf/scripts/olaf-board.sh"; [ -f "$b" ] || b="$SCRIPT_DIR/olaf-board.sh"
    [ -f "$ROOT/.olaf/memory/active-sprint.md" ] && [ -f "$b" ] || return 0
    grep -q "$(board_id "$2")" "$ROOT/.olaf/memory/active-sprint.md" 2>/dev/null || return 0
    bash "$b" "$1" "$(board_id "$2")" "${@:3}" --root "$ROOT" >/dev/null 2>&1 || true
}

cmd_start() {
    need_spec
    local t; t="$(upper_id "$ARG")"; [ -n "$t" ] || die 2 "görev gerekli: olaf-spec start T-03"
    sec_text "$t" >/dev/null 2>&1 || die 2 "görev bulunamadı: $t"
    ( cmd_gate ) >/dev/null || { cmd_gate || true; exit 5; }
    case "$(field "$t" Durum)" in Gözden*) die 5 "$t değişiklik onayı bekliyor ($(idx_get 'Bekleyen değişiklik')): önce kullanıcı onayı (olaf-spec approve)." ;; esac
    local dep
    for dep in $(refs_of "$t" Bağımlılık); do
        is_done "$(field "$dep" Durum)" || die 4 "$t için önce $dep bitmeli."
    done
    set_field "$t" Durum Sürüyor
    idx_set "Aktif görev" "$t"; idx_set Aşama uygulamada
    board claim "$t" --agent "$(field "$t" Ajan | tr -d '@` ')"
    echo "✓ $t başladı. Bağlam: olaf-spec show --task $t"
}

finish_task() {
    local t="$1" result="$2" nt
    set_field "$t" Sonuç "$result"
    set_field "$t" Durum Tamamlandı
    board "done" "$t"
    nt="$(next_task)"
    idx_set "Aktif görev" "${nt:--}"
    echo "✓ $t tamamlandı.${nt:+ Sıradaki: $nt (olaf-spec show --task $nt)}"
    [ -n "$nt" ] || echo "Tüm görevler bitti: @qa kabul kriterlerini doğrulasın (olaf-spec show --criteria), sonra olaf-spec close."
}

short_head() { git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo "-"; }

cmd_verify() {
    need_spec
    local t cmd log rc; t="$(upper_id "$ARG")"; [ -n "$t" ] || die 2 "görev gerekli: olaf-spec verify T-03"
    sec_text "$t" >/dev/null 2>&1 || die 2 "görev bulunamadı: $t"
    ( cmd_gate ) >/dev/null || { cmd_gate || true; exit 5; }
    cmd="$(field "$t" Doğrulama)"
    case "$cmd" in ""|-|manuel*|Manuel*) die 4 "$t için doğrulama komutu yok: olaf-spec done $t --note \"nasıl doğrulandı\"" ;; esac
    log="$(mktemp)"
    set +e; ( cd "$ROOT" && bash -c "$cmd" ) > "$log" 2>&1; rc=$?; set -e
    if [ "$rc" -ne 0 ]; then
        echo "✗ $t doğrulanamadı: '$cmd' çıkış $rc. Son satırlar:"
        tail -n 15 "$log"; rm -f "$log"
        set_field "$t" Sonuç "✗ $TODAY $(short_head) ($cmd)"
        exit 6
    fi
    rm -f "$log"
    finish_task "$t" "✓ $TODAY $(short_head) ($cmd)"
}

cmd_done() {
    need_spec
    local t cmd; t="$(upper_id "$ARG")"; [ -n "$t" ] || die 2 "görev gerekli."
    sec_text "$t" >/dev/null 2>&1 || die 2 "görev bulunamadı: $t"
    ( cmd_gate ) >/dev/null || { cmd_gate || true; exit 5; }
    cmd="$(field "$t" Doğrulama)"
    case "$cmd" in ""|-|manuel*|Manuel*) ;; *) die 4 "$t doğrulama komutuyla biter: olaf-spec verify $t" ;; esac
    [ -n "$NOTE" ] || die 2 "--note \"nasıl doğrulandı\" gerekli."
    finish_task "$t" "✓ $TODAY manuel: $(printf '%s' "$NOTE" | tr '\n' ' ')"
}

cmd_amend() {
    need_spec
    local id t n=0 cur; id="$(upper_id "$ARG")"
    case "$id" in R-*|D-*) ;; *) die 2 "amend <R-02|D-api>" ;; esac
    sec_text "$id" >/dev/null 2>&1 || die 2 "bölüm bulunamadı: $id (yeni bölüm eklemek için doğrudan yaz; check 'yeni' olarak gösterir)"
    for t in $(ids_of "$TSK"); do
        if refs_of "$t" Bağlı | has -x "$id"; then set_field "$t" Durum "Gözden geçir"; n=$((n + 1)); fi
    done
    cur="$(idx_get 'Bekleyen değişiklik')"; case "$cur" in ""|-) cur="$id" ;; *" $id"*|"$id"*) ;; *) cur="$cur, $id" ;; esac
    idx_set "Bekleyen değişiklik" "$cur"
    echo "✓ $id değişikliğe açıldı; $n bağlı görev 'Gözden geçir'.${NOTE:+ Not: $NOTE}"
    echo "Sıradaki: $id bölümünü düzenle, kullanıcıya yalnızca bu bölümü göster (olaf-spec show $id), onayla: olaf-spec approve"
}

cmd_board() {
    need_spec
    ( cmd_gate ) >/dev/null || { cmd_gate || true; exit 5; }
    local b="$ROOT/.olaf/scripts/olaf-board.sh"; [ -f "$b" ] || b="$SCRIPT_DIR/olaf-board.sh"
    [ -f "$ROOT/.olaf/memory/active-sprint.md" ] || die 2 ".olaf/memory/active-sprint.md yok."
    local t deps n=0 ag
    for t in $(ids_of "$TSK"); do
        is_done "$(field "$t" Durum)" && continue
        grep -q "$(board_id "$t")" "$ROOT/.olaf/memory/active-sprint.md" && continue
        deps="$(for d in $(refs_of "$t" Bağımlılık); do board_id "$d"; printf ','; done | sed 's/,$//')"
        ag="$(field "$t" Ajan | tr -d '@` ')"
        bash "$b" add "$(board_id "$t")" --agent "${ag:-pm}" --desc "spec:$SPEC $t $(title_of "$t")" --deps "${deps:--}" --lane "spec:$SPEC" --root "$ROOT" >/dev/null
        n=$((n + 1))
    done
    echo "✓ panoya $n görev eklendi (kimlik: $(board_id T-NN)). Tek doğru kaynak tasks.md: görevleri olaf-spec start/verify/done ile ilerlet."
}

cmd_close() {
    need_spec
    local t open="" id miss="" vf="$DIR/dogrulama.md"
    ( cmd_gate ) >/dev/null || { cmd_gate || true; exit 5; }
    for t in $(ids_of "$TSK"); do is_done "$(field "$t" Durum)" || open="$open $t"; done
    [ -z "$open" ] || die 4 "bitmemiş görevler:$open"
    for id in $(sec_list "$REQ" | cut -f1); do
        for c in $(sec_text "$id" | grep -oE "^- $id\.[0-9]+:" | sed 's/^- //; s/:$//'); do
            grep -Eq "^- ${c//./\\.}:.*✓" "$vf" 2>/dev/null || miss="$miss $c"
        done
    done
    if [ -n "$miss" ]; then
        echo "✗ doğrulanmamış kabul kriterleri:$miss"
        echo "@qa .olaf/specs/$SPEC/dogrulama.md dosyasına her kriter için bir satır yazar: '- R-01.1: ✓ <test ya da kanıt>'"
        exit 4
    fi
    idx_set Aşama doğrulandı; idx_set "Aktif görev" "-"
    [ "$(head -n 1 "$SPECS/.active" 2>/dev/null | tr -d '\r[:space:]')" = "$SPEC" ] && rm -f "$SPECS/.active"
    echo "✓ $SPEC kapatıldı (tüm görevler bitti, tüm kriterler doğrulandı). Arşiv: /olaf-compact ya da olaf-spec archive"
}

cmd_archive() {
    local d n=0
    mkdir -p "$SPECS/archive"
    for d in "$SPECS"/*/; do
        [ -f "$d/_index.md" ] || continue
        [ "$(basename "$d")" = archive ] && continue
        SPEC="$(basename "$d")"; need_spec
        [ "$(idx_get Aşama)" = doğrulandı ] || continue
        mv "$DIR" "$SPECS/archive/$TODAY-$SPEC"; n=$((n + 1))
        [ "$(head -n 1 "$SPECS/.active" 2>/dev/null | tr -d '\r[:space:]')" = "$SPEC" ] && rm -f "$SPECS/.active"
    done
    echo "✓ $n spec arşivlendi (.olaf/specs/archive/)."
}

cmd_export() {
    need_spec
    local out="$ROOT/docs/specs/$SPEC" n
    mkdir -p "$out"
    for n in requirements design tasks decisions; do [ -f "$DIR/$n.md" ] && cp -f "$DIR/$n.md" "$out/$n.md"; done
    [ -f "$DIR/dogrulama.md" ] && cp -f "$DIR/dogrulama.md" "$out/dogrulama.md"
    echo "✓ docs/specs/$SPEC/ yazıldı. Bu klasör projenin parçasıdır ve git'e girer; Olaf orayı okumaz, kaynak .olaf/specs/$SPEC/."
}

case "$CMD" in
    new) cmd_new ;;
    use) cmd_use ;;
    status) cmd_status ;;
    show) cmd_show ;;
    check) cmd_check ;;
    approve) cmd_approve ;;
    gate) cmd_gate ;;
    start) cmd_start ;;
    verify) cmd_verify ;;
    done) cmd_done ;;
    amend) cmd_amend ;;
    board) cmd_board ;;
    close) cmd_close ;;
    archive) cmd_archive ;;
    export) cmd_export ;;
esac
