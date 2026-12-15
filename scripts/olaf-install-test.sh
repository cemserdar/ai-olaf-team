#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Kurulum testleri (profil, model seçimi, sürüm, yerel formatlar)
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

    echo "== [$impl] I. Orkestratör / diğerleri / ajan bazında model seçimi =="
    new_repo "i-$impl"; cd "$WORK/i-$impl" || exit 1
    run_init "$impl" --ide agents,claude,gemini --model orchestrator=claude-opus-5-5,default=sonnet,docs=gemini-3-pro-preview,qa=small > out.log 2>&1; rc=$?
    check "--model ile kurulum başarılı (rc=$rc)" '[ $rc -eq 0 ]'
    check "config: orchestrator/default/ajan ayarları" 'grep -qx "model.orchestrator=claude-opus-5-5" .olaf/config && grep -qx "model.default=sonnet" .olaf/config && grep -qx "model.docs=gemini-3-pro-preview" .olaf/config && grep -qx "model.qa=small" .olaf/config'
    check "Claude @pm gerçek model adıyla" 'grep -qx "model: claude-opus-5-5" .claude/agents/olaf-pm.md'
    check "Claude @backend default (sonnet)" 'grep -qx "model: sonnet" .claude/agents/olaf-backend.md'
    check "Claude @architect default'u alır (katalog large ezilir)" 'grep -qx "model: sonnet" .claude/agents/olaf-architect.md'
    check "Claude @qa ajan ayarı small → haiku" 'grep -qx "model: haiku" .claude/agents/olaf-qa.md'
    check "Claude @docs Gemini modeli → inherit" 'grep -qx "model: inherit" .claude/agents/olaf-docs.md'
    check "/pm komutu orkestratör modeliyle" 'grep -qx "model: claude-opus-5-5" .claude/skills/pm/SKILL.md && grep -qx "model: claude-opus-5-5" .claude/skills/orchestrate-parallel/SKILL.md'
    check "diğer komutlarda model satırı yok" '! grep -q "^model:" .claude/skills/report/SKILL.md'
    check "16 Gemini alt ajanı" '[ "$(count .gemini/agents "olaf-*.md")" = 16 ]'
    check "Gemini @docs gerçek model adıyla" 'grep -qx "model: gemini-3-pro-preview" .gemini/agents/olaf-docs.md'
    check "Gemini @qa small → flash-lite" 'grep -qx "model: flash-lite" .gemini/agents/olaf-qa.md'
    check "Gemini @backend Claude modeli → model satırı yok" '! grep -q "^model:" .gemini/agents/olaf-backend.md'
    check "yabancı model uyarısı bir kez" '[ "$(grep -c "sonnet. bir gemini modeli değil" out.log)" = 1 ]'
    check "agents.tsv etkin modelleri gösteriyor" 'grep -q "^pm	01	claude-opus-5-5	" .olaf/agents.tsv && grep -q "^docs	14	gemini-3-pro-preview	" .olaf/agents.tsv'
    check "özet satırı modelleri gösteriyor" 'grep -q "orkestratör=claude-opus-5-5, diğerleri=sonnet" out.log'
    check "Gemini dosyaları git dışında" '[ -z "$(git status --porcelain --untracked-files=all | grep -v out.log)" ]'
    run_init "$impl" > out.log 2>&1
    check "argümansız güncellemede seçimler korunur" 'grep -qx "model: claude-opus-5-5" .claude/agents/olaf-pm.md && grep -qx "model: haiku" .claude/agents/olaf-qa.md'
    run_init "$impl" --model "default=,pm=small,qa=bad value!,yok=large" > out.log 2>&1
    check "boş değer ayarı siler" '! grep -q "^model.default=" .olaf/config && grep -qx "model: opus" .claude/agents/olaf-architect.md'
    check "pm=small orkestratör olarak kaydedilir" 'grep -qx "model.orchestrator=small" .olaf/config && grep -qx "model: haiku" .claude/skills/pm/SKILL.md'
    check "geçersiz model adı reddedildi" 'grep -q "Geçersiz model adı" out.log && grep -qx "model.qa=small" .olaf/config'
    check "bilinmeyen ajan uyarısı" 'grep -q "Bilinmeyen ajan, model ayarı yok sayıldı: yok" out.log'
    printf '3\n0\ne\n\n-\n1\nclaude-haiku-5-5\n' | run_init "$impl" --models --profile minimal > out.log 2>&1; rc=$?
    check "etkileşimli seçici başarılı (rc=$rc)" '[ $rc -eq 0 ] && grep -q "Model seçimleri .olaf/config dosyasına kaydedildi" out.log'
    check "seçici: orkestratör small, default önerilene döndü" 'grep -qx "model.orchestrator=small" .olaf/config && ! grep -q "^model.default=" .olaf/config'
    check "seçici: ajan bazında (Enter, '-', 1, model adı)" '! grep -q "^model.architect=" .olaf/config && ! grep -q "^model.backend=" .olaf/config && grep -qx "model.qa=large" .olaf/config && grep -qx "model.docs=claude-haiku-5-5" .olaf/config'
    check "seçici sonrası alt ajanlar" 'grep -qx "model: opus" .claude/agents/olaf-architect.md && grep -qx "model: sonnet" .claude/agents/olaf-backend.md && grep -qx "model: opus" .claude/agents/olaf-qa.md && grep -qx "model: claude-haiku-5-5" .claude/agents/olaf-docs.md'
    run_init "$impl" --ide agents > out.log 2>&1
    check "gemini kapatılınca .gemini kaldırıldı" '[ ! -d .gemini ]'

    echo "== [$impl] G. Hatalı girdi =="
    run_init "$impl" --profile yok > out.log 2>&1; rc=$?
    check "bilinmeyen profil reddedildi" '[ $rc -ne 0 ] && grep -q "Bilinmeyen profil" out.log'

    echo "== [$impl] J. Git kancaları =="
    new_repo "j-$impl"; cd "$WORK/j-$impl" || exit 1
    git config user.email t@t; git config user.name t
    echo a > a.txt; git add a.txt; git commit -qm ilk > /dev/null 2>&1
    # Eski sürümün kancaları: pre-commit '|| true', post-commit sed (yeniden kurulumda güncellenmeli)
    mkdir -p .git/hooks
    printf '#!/usr/bin/env bash\n# >>> AI OLAF TEAM POST-COMMIT SYNC >>>\necho eski\n# <<< AI OLAF TEAM POST-COMMIT SYNC <<<\n' > .git/hooks/post-commit
    run_init "$impl" > /dev/null 2>&1
    check "post-commit bloğu güncellendi" '! grep -q "echo eski" .git/hooks/post-commit && grep -q ENVIRON .git/hooks/post-commit'
    echo b >> a.txt; git add a.txt; git commit -qm 'feat(api): a/b & c\1' > /dev/null 2>&1
    check "özel karakterli commit mesajı beyne yazıldı" 'grep -qF "Son Commit Mesajı: feat(api): a/b & c\1" .olaf/memory/project-brain.md'
    n0=$(git rev-list --count HEAD)
    git add -f .olaf/config > /dev/null 2>&1; git commit -qm yalnizca-olaf > out.log 2>&1; rc=$?
    check "yalnızca Olaf dosyası varken commit iptal edildi (boş commit yok)" '[ $rc -ne 0 ] && [ "$(git rev-list --count HEAD)" = "$n0" ] && grep -q "iptal" out.log'
    echo c >> a.txt; git add a.txt; git add -f .olaf/config > /dev/null 2>&1; git commit -qm karisik > /dev/null 2>&1
    check "karışık commit: Olaf dosyası çıkarıldı, kod commit edildi" '[ "$(git rev-list --count HEAD)" = "$((n0 + 1))" ] && ! git show --name-only HEAD | grep -q "^.olaf/"'
    cd "$WORK" || exit 1
done

if [ "${#IMPLS[@]}" -eq 2 ]; then
    echo "== H. bash ve PowerShell aynı dosyaları üretiyor =="
    for impl in sh ps; do
        new_repo "h-$impl"; cd "$WORK/h-$impl" || exit 1
        run_init "$impl" --profile web --add legal --ide all --model orchestrator=claude-opus-5-5,default=medium,docs=pro,qa=inherit > /dev/null 2>&1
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
