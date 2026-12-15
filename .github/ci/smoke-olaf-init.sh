#!/usr/bin/env bash
# CI smoke test: olaf-init.sh'i geçici klasörlerde (greenfield, brownfield, güncelleme, --ide all)
# çalıştırır ve tek klasör (.olaf/) düzeninin beklendiği gibi oluştuğunu doğrular.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INIT="$REPO_DIR/scripts/olaf-init.sh"
export AI_OLAF_TEAM_DIR="$REPO_DIR"
EXPECTED_AGENTS=$(grep -vc '^#' "$REPO_DIR/core/agents.tsv")
FAILS=0

fail() { echo "::error::$1"; FAILS=$((FAILS + 1)); }
must_exist() { [ -e "$1/$2" ] || fail "$3: '$2' oluşturulmadı"; }
must_not_exist() { [ ! -e "$1/$2" ] || fail "$3: '$2' oluşmamalıydı"; }

check_common() {
    local dir="$1" label="$2"
    for p in .olaf/OLAF.md .olaf/agents.tsv .olaf/config .olaf/version .olaf/manifest.sha256 .olaf/.gitignore \
             .olaf/memory/project-brain.md .olaf/memory/active-sprint.md \
             .olaf/scripts/olaf-worktree.sh .olaf/scripts/olaf-query-memory.sh .olaf/scripts/olaf-status.sh \
             .olaf/workflows/pm.md .olaf/workflows/olaf-train.md .olaf/rules/git-isolation.md \
             AGENTS.md .git/hooks/pre-commit .git/hooks/post-commit; do
        must_exist "$dir" "$p" "$label"
    done
    # Tek klasör: varsayılan kurulumda kökte AGENTS.md dışında Olaf dosyası olmaz
    for p in GEMINI.md CLAUDE.md .cursorrules .clinerules .idx .gemini .github .agent .agents .vscode .claude .gitignore; do
        must_not_exist "$dir" "$p" "$label"
    done
    local n
    n=$(ls "$dir"/.olaf/base-agents/*-agent.md 2>/dev/null | wc -l | tr -d ' ')
    [ "$n" = "$EXPECTED_AGENTS" ] || fail "$label: base-agents sayısı $n (beklenen $EXPECTED_AGENTS)"
    n=$(ls "$dir"/.olaf/learned-skills/*-skills.md 2>/dev/null | wc -l | tr -d ' ')
    [ "$n" = "$EXPECTED_AGENTS" ] || fail "$label: learned-skills sayısı $n (beklenen $EXPECTED_AGENTS)"
    grep -q "AI OLAF TEAM PRE-COMMIT GUARD" "$dir/.git/hooks/pre-commit" || fail "$label: pre-commit guard yok"
    grep -q "^/.olaf/$" "$dir/.git/info/exclude" || fail "$label: .git/info/exclude içinde /.olaf/ yok"
    grep -q "{{AGENT_LIST}}" "$dir/.olaf/OLAF.md" && fail "$label: OLAF.md ajan listesi doldurulmadı"
    if grep -rl "{{AGENT_NAME}}\|{{PROJECT_NAME}}" "$dir/.olaf/learned-skills" "$dir/.olaf/memory" >/dev/null 2>&1; then
        fail "$label: doldurulmamış şablon yer tutucusu kaldı"
    fi
    [ -z "$(git -C "$dir" status --porcelain --untracked-files=all)" ] || fail "$label: Olaf dosyaları git status'ta görünüyor"
    return 0
}

new_repo() {
    local dir
    dir="$(mktemp -d)/$1"
    mkdir -p "$dir"
    git -C "$dir" init -q
    echo "$dir"
}

run_init() {
    local dir="$1" log="$2"; shift 2
    if ! (cd "$dir" && bash "$INIT" "$@") >"$log" 2>&1; then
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
git -C "$B" add package.json && git -C "$B" -c user.name=CI -c user.email=ci@example.com commit -qm init
run_init "$B" /tmp/olaf-brown.log
check_common "$B" brownfield
[ -f "$B/.olaf/memory/TRAINING_REQUIRED.flag" ] || fail "brownfield: TRAINING_REQUIRED.flag oluşmadı"
grep -q "React" "$B/.olaf/memory/project-brain.md" || fail "brownfield: React tespiti project-brain.md'de yok"
grep -q "profile web" /tmp/olaf-brown.log || fail "brownfield: web profili önerilmedi"

echo "▶ Güncelleme (ikinci çalıştırma)"
echo "PROJEYE-OZEL-NOT" >> "$B/.olaf/learned-skills/backend-skills.md"
run_init "$B" /tmp/olaf-update.log
grep -q "PROJEYE-OZEL-NOT" "$B/.olaf/learned-skills/backend-skills.md" || fail "güncelleme: learned-skills korunmadı"
n=$(grep -c ">>> AI OLAF TEAM PRE-COMMIT GUARD" "$B/.git/hooks/pre-commit")
[ "$n" = "1" ] || fail "güncelleme: pre-commit guard $n kez eklendi (beklenen 1)"
n=$(grep -c ">>> AI OLAF TEAM - LOCAL ISOLATION" "$B/.git/info/exclude")
[ "$n" = "1" ] || fail "güncelleme: exclude bloğu $n kez eklendi (beklenen 1)"
check_common "$B" güncelleme

echo "▶ Pre-commit koruması"
(cd "$B" && git add -f .olaf AGENTS.md && git -c user.name=CI -c user.email=ci@example.com commit -qm "deneme" >/dev/null 2>&1) || true
[ -z "$(git -C "$B" ls-files .olaf AGENTS.md)" ] || fail "pre-commit: Olaf dosyaları commit'e girdi"

echo "▶ --ide all"
A="$(new_repo ide-all-demo)"
run_init "$A" /tmp/olaf-all.log --ide all
for p in AGENTS.md CLAUDE.md GEMINI.md .github/copilot-instructions.md .vscode/tasks.json \
         .agents/workflows/pm.md .agents/skills/pm/SKILL.md .claude/skills/pm/SKILL.md .claude/agents/olaf-pm.md; do
    must_exist "$A" "$p" "ide-all"
done
[ -z "$(git -C "$A" status --porcelain --untracked-files=all)" ] || fail "ide-all: köprüler git status'ta görünüyor"
run_init "$A" /tmp/olaf-none.log --ide none
for p in AGENTS.md CLAUDE.md GEMINI.md .github .vscode .agents .claude; do
    must_not_exist "$A" "$p" "ide-none"
done

echo "▶ olaf-status"
(cd "$B" && bash "$REPO_DIR/scripts/olaf-status.sh") > /tmp/olaf-status.log 2>&1 || { cat /tmp/olaf-status.log; fail "olaf-status hata verdi"; }
grep -q "Sürüm        : $(cat "$REPO_DIR/VERSION")" /tmp/olaf-status.log || fail "olaf-status sürümü göstermiyor"

if [ "$FAILS" -gt 0 ]; then
    echo "❌ $FAILS kontrol başarısız"
    exit 1
fi
echo "✅ olaf-init.sh smoke testi geçti"
