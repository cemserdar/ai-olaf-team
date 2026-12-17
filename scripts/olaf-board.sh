#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Ortak Görev Panosu (olaf-board)
# ==============================================================================
# Paralel çalışan ajanların aynı görevi iki kez almasını engeller ve işi birbirine
# devretmesini sağlar. Ayrı bir dosya yoktur: .olaf/memory/active-sprint.md içindeki
# "## KEY: task-board" tablosu tek doğru kaynaktır. Çıktı kısadır (az token).
#
# Kullanım:  .olaf/scripts/olaf-board.sh <komut> [seçenekler]
#   list    [--agent X] [--all]          açık görevler (--all: bitenler dahil)
#   next    --agent X                    X'in şimdi başlayabileceği görevler
#   claim   TASK-ID --agent X [--force]  görevi al (başkası aldıysa hata 3)
#   done    TASK-ID [--output yol]       bitir; kilidi açılan görevleri yazar
#   handoff TASK-ID --to Y [--note "…"]  görevi Y'ye devret (Bekliyor)
#   block   TASK-ID --note "…"           görevi Bloke işaretle
#   add     TASK-ID --agent X --desc "…" [--deps "TASK-01,TASK-02"] [--lane "Faz 1"] [--mode Paralel]
#   Ortak: [--root <proje>]
# Çıkış kodları: 0 tamam, 2 kullanım hatası, 3 görev başkasında/bitmiş, 4 bağımlılık bitmemiş
# ==============================================================================
set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CMD="${1:-}"; [ $# -gt 0 ] && shift
ID=""; AGENT=""; TO=""; NOTE=""; OUTPUT=""; DESC=""; DEPS="-"; LANE="-"; MODE="Paralel"; ROOT=""; ALL=false; FORCE=false
while [ $# -gt 0 ]; do
    case "$1" in
        --agent) AGENT="$2"; shift 2 ;;
        --to) TO="$2"; shift 2 ;;
        --note) NOTE="$2"; shift 2 ;;
        --output) OUTPUT="$2"; shift 2 ;;
        --desc) DESC="$2"; shift 2 ;;
        --deps) DEPS="$2"; shift 2 ;;
        --lane) LANE="$2"; shift 2 ;;
        --mode) MODE="$2"; shift 2 ;;
        --root) ROOT="$2"; shift 2 ;;
        --all) ALL=true; shift ;;
        --force) FORCE=true; shift ;;
        -h|--help) sed -n 2,20p "$0"; exit 0 ;;
        -*) echo "Bilinmeyen parametre: $1" >&2; exit 2 ;;
        *) if [ -z "$ID" ]; then ID="$1"; shift; else echo "Fazla argüman: $1" >&2; exit 2; fi ;;
    esac
done
case "$CMD" in list|next|claim|done|handoff|block|add) ;; ""|-h|--help|help) sed -n 2,20p "$0"; exit 0 ;; *) echo "Bilinmeyen komut: $CMD" >&2; exit 2 ;; esac

# Proje kökü: --root > betik .olaf/scripts içindeyse ../.. > yukarı doğru .olaf/memory arayışı (worktree içinden de çalışır)
if [ -z "$ROOT" ]; then
    if [ "$(basename "$(dirname "$SCRIPT_DIR")")" = ".olaf" ]; then
        ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
    else
        d="$(pwd)"
        while [ "$d" != "/" ] && [ ! -d "$d/.olaf/memory" ]; do d="$(dirname "$d")"; done
        ROOT="$d"
    fi
fi
SPRINT="$ROOT/.olaf/memory/active-sprint.md"
if [ ! -f "$SPRINT" ]; then echo "HATA: $SPRINT bulunamadı (önce olaf-init / @pm planı)." >&2; exit 2; fi

clean() { printf '%s' "$1" | tr -d '`@|' | sed -e 's/^ *//' -e 's/ *$//'; }
ID="$(clean "$ID" | tr '[:lower:]' '[:upper:]')"
AGENT="$(clean "$AGENT")"; TO="$(clean "$TO")"
NOTE="$(printf '%s' "$NOTE" | tr '|\n' '/ ')"; DESC="$(printf '%s' "$DESC" | tr '|\n' '/ ')"
DEPS="$(clean "$DEPS" | tr '[:lower:]' '[:upper:]')"; [ -z "$DEPS" ] && DEPS="-"
TODAY="$(date +%Y-%m-%d)"

need() { if [ -z "$1" ]; then echo "HATA: $2 gerekli." >&2; exit 2; fi; }

# Ortak awk: tabloyu okur. Durum sınıfı: wait | doing | blocked | done
AWK_LIB='
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function bare(s) { s = trim(s); gsub(/[`@]/, "", s); return trim(s) }
function cls(s) {
    if (s ~ /Tamamland|TAMAMLAND|Bitti|BİTTİ|✅|[Dd]one/) return "done"
    if (s ~ /S(ü|u)r(ü|u)yor|SÜRÜYOR|Devam|DEVAM|[Ii]n ?[Pp]rogress/) return "doing"
    if (s ~ /Bloke|BLOKE|[Bb]locked/) return "blocked"
    return "wait"
}
function isrow(line) { return line ~ /^\|/ && line !~ /^\|[ :|-]+\|?[ \t]*$/ && line !~ /Görev ID/ }
'
# 1. geçiş: tüm görevlerin durumunu topla (bağımlılık kontrolü için)
table_pass='
/^## KEY: / { inb = ($0 ~ /^## KEY: task-board/) }
inb && isrow($0) {
    n = split($0, c, "|"); tid = toupper(bare(c[3]))
    if (tid != "" && !(tid in CL_)) {
        ID_[++cnt] = tid; LANE_[tid] = trim(c[2]); DESC_[tid] = trim(c[4]); AG_[tid] = bare(c[5]); DEP_[tid] = toupper(bare(c[6]))
        MODE_[tid] = trim(c[7]); ST_[tid] = trim(c[8]); OUT_[tid] = trim(c[9]); CL_[tid] = cls(c[8])
    }
}
'
# unmet(id): bitmemiş bağımlılıklar (tabloda olmayanlar arşivlenmiş sayılır = bitmiş)
DEPS_LIB='
function unmet(id,   k, m, a, r, d) {
    r = ""; if (DEP_[id] == "" || DEP_[id] == "-") return ""
    m = split(DEP_[id], a, /[ ,;]+/)
    for (k = 1; k <= m; k++) { d = a[k]; if (d == "" || d == "-") continue
        if ((d in CL_) && CL_[d] != "done") r = r (r == "" ? "" : ",") d }
    return r
}
function hasdep(t, d,   k, m, a) { m = split(DEP_[t], a, /[ ,;]+/); for (k = 1; k <= m; k++) if (a[k] == d) return 1; return 0 }
function show(id) { printf "%s | %s | @%s | dep: %s | %s\n", id, ST_[id], AG_[id], (DEP_[id] == "" ? "-" : DEP_[id]), DESC_[id] }
'

if [ "$CMD" = list ] || [ "$CMD" = next ]; then
    [ "$CMD" = next ] && need "$AGENT" "--agent"
    awk -v cmd="$CMD" -v agent="$AGENT" -v all="$ALL" "$AWK_LIB$DEPS_LIB$table_pass"'
    END {
        shown = 0
        for (i = 1; i <= cnt; i++) { id = ID_[i]
            if (agent != "" && AG_[id] != agent) continue
            if (cmd == "list") { if (all != "true" && CL_[id] == "done") continue; show(id); shown++ }
            else if (CL_[id] == "wait" && unmet(id) == "") { show(id); shown++ }
        }
        if (shown == 0) print (cmd == "next" ? "Hazır görev yok." : "Görev yok.")
    }' "$SPRINT"
    exit 0
fi

need "$ID" "Görev kimliği (TASK-ID)"
case "$CMD" in
    claim) need "$AGENT" "--agent" ;;
    handoff) need "$TO" "--to" ;;
    block) need "$NOTE" "--note" ;;
    add) need "$AGENT" "--agent"; need "$DESC" "--desc" ;;
esac
if [ "$CMD" = done ] && [ -z "$OUTPUT" ] && [ -f "$ROOT/.olaf/outputs/$ID-output.md" ]; then
    OUTPUT=".olaf/outputs/$ID-output.md"
fi

# Kilit: paralel ajanlar aynı anda yazamaz (mkdir atomiktir; bash ve PowerShell aynı kilidi kullanır)
LOCK="$ROOT/.olaf/memory/.board.lock"
tries=0
until mkdir "$LOCK" 2>/dev/null; do
    tries=$((tries + 1))
    if [ $tries -ge 50 ]; then
        # 30 saniyeden eski kilit, yarıda kalmış bir süreçtir
        if [ -n "$(find "$LOCK" -maxdepth 0 -mmin +0.5 2>/dev/null)" ]; then rm -rf "$LOCK" 2>/dev/null || true; tries=0; continue; fi
        echo "HATA: pano kilitli ($LOCK). Biraz sonra tekrar deneyin." >&2; exit 5
    fi
    sleep 0.1
done
# PowerShell sürümü kilidin içine 'owner' dosyası koyar; bash'in kilidi boş klasördür.
trap 'rmdir "$LOCK" 2>/dev/null || true' EXIT

TMP="$SPRINT.olaf-tmp"
set +e
awk -v cmd="$CMD" -v id="$ID" -v agent="$AGENT" -v to="$TO" -v note="$NOTE" -v output="$OUTPUT" \
    -v desc="$DESC" -v deps="$DEPS" -v lane="$LANE" -v mode="$MODE" -v force="$FORCE" -v today="$TODAY" \
    "$AWK_LIB$DEPS_LIB"'
function row(l, i, d, a, dp, m, s, o) { return "| " l " | `" i "` | " d " | `@" a "` | " dp " | " m " | " s " | " o " |" }
function fmtdeps(s,   k, m, a, r) { if (s == "" || s == "-") return "-"; m = split(s, a, /[ ,;]+/); r = ""
    for (k = 1; k <= m; k++) if (a[k] != "") r = r (r == "" ? "" : ", ") "`" a[k] "`"; return r }
'"$table_pass"'
{ L[++nl] = $0 }
END {
    err = ""; code = 0; msg = ""
    if (cmd == "add") { if (id in CL_) { err = id " zaten panoda."; code = 2 } }
    else if (!(id in CL_)) { err = id " panoda yok."; code = 2 }
    else if (cmd == "claim") {
        if (CL_[id] == "done") { err = id " zaten tamamlanmış."; code = 3 }
        else if (CL_[id] == "doing" && AG_[id] != agent && force != "true") { err = id " zaten @" AG_[id] " tarafından alınmış."; code = 3 }
        else if (unmet(id) != "" && force != "true") { err = id " bekliyor, bitmemiş bağımlılık: " unmet(id); code = 4 }
    }
    if (code != 0) { print "HATA: " err > "/dev/stderr"; for (i = 1; i <= nl; i++) print L[i]; exit code }

    inb = 0; noted = 0; added = 0; lastrow = 0; lastnote = 0; ph = 0; inn = 0
    for (i = 1; i <= nl; i++) {
        if (L[i] ~ /^## KEY: /) { inb = (L[i] ~ /^## KEY: task-board/); inn = (L[i] ~ /^## KEY: communication-notes/); if (inn) lastnote = i }
        if (inb && L[i] ~ /^\|/) lastrow = i
        if (inn && L[i] ~ /^- /) { lastnote = i; if (L[i] ~ /^- *-? *$/) ph = i }
    }
    notes = (cmd == "handoff" || cmd == "block") && note != ""
    if (cmd == "handoff") noteline = "- " today " " id ": @" AG_[id] " → @" to (note != "" ? ": " note : "")
    if (cmd == "block") noteline = "- " today " " id " BLOKE (@" AG_[id] "): " note
    inb = 0
    for (i = 1; i <= nl; i++) {
        line = L[i]
        if (line ~ /^## KEY: /) inb = (line ~ /^## KEY: task-board/)
        if (inb && isrow(line)) {
            split(line, c, "|"); rid = toupper(bare(c[3]))
            if (rid == id) {
                l = LANE_[id]; d = DESC_[id]; a = AG_[id]; dp = trim(c[6]); m = MODE_[id]; s = ST_[id]; o = OUT_[id]
                if (cmd == "claim") { a = agent; s = "Sürüyor" }
                else if (cmd == "done") { s = "Tamamlandı"; if (output != "") o = "`" output "`" }
                else if (cmd == "handoff") { a = to; s = "Bekliyor" }
                else if (cmd == "block") { s = "Bloke" }
                line = row(l, id, d, a, dp, m, s, o)
            }
        }
        if (notes && ph == i) { print noteline; noted = 1; continue }
        print line
        if (notes && !noted && ph == 0 && i == lastnote) { print noteline; noted = 1 }
        if (cmd == "add" && i == lastrow) { print row(lane, id, desc, agent, fmtdeps(deps), mode, "Bekliyor", "-"); added = 1 }
    }
    if (notes && !noted) { print "\n## KEY: communication-notes"; print noteline }
    if (cmd == "add" && !added) print "\n## KEY: task-board\n| Kulvar / Faz | Görev ID | Açıklama | Ajan | Bağımlılık | Mod | Durum | Çıktı |\n| :--- | :--- | :--- | :--- | :--- | :--- | :---: | :--- |\n" row(lane, id, desc, agent, fmtdeps(deps), mode, "Bekliyor", "-")

    if (cmd == "claim") msg = id " → @" agent " (Sürüyor)"
    else if (cmd == "handoff") msg = id " → @" to " (Bekliyor)"
    else if (cmd == "block") msg = id " → Bloke"
    else if (cmd == "add") msg = id " eklendi (@" agent ", Bekliyor)"
    else if (cmd == "done") {
        msg = id " → Tamamlandı"; CL_[id] = "done"
        for (k = 1; k <= cnt; k++) { t = ID_[k]
            if (CL_[t] != "wait" || unmet(t) != "") continue
            if (!hasdep(t, id)) continue
            msg = msg "\nKilidi açıldı: " t " @" AG_[t] " | " DESC_[t] }
    }
    print msg > "/dev/stderr"
}' "$SPRINT" > "$TMP" 2> "$TMP.msg"
rc=$?
set -e
if [ $rc -eq 0 ]; then
    cat "$TMP" > "$SPRINT"
    cat "$TMP.msg"
else
    cat "$TMP.msg" >&2
fi
rm -f "$TMP" "$TMP.msg"
exit $rc
