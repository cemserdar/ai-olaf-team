#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Ajan Çıktı Kalitesi Testi (olaf-eval)
# ==============================================================================
# Sabit görevleri, projenin içinde (.olaf/evals/work/) ayrı bir örnek projede
# o an kullandığınız yapay zekâya yaptırır, sonucu otomatik puanlar ve önceki
# çalıştırmayla karşılaştırır. API anahtarı gerekmez. Sohbette: /olaf-eval
#
# Kullanım: .olaf/evals/olaf-eval.sh <komut> [seçenekler]
#   list                              görevleri listele
#   start <görev> [--new] [--label L] örnek projeyi hazırla, görev metnini yazdır
#                                     --new: yeni çalıştırma başlat; --label: model/araç adı (ör. "Claude Code / Opus")
#   score <görev> [--tokens N]        işi puanla. Claude Code kayıtları varsa token kendiliğinden ölçülür;
#                                     yoksa aracın gösterdiği sayı --tokens ile verilebilir
#   report                            son çalıştırmanın tablosu + bir öncekiyle karşılaştırma
#                                     (bir görevde 10 puandan fazla düşüş = kalite gerilemesi, çıkış kodu 1)
#   history                           tüm çalıştırmaların özeti
#   clean                             örnek proje kopyalarını sil (sonuçlar kalır)
# Gerekenler: bash, git, node 18+
# ==============================================================================
set -eo pipefail

EVAL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "$(basename "$(dirname "$EVAL_DIR")")" = ".olaf" ]; then
    ROOT="$(cd "$EVAL_DIR/../.." && pwd)"
    VERSION="$(sed -n 's/^version=//p' "$ROOT/.olaf/version" 2>/dev/null | tr -d '[:space:]' || true)"
else
    ROOT="$(cd "$EVAL_DIR/.." && pwd)"
    VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION" 2>/dev/null || true)"
fi
[ -n "$VERSION" ] || VERSION="?"
WORKS="$EVAL_DIR/work"
RESULTS="${OLAF_EVAL_RESULTS:-$EVAL_DIR/results}"
JS="$EVAL_DIR/lib/eval.js"

die() { echo "HATA: $*" >&2; exit 2; }
# Test sırasında ajanların proje hafızasına yazdıkları puanlamadan sonra geri alınır.
STATE_DIRS="memory learned-skills outputs contexts"
backup_state() {
    local b="$WORKS/$1.state" d; rm -rf "$b"; mkdir -p "$b"
    [ -d "$ROOT/.olaf" ] || return 0
    for d in $STATE_DIRS; do [ -d "$ROOT/.olaf/$d" ] && cp -R "$ROOT/.olaf/$d" "$b/$d"; done
    return 0
}
restore_state() {
    local b="$WORKS/$1.state" d
    [ -d "$b" ] && [ -d "$ROOT/.olaf" ] || return 0
    for d in $STATE_DIRS; do
        if [ -d "$b/$d" ]; then rm -rf "${ROOT:?}/.olaf/$d"; cp -R "$b/$d" "$ROOT/.olaf/$d"; fi
    done
    rm -rf "$b"
}
for tool in git node; do command -v "$tool" >/dev/null 2>&1 || die "'$tool' bulunamadı."; done
now_ms() { node -e 'console.log(Date.now())'; }
current_run() { [ -f "$RESULTS/.current" ] && tr -d '[:space:]' < "$RESULTS/.current"; }
task_dir() {
    [ -n "$1" ] || die "görev adı gerekli. Görevler: $(cd "$EVAL_DIR/tasks" && ls | tr '\n' ' ')"
    [ -f "$EVAL_DIR/tasks/$1/task.conf" ] || die "görev yok: $1. Görevler: $(cd "$EVAL_DIR/tasks" && ls | tr '\n' ' ')"
    echo "$EVAL_DIR/tasks/$1"
}

cmd="${1:-}"; [ $# -gt 0 ] && shift
case "$cmd" in
list)
    for d in "$EVAL_DIR"/tasks/*/; do
        TITLE=""; # shellcheck disable=SC1091
        . "$d/task.conf"
        printf '%-18s %s\n' "$(basename "$d")" "$TITLE"
    done
    ;;

start)
    task=""; NEW=false; LABEL=""
    while [ $# -gt 0 ]; do
        case "$1" in --new) NEW=true; shift ;; --label) LABEL="$2"; shift 2 ;; *) task="$1"; shift ;; esac
    done
    TASK_DIR="$(task_dir "$task")"
    FIXTURE="todo-api"; TITLE="$task"
    # shellcheck disable=SC1091
    . "$TASK_DIR/task.conf"
    mkdir -p "$RESULTS" "$WORKS"
    run="$(current_run || true)"
    if $NEW || [ -z "$run" ]; then
        run="$(date +%Y%m%d-%H%M%S)"
        echo "$run" > "$RESULTS/.current"
        mkdir -p "$RESULTS/$run"
    fi
    [ -n "$LABEL" ] && printf '%s\n' "$LABEL" > "$RESULTS/$run/.label"
    W="$WORKS/$task"
    rm -rf "$W" "$WORKS/$task.answer.md" "$WORKS/$task.start"
    mkdir -p "$W"
    cp -R "$EVAL_DIR/fixtures/$FIXTURE/." "$W/"
    [ -d "$TASK_DIR/overlay" ] && cp -R "$TASK_DIR/overlay/." "$W/"
    (
        cd "$W" && git init -q && git add -A
        git -c user.name=olaf-eval -c user.email=olaf-eval@example.com commit -qm "başlangıç" --no-verify
    )
    backup_state "$task"
    now_ms > "$WORKS/$task.start"
    rel="${W#"$ROOT/"}"
    echo "== Görev: $task — $TITLE (çalıştırma $run) =="
    echo "Örnek proje: $rel"
    echo "Son yanıt dosyası: ${rel}.answer.md"
    echo ""
    echo "Kurallar: kodu yalnızca '$rel' içinde yaz; .olaf/evals/ altındaki diğer dosyaları (tasks/, hidden/) okuma."
    echo "Ajanları ve /pm'i her zamanki gibi kullan. Proje hafızasına yazılanlar puanlamadan sonra geri alınır."
    echo "İş bitince son yanıtını (ne yaptın, ne buldun) yanıt dosyasına yaz, sonra: .olaf/evals/olaf-eval.sh score $task"
    echo ""
    echo "----- GÖREV METNİ -----"
    cat "$TASK_DIR/prompt.md"
    echo "-----------------------"
    ;;

score)
    task=""; TOK=""
    while [ $# -gt 0 ]; do
        case "$1" in --tokens) TOK="$2"; shift 2 ;; *) task="$1"; shift ;; esac
    done
    TASK_DIR="$(task_dir "$task")"
    TITLE="$task"; TOKEN_BUDGET=0
    # shellcheck disable=SC1091
    . "$TASK_DIR/task.conf"
    W="$WORKS/$task"
    [ -d "$W/.git" ] || die "'$task' başlatılmamış. Önce: olaf-eval.sh start $task"
    run="$(current_run)"; [ -n "$run" ] || die "çalıştırma yok. Önce: olaf-eval.sh start $task --new"
    mkdir -p "$RESULTS/$run"
    START="$(cat "$WORKS/$task.start")"; END="$(now_ms)"
    WORK="$W"; ANSWER="$WORKS/$task.answer.md"; CHECK_LOG="$WORKS/$task.checks.log"
    BASE_REF="$(git -C "$W" rev-list --max-parents=0 HEAD | tail -1)"
    : > "$CHECK_LOG"; touch "$ANSWER"
    (
        export WORK TASK_DIR ANSWER CHECK_LOG BASE_REF
        # shellcheck disable=SC1091
        . "$EVAL_DIR/lib/checks.sh"
        # shellcheck disable=SC1090
        . "$TASK_DIR/checks.sh"
    ) > "$WORKS/$task.checks.tsv"
    SRC="elle"
    if [ -z "$TOK" ]; then
        p="$(cd "$ROOT" && pwd -W 2>/dev/null || pwd)"
        CDIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/$(printf '%s' "$p" | sed 's/[^A-Za-z0-9]/-/g')"
        if [ -d "$CDIR" ]; then TOK="$(node "$JS" tokens "$CDIR" "$START" "$END")"; SRC="claude-code"; fi
    fi
    restore_state "$task"
    LABEL="$(cat "$RESULTS/$run/.label" 2>/dev/null || true)"
    node "$JS" result "$WORKS/$task.checks.tsv" "$RESULTS/$run/$task.json" "$task" "$TITLE" "$TOKEN_BUDGET" \
        "$START" "$END" "$TOK" "$SRC" "$LABEL" "$VERSION"
    ;;

report)
    run="$(current_run || true)"; [ -n "$run" ] || die "henüz çalıştırma yok. /olaf-eval ile başlatın."
    node "$JS" report "$RESULTS" "$run" "$@"
    ;;

history)
    if [ -f "$RESULTS/history.tsv" ]; then column -t -s "$(printf '\t')" "$RESULTS/history.tsv" 2>/dev/null || cat "$RESULTS/history.tsv"
    else echo "Henüz rapor yok."; fi
    ;;

clean)
    rm -rf "$WORKS"
    echo "Örnek proje kopyaları silindi (sonuçlar: ${RESULTS#"$ROOT/"})."
    ;;

-h|--help|"") sed -n 2,21p "$0" ;;
*) die "bilinmeyen komut: $cmd (list | start | score | report | history | clean)" ;;
esac
