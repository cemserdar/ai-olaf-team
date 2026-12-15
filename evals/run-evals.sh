#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Ajan Çıktı Kalitesi Testleri (olaf-eval)
# ==============================================================================
# Sabit görevleri (evals/tasks/*) temiz bir örnek projede ajanlara yaptırır,
# sonucu gizli testler ve kurallarla otomatik puanlar, token kullanımını kaydeder.
#
# Kullanım: evals/run-evals.sh [--agent claude|reference|noop|<betik>] [--tasks a,b]
#                              [--runs N] [--model <ad>] [--profile <ad>] [--out <dosya>] [--keep]
#   --agent    claude    : Claude Code ile gerçek çalıştırma (claude CLI ve API anahtarı gerekir) [varsayılan]
#              reference : görevin örnek çözümünü uygular (puanlamanın doğru çalıştığını sınar, token harcamaz)
#              noop      : hiçbir şey yapmaz (puanlamanın boş çıktıyı geçirmediğini sınar)
#   --runs N   her görevi N kez çalıştırır; puan ve token ortalaması alınır (LLM çıktısı değişkendir)
#   --model    ana oturum modeli (claude ajanına iletilir; alt ajanlar .olaf/config'e göre seçilir)
#   --out      sonuç JSON dosyası (varsayılan: evals/out/<sürüm>-<ajan>.json)
#   --keep     çalışma klasörlerini silme (ajan çıktısını incelemek için)
#
# Önceki sürümle karşılaştırma: evals/compare.sh <eski.json> <yeni.json>
# Gereken: bash, git, node (>=18), jq
# ==============================================================================
set -eo pipefail

EVAL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$EVAL_DIR/.." && pwd)"
AGENT="claude"; TASKS=""; RUNS=1; MODEL=""; PROFILE="full"; OUT=""; KEEP=false

while [ $# -gt 0 ]; do
    case "$1" in
        --agent) AGENT="$2"; shift 2 ;;
        --tasks) TASKS="$2"; shift 2 ;;
        --runs) RUNS="$2"; shift 2 ;;
        --model) MODEL="$2"; shift 2 ;;
        --profile) PROFILE="$2"; shift 2 ;;
        --out) OUT="$2"; shift 2 ;;
        --keep) KEEP=true; shift ;;
        -h|--help) sed -n 2,21p "$0"; exit 0 ;;
        *) echo "Bilinmeyen parametre: $1" >&2; exit 2 ;;
    esac
done

for tool in git node jq; do
    command -v "$tool" >/dev/null 2>&1 || { echo "HATA: '$tool' bulunamadı." >&2; exit 2; }
done
case "$RUNS" in ''|*[!0-9]*|0) echo "HATA: --runs pozitif bir sayı olmalı." >&2; exit 2 ;; esac

case "$AGENT" in
    claude|reference|noop) AGENT_CMD="$EVAL_DIR/agents/$AGENT.sh" ;;
    *) AGENT_CMD="$AGENT" ;;
esac
[ -f "$AGENT_CMD" ] || { echo "HATA: ajan betiği yok: $AGENT_CMD" >&2; exit 2; }
AGENT_NAME="$(basename "$AGENT_CMD" .sh)"

VERSION="$(tr -d '[:space:]' < "$REPO_DIR/VERSION")"
[ -n "$OUT" ] || OUT="$EVAL_DIR/out/$VERSION-$AGENT_NAME.json"
mkdir -p "$(dirname "$OUT")"

if [ -n "$TASKS" ]; then
    IFS=',' read -r -a TASK_LIST <<< "$TASKS"
else
    TASK_LIST=()
    for d in "$EVAL_DIR"/tasks/*/; do TASK_LIST+=("$(basename "$d")"); done
fi

ROOT_TMP="$(mktemp -d)"
cleanup() { $KEEP || rm -rf "$ROOT_TMP"; }
trap cleanup EXIT

export GIT_AUTHOR_NAME="olaf-eval" GIT_AUTHOR_EMAIL="olaf-eval@example.com"
export GIT_COMMITTER_NAME="olaf-eval" GIT_COMMITTER_EMAIL="olaf-eval@example.com"
export OLAF_EVAL_MODEL="$MODEL"

# Ajan JSON çıktısından token sayıları. modelUsage varsa (alt ajanlar dahil tüm modeller) onu toplar.
TOKENS_JQ='
  def n: (. // 0);
  if (.modelUsage // {}) != {} then
    [.modelUsage[]] | {
      input: (map(.inputTokens|n) | add), output: (map(.outputTokens|n) | add),
      cache_read: (map(.cacheReadInputTokens|n) | add), cache_creation: (map(.cacheCreationInputTokens|n) | add) }
  else
    (.usage // {}) | { input: (.input_tokens|n), output: (.output_tokens|n),
      cache_read: (.cache_read_input_tokens|n), cache_creation: (.cache_creation_input_tokens|n) }
  end
  | . + { total: (.input + .output + .cache_read + .cache_creation) }'

run_once() {   # $1 = görev, $2 = tekrar no; sonucu $ROOT_TMP/<görev>-<no>.json yazar
    local task="$1" run="$2" TASK_DIR="$EVAL_DIR/tasks/$1"
    local FIXTURE="todo-api" MAX_TURNS=40 TIMEOUT=1200 TOKEN_BUDGET=0 TITLE="$task"
    # shellcheck disable=SC1091
    . "$TASK_DIR/task.conf"
    local WORK="$ROOT_TMP/$task-$run/proje" OUTD="$ROOT_TMP/$task-$run"
    mkdir -p "$WORK"
    cp -R "$EVAL_DIR/fixtures/$FIXTURE/." "$WORK/"
    [ -d "$TASK_DIR/overlay" ] && cp -R "$TASK_DIR/overlay/." "$WORK/"
    [ -f "$TASK_DIR/overlay.remove" ] && ( cd "$WORK" && xargs rm -rf < "$TASK_DIR/overlay.remove" )

    ( cd "$WORK" && git init -q && git add -A && git commit -qm "fixture" )
    ( cd "$WORK" && bash "$REPO_DIR/scripts/olaf-init.sh" --ide claude --stack node --profile "$PROFILE" < /dev/null ) > "$OUTD/olaf-init.log" 2>&1 \
        || { echo "HATA: olaf-init başarısız ($task). Ayrıntı: $OUTD/olaf-init.log" >&2; cat "$OUTD/olaf-init.log" >&2; exit 1; }
    ( cd "$WORK" && git add -A && git commit -qm "olaf kurulumu" --no-verify --allow-empty )
    local BASE_REF; BASE_REF="$(git -C "$WORK" rev-parse HEAD)"

    local start end rc=0
    start=$(date +%s)
    export TASK_DIR MAX_TURNS
    timeout "$TIMEOUT" bash "$AGENT_CMD" "$WORK" "$TASK_DIR/prompt.md" "$OUTD/agent.json" > "$OUTD/agent.log" 2>&1 || rc=$?
    end=$(date +%s)
    [ -s "$OUTD/agent.json" ] && jq -e . "$OUTD/agent.json" >/dev/null 2>&1 || echo '{}' > "$OUTD/agent.json"
    local ANSWER="$OUTD/answer.txt" CHECK_LOG="$OUTD/checks.log"
    jq -r '.result // ""' "$OUTD/agent.json" > "$ANSWER"

    # Puanlama
    (
        export WORK TASK_DIR ANSWER CHECK_LOG BASE_REF
        # shellcheck disable=SC1091
        . "$EVAL_DIR/lib/checks.sh"
        # shellcheck disable=SC1090
        . "$TASK_DIR/checks.sh"
        printf 'TOTAL\t%s\t%s\n' "$CHECK_SCORE" "$CHECK_TOTAL"
    ) > "$OUTD/checks.tsv"

    local tokens; tokens="$(jq -c "$TOKENS_JQ" "$OUTD/agent.json")"
    awk -F'\t' '$1=="PASS"||$1=="FAIL"{print}' "$OUTD/checks.tsv" \
      | jq -R -s -c 'split("\n") | map(select(length>0) | split("\t") | {pass: (.[0]=="PASS"), weight: (.[1]|tonumber), name: .[2]})' > "$OUTD/checks.json"
    jq -n --arg id "$task" --arg title "$TITLE" --argjson run "$run" --argjson rc "$rc" \
          --argjson budget "$TOKEN_BUDGET" --argjson secs "$((end - start))" \
          --argjson tokens "$tokens" --slurpfile checks "$OUTD/checks.json" --slurpfile a "$OUTD/agent.json" '
        ($checks[0]) as $c
        | ($c | map(.weight) | add // 0) as $tot
        | ($c | map(select(.pass) | .weight) | add // 0) as $pts
        | { id: $id, title: $title, run: $run, exit_code: $rc,
            score: (if $tot > 0 then ($pts * 100 / $tot | round) else 0 end), points: $pts, total: $tot,
            checks: $c, tokens: $tokens, token_budget: $budget,
            over_budget: ($budget > 0 and $tokens.total > $budget),
            cost_usd: ($a[0].total_cost_usd // 0), turns: ($a[0].num_turns // 0), seconds: $secs }' \
        > "$ROOT_TMP/$task-$run.json"

    local sc; sc="$(jq -r '.score' "$ROOT_TMP/$task-$run.json")"
    printf '  %-22s tekrar %s: puan %3s/100  token %s%s\n' "$task" "$run" "$sc" \
        "$(jq -r '.total' <<< "$tokens")" "$([ "$rc" -ne 0 ] && echo "  (ajan çıkış kodu $rc)")"
    awk -F'\t' '$1=="FAIL"{printf "      ✗ %s (%s puan)\n", $3, $2}' "$OUTD/checks.tsv"
}

echo "== Olaf ajan kalite testleri: sürüm $VERSION, ajan '$AGENT_NAME', ${#TASK_LIST[@]} görev x $RUNS tekrar =="
for task in "${TASK_LIST[@]}"; do
    [ -f "$EVAL_DIR/tasks/$task/task.conf" ] || { echo "HATA: görev yok: $task" >&2; exit 2; }
    for ((r = 1; r <= RUNS; r++)); do run_once "$task" "$r"; done
done

# Görev başına ortalama + genel özet
jq -s --arg version "$VERSION" --arg agent "$AGENT_NAME" --arg model "$MODEL" --arg profile "$PROFILE" \
      --arg date "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson runs "$RUNS" '
    def avg(f): (map(f) | add) / length;
    group_by(.id) | map({
        id: .[0].id, title: .[0].title,
        score: (avg(.score) | round), score_min: (map(.score) | min), score_max: (map(.score) | max),
        tokens: { input: (avg(.tokens.input)|round), output: (avg(.tokens.output)|round),
                  cache_read: (avg(.tokens.cache_read)|round), cache_creation: (avg(.tokens.cache_creation)|round),
                  total: (avg(.tokens.total)|round) },
        token_budget: .[0].token_budget, over_budget: any(.over_budget),
        cost_usd: avg(.cost_usd), turns: (avg(.turns)|round), seconds: (avg(.seconds)|round),
        checks: (. as $rs | [ $rs[0].checks[] | .name as $n | { name: $n, weight: .weight,
                     pass_rate: ([ $rs[] | .checks[] | select(.name == $n) | if .pass then 1 else 0 end ] | add / length) } ]),
        runs: map({ run, score, exit_code, tokens: .tokens.total })
    }) as $tasks
    | { version: $version, date: $date, agent: $agent, model: $model, profile: $profile, runs: $runs,
        summary: { score: ($tasks | avg(.score) | round), tokens: ($tasks | map(.tokens.total) | add),
                   cost_usd: ($tasks | map(.cost_usd) | add), over_budget: ($tasks | map(select(.over_budget) | .id)) },
        tasks: $tasks }' "$ROOT_TMP"/*.json > "$OUT"

echo ""
jq -r '"Toplam: ortalama puan \(.summary.score)/100, token \(.summary.tokens), maliyet $\(.summary.cost_usd * 100 | round / 100)"' "$OUT"
echo "Sonuç: $OUT"
$KEEP && echo "Çalışma klasörleri: $ROOT_TMP"
exit 0
