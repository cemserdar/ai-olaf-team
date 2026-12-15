#!/usr/bin/env bash
# CI smoke test: olaf-init.sh'i geçici bir klasörde (greenfield + brownfield + güncelleme) çalıştırır
# ve beklenen dosyaların oluştuğunu doğrular.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INIT="$REPO_DIR/scripts/olaf-init.sh"
export AI_OLAF_TEAM_DIR="$REPO_DIR"
EXPECTED_AGENTS=$(ls "$REPO_DIR"/base-agents/*.md | wc -l | tr -d ' ')
FAILS=0

fail() { echo "::error::$1"; FAILS=$((FAILS + 1)); }
must_exist() { [ -e "$1/$2" ] || fail "$3: '$2' oluşturulmadı"; }

check_common() {
    local dir="$1" label="$2"
    for p in .olaf/memory/project-brain.md .olaf/memory/active-sprint.md \
             .olaf/scripts/olaf-worktree.sh .olaf/scripts/olaf-query-memory.sh \
             .agent/workflows/pm.md .agent/workflows/olaf-train.md \
             AGENTS.md GEMINI.md .cursorrules .clinerules .idx/airules.md \
             .gemini/styleguide.md .github/copilot-instructions.md \
             .vscode/tasks.json .gitignore .git/hooks/pre-commit .git/hooks/post-commit; do
        must_exist "$dir" "$p" "$label"
    done
    local n
    n=$(ls "$dir"/.olaf/base-agents/*.md 2>/dev/null | wc -l | tr -d ' ')
    [ "$n" = "$EXPECTED_AGENTS" ] || fail "$label: base-agents sayısı $n (beklenen $EXPECTED_AGENTS)"
    n=$(ls "$dir"/.olaf/learned-skills/*-skills.md 2>/dev/null | wc -l | tr -d ' ')
    [ "$n" = "$EXPECTED_AGENTS" ] || fail "$label: learned-skills sayısı $n (beklenen $EXPECTED_AGENTS)"
    grep -q "AI OLAF TEAM" "$dir/.gitignore" || fail "$label: .gitignore izolasyon bloğu yok"
    grep -q "AI OLAF TEAM PRE-COMMIT GUARD" "$dir/.git/hooks/pre-commit" || fail "$label: pre-commit guard yok"
    if grep -rl "{{AGENT_NAME}}\|{{PROJECT_NAME}}" "$dir/.olaf/learned-skills" "$dir/.olaf/memory" >/dev/null 2>&1; then
        fail "$label: doldurulmamış şablon yer tutucusu kaldı"
    fi
}

new_repo() {
    local dir
    dir="$(mktemp -d)/$1"
    mkdir -p "$dir"
    git -C "$dir" init -q
    echo "$dir"
}

run_init() {
    local dir="$1" log="$2"
    if ! (cd "$dir" && bash "$INIT") >"$log" 2>&1; then
        cat "$log"
        fail "olaf-init.sh hata kodu ile çıktı ($dir)"
        return 1
    fi
}

echo "▶ Greenfield"
G="$(new_repo greenfield-demo)"
run_init "$G" /tmp/olaf-green.log
check_common "$G" greenfield
[ ! -f "$G/.olaf/memory/TRAINING_REQUIRED.flag" ] || fail "greenfield: TRAINING_REQUIRED.flag olmamalı"
grep -q "greenfield-demo" "$G/.olaf/memory/project-brain.md" || fail "greenfield: proje adı project-brain.md'ye yazılmadı"

echo "▶ Brownfield"
B="$(new_repo brownfield-demo)"
echo '{"name":"demo","dependencies":{"react":"18.0.0"}}' > "$B/package.json"
run_init "$B" /tmp/olaf-brown.log
check_common "$B" brownfield
[ -f "$B/.olaf/memory/TRAINING_REQUIRED.flag" ] || fail "brownfield: TRAINING_REQUIRED.flag oluşmadı"
grep -q "React" "$B/.olaf/memory/project-brain.md" || fail "brownfield: React tespiti project-brain.md'de yok"

echo "▶ Güncelleme (ikinci çalıştırma)"
echo "PROJEYE-OZEL-NOT" >> "$B/.olaf/learned-skills/backend-skills.md"
run_init "$B" /tmp/olaf-update.log
grep -q "PROJEYE-OZEL-NOT" "$B/.olaf/learned-skills/backend-skills.md" || fail "güncelleme: learned-skills korunmadı"
n=$(grep -c ">>> AI OLAF TEAM - LOCAL WORKSPACE" "$B/.gitignore")
[ "$n" = "1" ] || fail "güncelleme: .gitignore bloğu $n kez eklendi (beklenen 1)"
n=$(grep -c ">>> AI OLAF TEAM PRE-COMMIT GUARD" "$B/.git/hooks/pre-commit")
[ "$n" = "1" ] || fail "güncelleme: pre-commit guard $n kez eklendi (beklenen 1)"

if [ "$FAILS" -gt 0 ]; then
    echo "❌ $FAILS kontrol başarısız"
    exit 1
fi
echo "✅ olaf-init.sh smoke testi geçti"
