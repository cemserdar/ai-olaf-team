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
    # Hata geçmişi: sonnet @backend için elenir; elle seçilen @qa ve Gemini tarafı değişmez
    for n in 1 2 3; do printf '%s\treview\tTASK-0%s\tbackend\tsonnet\t1\t1\t0\t\n%s\treview\tTASK-1%s\tqa\topus\t2\t0\t0\t\n' "$(date +%F)" $n "$(date +%F)" $n; done > .olaf/memory/model-log.tsv
    run_init "$impl" --model orchestrator=auto > out.log 2>&1
    check "hata geçmişi: @backend opus'a çıktı" 'grep -qx "model: opus" .claude/agents/olaf-backend.md && grep -q "^backend	04	medium	" .olaf/agents.tsv'
    check "hata geçmişi araca özel (Gemini @backend flash)" 'grep -qx "model: flash" .gemini/agents/olaf-backend.md'
    check "elle seçilen model geçmişe rağmen korunur" 'grep -qx "model: opus" .claude/agents/olaf-qa.md && grep -q "^qa	12	large	" .olaf/agents.tsv'
    check "orchestrator=auto → /pm opus" 'grep -qx "model: opus" .claude/skills/pm/SKILL.md'
    run_init "$impl" --model orchestrator=inherit > out.log 2>&1
    check "orchestrator=inherit → /pm oturum modeliyle" '! grep -q "^model:" .claude/skills/pm/SKILL.md'
    check "olaf-model ve models.conf kuruldu, geçmiş korundu" '[ -f .olaf/scripts/olaf-model.ps1 ] && [ -f .olaf/models.conf ] && [ "$(wc -l < .olaf/memory/model-log.tsv | tr -d " ")" = 6 ]'
    run_init "$impl" --ide agents > out.log 2>&1
    check "gemini kapatılınca .gemini kaldırıldı" '[ ! -d .gemini ]'

    echo "== [$impl] M. Cursor, Copilot ve Codex alt ajanları =="
    new_repo "m-$impl"; cd "$WORK/m-$impl" || exit 1
    mkdir -p .github/agents .codex && echo "kendi ajanım" > .github/agents/benim.agent.md && echo "kendi" > .codex/config.toml && echo "elle" > .github/agents/olaf-qa.agent.md
    git add -A && git commit -qm kendi
    run_init "$impl" --ide cursor,copilot,codex --model backend=sonnet,architect=claude-opus-5-5,docs=gpt-6-luna > out.log 2>&1
    check "AGENTS.md eklendi" 'grep -qx "ide=agents,cursor,copilot,codex" .olaf/config && [ -f AGENTS.md ]'
    check "katman → aracın modeli" 'grep -qx "model: grok-4.7" .cursor/agents/olaf-db.md && grep -qx "model: claude-sonnet-5.5" .github/agents/olaf-db.agent.md && grep -qx "model = \"gpt-6.2-sol\"" .codex/agents/olaf-db.toml'
    check "kısa ad (sonnet) çevrilir, Codex'te ana model" 'grep -qx "model: claude-sonnet-5-6" .cursor/agents/olaf-backend.md && grep -qx "model: claude-sonnet-5.5" .github/agents/olaf-backend.agent.md && ! grep -q "^model" .codex/agents/olaf-backend.toml'
    check "tam ad araca göre yazılır" 'grep -qx "model: claude-opus-5-5" .cursor/agents/olaf-architect.md && grep -qx "model: claude-opus-5.5" .github/agents/olaf-architect.agent.md && grep -qx "model: gpt-6-luna" .cursor/agents/olaf-docs.md'
    check "kullanıcının aynı adlı dosyasına dokunulmaz" '[ "$(cat .github/agents/olaf-qa.agent.md)" = elle ] && grep -q "olaf-qa.agent.md size ait" out.log'
    check "git temiz" '[ -z "$(git status --porcelain --untracked-files=all | grep -v out.log)" ]'
    if command -v python3 >/dev/null 2>&1 && python3 -c 'import tomllib' 2>/dev/null; then
        check "Codex dosyaları geçerli TOML" 'python3 -I -c "import tomllib,glob,sys; fs=glob.glob(\".codex/agents/olaf-*.toml\"); [tomllib.load(open(f,\"rb\"))[\"developer_instructions\"] for f in fs]; sys.exit(len(fs)!=16)"'
    fi
    echo "tier.cursor.medium=claude-sonnet-5-6" >> .olaf/config
    run_init "$impl" > out.log 2>&1
    check "tier.cursor.medium ayarı" 'grep -qx "model: claude-sonnet-5-6" .cursor/agents/olaf-db.md && grep -qx "tier.cursor.medium=claude-sonnet-5-6" .olaf/config'
    run_init "$impl" --ide agents > out.log 2>&1
    check "kapatınca yalnızca Olaf dosyaları gider" '[ ! -d .cursor ] && [ ! -d .codex/agents ] && [ -f .codex/config.toml ] && [ -f .github/agents/benim.agent.md ] && [ -f .github/agents/olaf-qa.agent.md ] && [ ! -f .github/agents/olaf-pm.agent.md ]'

    echo "== [$impl] K. Teknoloji tespiti ve paketleri =="
    new_repo "k1-$impl"; cd "$WORK/k1-$impl" || exit 1
    run_init "$impl" > out.log 2>&1
    check "boş proje: teknoloji seçilmedi" 'grep -qx "stack=" .olaf/config && grep -qx "stack.mode=auto" .olaf/config && [ ! -d .olaf/stack ]'
    check "boş proje: OLAF.md ve /stack önerisi" 'grep -q "^Teknoloji: henüz seçilmedi\." .olaf/OLAF.md && grep -q "/stack" out.log'
    check "/stack iş akışı ve öneri kuralı kuruldu" '[ -f .olaf/workflows/stack.md ] && [ -f .olaf/rules/stack-advisor.md ] && [ -f .olaf/stacks.tsv ]'
    mkdir -p src/Api client node_modules/x && echo "<Project/>" > src/Api/Api.csproj
    echo '{"dependencies":{"react":"18","vite":"5"}}' > client/package.json
    echo '{"dependencies":{"vue":"3"}}' > node_modules/x/package.json
    run_init "$impl" > out.log 2>&1
    check ".NET + React tespit edildi (node_modules atlandı)" 'grep -qx "stack=dotnet,react" .olaf/config'
    st="$(run_status "$impl" 2>&1)"
    check "olaf-status teknolojiyi gösteriyor" 'echo "$st" | grep -q "^Teknoloji    : dotnet, react (auto)$"'
    check "OLAF.md teknolojiyi gösteriyor" 'grep -q "^Teknoloji: dotnet, react\." .olaf/OLAF.md'
    check "@backend yalnızca .NET kuralları" 'grep -q "^## .NET / C#" .olaf/stack/backend.md && ! grep -q "^## React" .olaf/stack/backend.md'
    check "@frontend yalnızca React kuralları" 'grep -q "^## React / Next.js" .olaf/stack/frontend.md && ! grep -q "^## .NET" .olaf/stack/frontend.md'
    check "@mobile için dosya yok (mobil teknoloji yok)" '[ ! -f .olaf/stack/mobile.md ] && [ ! -f .olaf/stack/pm.md ]'
    check "tek paketli dosya küçük (< 1500 bayt)" '[ "$(wc -c < .olaf/stack/backend.md)" -lt 1500 ]'
    check "teknoloji dosyaları dosya özetinde" 'grep -q "  stack/backend.md$" .olaf/manifest.sha256 && grep -q "  stacks.tsv$" .olaf/manifest.sha256'
    run_init "$impl" --stack "Spring Boot, Vue.js,elixir" > out.log 2>&1
    check "--stack elle seçim (takma adlar, bilinmeyen sonda)" 'grep -qx "stack=java,vue,elixir" .olaf/config && grep -qx "stack.mode=manual" .olaf/config'
    check "paketi olmayan teknoloji bildirildi" 'grep -q "Paketi olmayan teknoloji: elixir" out.log'
    check "eski paket dosyaları kaldırıldı" '! grep -q "^## .NET" .olaf/stack/backend.md && grep -q "^## Java" .olaf/stack/backend.md && grep -q "^## Vue" .olaf/stack/frontend.md'
    run_init "$impl" > out.log 2>&1
    check "argümansız güncellemede elle seçim korunur" 'grep -qx "stack=java,vue,elixir" .olaf/config'
    run_init "$impl" --stack auto --profile minimal > out.log 2>&1
    check "--stack auto yeniden tespit eder" 'grep -qx "stack=dotnet,react" .olaf/config && grep -qx "stack.mode=auto" .olaf/config'
    check "yalnızca kurulu ajanlara dosya" '[ "$(ls .olaf/stack | tr "\n" " ")" = "architect.md backend.md qa.md " ]'
    run_init "$impl" --stack none > out.log 2>&1
    check "--stack none paketleri kaldırır" 'grep -qx "stack=" .olaf/config && [ ! -d .olaf/stack ] && ! grep -q "  stack/" .olaf/manifest.sha256'

    new_repo "k2-$impl"; cd "$WORK/k2-$impl" || exit 1
    mkdir -p android/app ios/Runner.xcodeproj && echo "dependencies:\n  flutter:" > pubspec.yaml
    echo "apply plugin: 'com.android.application'" > android/app/build.gradle && echo "x" > ios/Runner.xcodeproj/project.pbxproj
    run_init "$impl" > out.log 2>&1
    check "Flutter: android/ios klasörleri yerel sayılmaz" 'grep -qx "stack=flutter" .olaf/config'
    new_repo "k3-$impl"; cd "$WORK/k3-$impl" || exit 1
    mkdir -p app && echo "plugins { id 'com.android.application' }" > app/build.gradle.kts
    run_init "$impl" > out.log 2>&1
    check "yerel Android tespit edildi" 'grep -qx "stack=android" .olaf/config'
    new_repo "k4-$impl"; cd "$WORK/k4-$impl" || exit 1
    mkdir -p android/app backend web && echo '{"dependencies":{"react":"18","react-native":"0.76","expo":"52"}}' > package.json
    echo "apply plugin: 'com.android.application'" > android/app/build.gradle
    echo "fastapi" > backend/requirements.txt && echo '{"dependencies":{"next":"15","react":"19"}}' > web/package.json
    run_init "$impl" > out.log 2>&1
    check "React Native + Python + Next.js (React+Node)" 'grep -qx "stack=node,python,react,react-native" .olaf/config'
    new_repo "k5-$impl"; cd "$WORK/k5-$impl" || exit 1
    echo '{"name":"todo","scripts":{"start":"node server.js"}}' > package.json
    run_init "$impl" > out.log 2>&1
    check "bağımlılıksız Node projesi" 'grep -qx "stack=node" .olaf/config'
    new_repo "k6-$impl"; cd "$WORK/k6-$impl" || exit 1
    mkdir -p scripts .claude/engines/web && printf 'config_version=5\n' > project.godot
    echo 'extends Node' > scripts/Main.gd && echo '<Project Sdk="Godot.NET.Sdk/4.7.0" />' > Game.csproj
    echo '{"dependencies":{"react":"18"}}' > .claude/engines/web/package.json
    run_init "$impl" > out.log 2>&1
    check "Godot tespit edildi (.csproj .NET sayılmaz, .claude/ taranmaz)" 'grep -qx "stack=godot" .olaf/config'
    check "Godot paketi @frontend ve @qa'ya" 'grep -q "^## Godot" .olaf/stack/frontend.md && grep -q "^## Godot" .olaf/stack/qa.md'
    check "oyun projesine game profili önerildi" 'grep -q "olaf-init --profile game" out.log'
    run_init "$impl" --profile game > out.log 2>&1
    check "game profili 10 ajan, @db/@mobile yok" '[ "$(count .olaf/base-agents "*-agent.md")" = 10 ] && [ ! -f .olaf/base-agents/05-db-agent.md ] && [ ! -f .olaf/base-agents/08-mobile-agent.md ]'
    new_repo "k7-$impl"; cd "$WORK/k7-$impl" || exit 1
    mkdir -p ProjectSettings Assets/Scripts && echo "m_EditorVersion: 6000.0.1f1" > ProjectSettings/ProjectVersion.txt
    echo 'class A {}' > Assets/Scripts/A.cs && echo '' > Assembly-CSharp.csproj && echo '{"FileVersion":3}' > Shooter.uproject
    run_init "$impl" > out.log 2>&1
    check "Unity + Unreal tespit edildi (.NET yok)" 'grep -qx "stack=unity,unreal" .olaf/config'

    echo "== [$impl] L. Projede CLAUDE.md varken Claude Code köprüsü =="
    new_repo "l-$impl"; cd "$WORK/l-$impl" || exit 1
    printf '# Proje kuralları\n' > CLAUDE.md
    git add CLAUDE.md && git -c user.email=t@t -c user.name=t commit -qm ilk
    run_init "$impl" > out.log 2>&1
    check "CLAUDE.local.md işaretçisi yazıldı" 'grep -qF "AI OLAF TEAM (olaf-init" CLAUDE.local.md && grep -q "CLAUDE.local.md" out.log'
    check "izlenen CLAUDE.md değişmedi" '[ -z "$(git status --porcelain CLAUDE.md)" ] && [ "$(cat CLAUDE.md)" = "# Proje kuralları" ]'
    check "CLAUDE.local.md git dışında" 'grep -qx "/CLAUDE.local.md" .git/info/exclude && [ -z "$(git status --porcelain CLAUDE.local.md)" ]'
    run_init "$impl" --ide agents,claude > out.log 2>&1
    check "--ide claude seçilince CLAUDE.local.md kalkar" '[ ! -f CLAUDE.local.md ] && grep -qF "AI OLAF TEAM (olaf-init" CLAUDE.md'
    run_init "$impl" --ide agents > out.log 2>&1
    check "yeniden agents: CLAUDE.md bloğu kalkar, CLAUDE.local.md döner" '[ "$(cat CLAUDE.md)" = "# Proje kuralları" ] && [ -f CLAUDE.local.md ]'
    new_repo "l2-$impl"; cd "$WORK/l2-$impl" || exit 1
    run_init "$impl" > out.log 2>&1
    check "CLAUDE.md yoksa CLAUDE.local.md yazılmaz" '[ ! -f CLAUDE.local.md ]'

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

echo "== S. Ajan DNA'ları teknolojiden bağımsız, paketler tutarlı =="
cd "$REPO" || exit 1
check "ana DNA'larda teknolojiye özel kural yok" '! grep -lE "AsNoTracking|IQueryable|useEffect|FlatList|withAutomaticReconnect|IOptions|FluentAssertions|rounded-xl" base-agents/*.md base-agents/train/*.md'
STACK_IDS_LIST="$(grep -v "^#" stacks/stacks.tsv | cut -f1)"
check "her katalog kimliğinin paketi var" 'for s in $STACK_IDS_LIST; do [ -f "stacks/$s.md" ] || exit 1; done'
check "paketlerde yalnızca bilinen ajan anahtarları" '[ -z "$(grep -h "^## KEY: " stacks/*.md | sed "s/^## KEY: //" | sort -u | grep -vxF -f <(grep -v "^#" core/agents.tsv | cut -f1))" ]'
check "her paket 3 KB altında" '[ -z "$(find stacks -name "*.md" -size +3k)" ]'

echo ""
echo "TEST ÖZETİ: $PASS GEÇTİ, $FAIL BAŞARISIZ"
[ "$FAIL" -eq 0 ]
