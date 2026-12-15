#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Kurulum testleri (profil, model katmanı, sürüm, yerel formatlar)
# ==============================================================================
# olaf-init / olaf-update / olaf-status betiklerini geçici git depolarında dener.
# pwsh kuruluysa aynı senaryolar PowerShell sürümüyle de çalıştırılır ve iki
# sürümün ürettiği dosyalar birebir karşılaştırılır.
#
# Kullanım:  bash scripts/olaf-install-test.sh
# ==============================================================================
set -u

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export AI_OLAF_TEAM_DIR="$REPO"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
PASS=0
FAIL=0

ok()   { PASS=$((PASS + 1)); echo "  ✓ $1"; }
bad()  { FAIL=$((FAIL + 1)); echo "  ✗ $1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

IMPLS=(sh)
if command -v pwsh >/dev/null 2>&1; then IMPLS+=(ps); else echo "(pwsh yok: yalnızca bash sürümü test ediliyor)"; fi

run_init() {   # run_init <impl> <args...>
    local impl="$1"; shift
    if [ "$impl" = sh ]; then bash "$REPO/scripts/olaf-init.sh" "$@"
    else pwsh -NoProfile -File "$REPO/scripts/olaf-init.ps1" "$@"; fi
}
run_update() {
    local impl="$1"; shift
    if [ "$impl" = sh ]; then bash "$REPO/scripts/olaf-update.sh" "$@"
    else pwsh -NoProfile -File "$REPO/scripts/olaf-update.ps1" "$@"; fi
}
run_status() {
    local impl="$1"; shift
    if [ "$impl" = sh ]; then bash "$REPO/scripts/olaf-status.sh" "$@"
    else pwsh -NoProfile -File "$REPO/scripts/olaf-status.ps1" "$@"; fi
}
new_repo() { rm -rf "$WORK/$1"; mkdir -p "$WORK/$1"; git -C "$WORK/$1" init -q; }
count() { find "$1" -maxdepth 1 -type f -name "$2" 2>/dev/null | wc -l | tr -d ' '; }

for impl in "${IMPLS[@]}"; do
    echo "== [$impl] A. Varsayılan kurulum =="
    new_repo "a-$impl"; cd "$WORK/a-$impl" || exit 1
    run_init "$impl" > out.log 2>&1; rc=$?
    check "olaf-init başarılı (rc=$rc)" '[ $rc -eq 0 ]'
    check "16 ajan kuruldu" '[ "$(count .olaf/base-agents "*-agent.md")" = 16 ]'
    check "kökte yalnızca AGENTS.md (+ .olaf, out.log)" '[ "$(ls -A | grep -v -e "^.git$" -e "^.olaf$" -e "^out.log$" | tr "\n" " ")" = "AGENTS.md " ]'
    check "OLAF.md ajan listesi dolduruldu" 'grep -q "^@pm 01 · @architect 02" .olaf/OLAF.md && ! grep -q "{{AGENT_LIST}}" .olaf/OLAF.md'
    check "sürüm dosyası yazıldı" 'grep -q "^version=$(cat "$REPO/VERSION")$" .olaf/version'
    check "dosya özeti yazıldı" '[ -s .olaf/manifest.sha256 ]'
    check "config: profile=full" 'grep -qx "profile=full" .olaf/config'

    echo "== [$impl] B. Profil + Claude/skills yerel formatları =="
    new_repo "b-$impl"; cd "$WORK/b-$impl" || exit 1
    run_init "$impl" --profile minimal --ide agents,claude,skills > out.log 2>&1; rc=$?
    check "minimal profil kuruldu (rc=$rc)" '[ $rc -eq 0 ]'
    check "5 ajan DNA dosyası" '[ "$(count .olaf/base-agents "*-agent.md")" = 5 ]'
    check "agents.tsv 5 satır" '[ "$(grep -vc "^#" .olaf/agents.tsv)" = 5 ]'
    check "5 Claude alt ajanı" '[ "$(count .claude/agents "olaf-*.md")" = 5 ]'
    check "@docs alt ajanı haiku (small)" 'grep -qx "model: haiku" .claude/agents/olaf-docs.md'
    check "@architect alt ajanı opus (large)" 'grep -qx "model: opus" .claude/agents/olaf-architect.md'
    check "Claude skill /pm" 'grep -qx "name: pm" .claude/skills/pm/SKILL.md'
    check "Agent Skills /olaf-train" 'grep -qx "name: olaf-train" .agents/skills/olaf-train/SKILL.md'
    check "yerel dosyalar git dışında" '[ -z "$(git status --porcelain --untracked-files=all | grep -v out.log)" ]'

    echo "== [$impl] C. Model katmanı ayarı korunur =="
    echo "model.docs=large" >> .olaf/config
    run_init "$impl" > out.log 2>&1
    check "model.docs=large → opus" 'grep -qx "model: opus" .claude/agents/olaf-docs.md'
    check "config'deki model ayarı korundu" 'grep -qx "model.docs=large" .olaf/config'
    check "agents.tsv etkin katmanı gösteriyor" 'grep -q "^docs	14	large	" .olaf/agents.tsv'

    echo "== [$impl] D. Elle değişiklik yedeklenir ve olaf-status bildirir =="
    echo "# elle eklenen satır" >> .olaf/base-agents/14-docs-agent.md
    st="$(run_status "$impl" 2>&1)"
    check "status değişikliği bildiriyor" 'echo "$st" | grep -q "base-agents/14-docs-agent.md elle değiştirilmiş"'
    run_update "$impl" > out.log 2>&1; rc=$?
    check "olaf-update başarılı (rc=$rc)" '[ $rc -eq 0 ]'
    check "yedek alındı" '[ -n "$(find .olaf/custom/backup -name 14-docs-agent.md)" ] && grep -q "elle eklenen" "$(find .olaf/custom/backup -name 14-docs-agent.md | head -n1)"'
    check "dosya merkezi sürüme döndü" 'cmp -s .olaf/base-agents/14-docs-agent.md "$REPO/base-agents/14-docs-agent.md"'
    st="$(run_status "$impl" 2>&1)"
    check "status temiz" 'echo "$st" | grep -q "elle değişiklik yok"'

    echo "== [$impl] E. --add / --remove ve hafıza koruması =="
    echo "# öğrenilmiş kural" >> .olaf/learned-skills/qa-skills.md
    run_init "$impl" --remove qa,pm --add legal > out.log 2>&1
    check "@qa DNA kaldırıldı" '[ ! -f .olaf/base-agents/12-qa-agent.md ] && [ ! -f .olaf/base-agents/train/12-qa-agent.md ]'
    check "@qa hafızası korundu" 'grep -q "öğrenilmiş kural" .olaf/learned-skills/qa-skills.md'
    check "@pm kaldırılamadı" '[ -f .olaf/base-agents/01-pm-agent.md ] && grep -q "kaldırılamaz" out.log'
    check "@legal eklendi" '[ -f .olaf/base-agents/15-legal-agent.md ] && [ -f .claude/agents/olaf-legal.md ]'
    check "olaf-qa alt ajanı kaldırıldı" '[ ! -f .claude/agents/olaf-qa.md ]'
    check "profil custom oldu" 'grep -qx "profile=custom" .olaf/config && grep -qx "agents=pm,architect,backend,docs,legal" .olaf/config'

    echo "== [$impl] F. Köprüyü kapatınca kullanıcının dosyalarına dokunulmaz =="
    mkdir -p .claude/skills/benim && printf -- '---\nname: benim\n---\nkendi skill dosyam\n' > .claude/skills/benim/SKILL.md
    run_init "$impl" --ide agents > out.log 2>&1
    check "Olaf alt ajanları silindi" '[ ! -d .claude/agents ]'
    check "Olaf skill'leri silindi" '[ ! -d .claude/skills/pm ] && [ ! -d .agents ]'
    check "kullanıcının skill'i duruyor" '[ -f .claude/skills/benim/SKILL.md ]'
    check "CLAUDE.md kaldırıldı" '[ ! -f CLAUDE.md ]'

    echo "== [$impl] G. Hatalı girdi =="
    run_init "$impl" --profile yok > out.log 2>&1; rc=$?
    check "bilinmeyen profil reddedildi" '[ $rc -ne 0 ] && grep -q "Bilinmeyen profil" out.log'
done

if [ "${#IMPLS[@]}" -eq 2 ]; then
    echo "== H. bash ve PowerShell aynı dosyaları üretiyor =="
    for impl in sh ps; do
        new_repo "h-$impl"; cd "$WORK/h-$impl" || exit 1
        run_init "$impl" --profile web --add legal --ide all > /dev/null 2>&1
    done
    cd "$WORK" || exit 1
    list() { (cd "$1" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort); }
    check "aynı dosya listesi" '[ "$(list h-sh)" = "$(list h-ps)" ]'
    DIFFS=""
    while IFS= read -r f; do
        case "$f" in *project-brain.md|*active-sprint.md|*learned-skills/*|*/version|*manifest.sha256) continue ;; esac
        cmp -s "h-sh/$f" "h-ps/$f" || DIFFS="$DIFFS $f"
    done < <(list h-sh)
    check "aynı içerik (tarih içeren dosyalar hariç)${DIFFS:+:$DIFFS}" '[ -z "$DIFFS" ]'
    check "aynı dosya özeti" '[ "$(LC_ALL=C sort h-sh/.olaf/manifest.sha256)" = "$(LC_ALL=C sort h-ps/.olaf/manifest.sha256)" ]'
    check "aynı .git/info/exclude" 'cmp -s h-sh/.git/info/exclude h-ps/.git/info/exclude'
fi

echo ""
echo "TEST ÖZETİ: $PASS GEÇTİ, $FAIL BAŞARISIZ"
[ "$FAIL" -eq 0 ]
