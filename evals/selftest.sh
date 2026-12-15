#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Kalite testi altyapısının kendi testi (yapay zekâ çağırmaz, CI'da koşar)
# ==============================================================================
# Olaf'ı geçici bir projeye kurar ve .olaf/evals/olaf-eval.sh'i kullanıcı gibi çalıştırır:
#  1. Kurulum: görevler dağıtılıyor, örnek çözümler (reference/) dağıtılmıyor.
#  2. Örnek çözüm (repo: evals/tasks/*/reference) her görevde 100 almalı.
#  3. Hiçbir şey yapılmazsa her görev en fazla 20 almalı.
#  4. report: önceki çalıştırmaya göre düşüşü yakalamalı (çıkış 1), düşüş yoksa 0.
#  5. Token: Claude Code kayıtlarından ölçüm ve --tokens; proje hafızası geri alınıyor.
# ==============================================================================
set -eo pipefail
EVAL_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$EVAL_SRC/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
ok()  { PASS=$((PASS + 1)); echo "  ✓ $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  ✗ $1"; }

export HOME="$TMP/home"; mkdir -p "$HOME"
git config --global user.email "selftest@example.com"; git config --global user.name "selftest"
P="$TMP/proje"; mkdir -p "$P"; cd "$P"; git init -q
bash "$REPO_DIR/scripts/olaf-init.sh" --ide claude --stack none < /dev/null > "$TMP/init.log" 2>&1 || { cat "$TMP/init.log"; exit 1; }
E=".olaf/evals/olaf-eval.sh"
git status --porcelain > "$TMP/status0"
TASKS=(); for d in "$EVAL_SRC"/tasks/*/; do TASKS+=("$(basename "$d")"); done

echo "== 1. Kurulum =="
[ -x "$E" ] && ok "olaf-eval.sh kuruldu" || bad "olaf-eval.sh yok"
[ -f .olaf/workflows/olaf-eval.md ] && ok "/olaf-eval iş akışı" || bad "/olaf-eval iş akışı yok"
[ -f .claude/skills/olaf-eval/SKILL.md ] && ok "Claude Code /olaf-eval komutu" || bad "Claude Code /olaf-eval komutu yok"
n="$(find .olaf/evals -name reference -o -name 'reference.answer.md' | wc -l | tr -d ' ')"
[ "$n" = 0 ] && ok "örnek çözümler dağıtılmadı" || bad "$n örnek çözüm dosyası projeye kopyalandı"
[ "$(bash "$E" list | wc -l | tr -d ' ')" = "${#TASKS[@]}" ] && ok "list: ${#TASKS[@]} görev" || bad "list"

solve() {   # $1 görev: örnek çözümü uygula
    local t="$1" W=".olaf/evals/work/$1"
    [ -d "$EVAL_SRC/tasks/$t/reference" ] && cp -R "$EVAL_SRC/tasks/$t/reference/." "$W/"
    [ -f "$EVAL_SRC/tasks/$t/reference.answer.md" ] && cp "$EVAL_SRC/tasks/$t/reference.answer.md" ".olaf/evals/work/$t.answer.md"
    return 0
}
score_of() { node -p "require('./.olaf/evals/results/' + require('fs').readFileSync('.olaf/evals/results/.current','utf8').trim() + '/$1.json').score"; }

echo "== 2. Örnek çözümler tam puan almalı =="
first=true
for t in "${TASKS[@]}"; do
    if $first; then bash "$E" start "$t" --new --label "selftest / reference" > /dev/null; first=false; else bash "$E" start "$t" > /dev/null; fi
    solve "$t"
    bash "$E" score "$t" --tokens 1000 > "$TMP/score.log" 2>&1 || { cat "$TMP/score.log"; exit 1; }
    sc="$(score_of "$t")"
    [ "$sc" = 100 ] && ok "$t: $sc" || { bad "$t: $sc (100 bekleniyordu)"; cat "$TMP/score.log"; }
done
bash "$E" report > "$TMP/report1.log" 2>&1 && ok "report (ilk çalıştırma) 0 ile bitti" || { bad "report"; cat "$TMP/report1.log"; }
sleep 1

echo "== 3. Boş çıktı puan almamalı (ve gerileme yakalanmalı) =="
first=true
for t in "${TASKS[@]}"; do
    if $first; then bash "$E" start "$t" --new --label "selftest / noop" > /dev/null; first=false; else bash "$E" start "$t" > /dev/null; fi
    bash "$E" score "$t" --tokens 1500 > /dev/null 2>&1
    sc="$(score_of "$t")"
    [ "$sc" -le 20 ] && ok "$t: $sc" || bad "$t: $sc (en fazla 20 bekleniyordu)"
done
if bash "$E" report > "$TMP/report2.log" 2>&1; then bad "report düşüşü yakalamadı"; else
    grep -q "KALİTE DÜŞTÜ" "$TMP/report2.log" && ok "report: kalite düşüşü → çıkış 1" || { bad "report çıktısı"; cat "$TMP/report2.log"; }
fi
grep -q "+50%" "$TMP/report2.log" && ok "report: token değişimi (+50%)" || bad "token değişimi gösterilmedi"
[ "$(grep -c . .olaf/evals/results/history.tsv)" = 3 ] && ok "history: 2 çalıştırma" || bad "history.tsv"
sleep 1

echo "== 4. Düşüş yoksa report 0 =="
t="${TASKS[0]}"
bash "$E" start "$t" --new > /dev/null; solve "$t"; bash "$E" score "$t" > /dev/null 2>&1
# Bu görev için önceki çalıştırma (noop) daha düşük: düşüş yok
bash "$E" report > "$TMP/report3.log" 2>&1 && ok "report: yükselişte 0" || { bad "report yükselişte başarısız"; cat "$TMP/report3.log"; }

echo "== 5. Token ölçümü ve hafıza geri alma =="
t="fix-overdue-bug"
bash "$E" start "$t" --new > /dev/null
CD="$HOME/.claude/projects/$(printf '%s' "$P" | sed 's/[^A-Za-z0-9]/-/g')"
mkdir -p "$CD/s1/subagents"
ts="$(node -e 'console.log(new Date(Date.now()+500).toISOString())')"
old="$(node -e 'console.log(new Date(Date.now()-86400000).toISOString())')"
{
    echo "{\"type\":\"assistant\",\"timestamp\":\"$old\",\"message\":{\"id\":\"m0\",\"usage\":{\"input_tokens\":999999}}}"
    echo "{\"type\":\"assistant\",\"timestamp\":\"$ts\",\"message\":{\"id\":\"m1\",\"usage\":{\"input_tokens\":100,\"output_tokens\":50,\"cache_read_input_tokens\":1000,\"cache_creation_input_tokens\":200}}}"
    echo "{\"type\":\"assistant\",\"timestamp\":\"$ts\",\"message\":{\"id\":\"m1\",\"usage\":{\"input_tokens\":100,\"output_tokens\":50,\"cache_read_input_tokens\":1000,\"cache_creation_input_tokens\":200}}}"
} > "$CD/s1.jsonl"
echo "{\"type\":\"assistant\",\"timestamp\":\"$ts\",\"message\":{\"id\":\"a1\",\"usage\":{\"input_tokens\":10,\"output_tokens\":5}}}" > "$CD/s1/subagents/agent-x.jsonl"
echo "TEST SIRASINDA YAZILDI" >> .olaf/memory/active-sprint.md
mkdir -p .olaf/outputs && echo x > .olaf/outputs/test-ciktisi.md
sleep 1
solve "$t"; bash "$E" score "$t" > /dev/null 2>&1
tk="$(node -p "require('./.olaf/evals/results/' + require('fs').readFileSync('.olaf/evals/results/.current','utf8').trim() + '/$t.json').tokens")"
[ "$tk" = 1365 ] && ok "Claude Code kayıtlarından token (ana + alt ajan, tekrarsız, aralık dışı hariç): $tk" || bad "token: $tk (1365 bekleniyordu)"
! grep -q "TEST SIRASINDA" .olaf/memory/active-sprint.md && ok "proje hafızası geri alındı" || bad "hafıza geri alınmadı"
[ ! -f .olaf/outputs/test-ciktisi.md ] && ok "outputs/ geri alındı" || bad "outputs/ geri alınmadı"

echo "== 6. Güncelleme sonuçları korur =="
bash "$REPO_DIR/scripts/olaf-init.sh" < /dev/null > "$TMP/init2.log" 2>&1 || { cat "$TMP/init2.log"; exit 1; }
[ -f .olaf/evals/results/history.tsv ] && ok "olaf-init yeniden çalışınca sonuçlar kaldı" || bad "sonuçlar silindi"
bash "$E" clean > /dev/null && [ ! -d .olaf/evals/work ] && ok "clean" || bad "clean"
git status --porcelain > "$TMP/status1"
diff -q "$TMP/status0" "$TMP/status1" > /dev/null && ok "projede iz yok (her şey .olaf/ içinde)" || { bad "projede iz kaldı"; diff "$TMP/status0" "$TMP/status1"; }

echo ""
echo "Sonuç: $PASS geçti, $FAIL kaldı"
[ "$FAIL" -eq 0 ]
