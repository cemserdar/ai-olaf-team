#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - olaf-doctor testleri
# ==============================================================================
# Geçici git depolarında kurulumu bilerek bozar, olaf-doctor'un sorunları
# bulduğunu ve --fix ile onardığını doğrular. pwsh kuruluysa aynı senaryolar
# PowerShell sürümüyle de çalışır ve iki sürümün raporu satır satır karşılaştırılır.
# Ayrıca VERSION ile CHANGELOG.md'nin uyumunu denetler.
#
# Kullanım:  bash scripts/olaf-doctor-test.sh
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

run_init() {
    local impl="$1"; shift
    if [ "$impl" = sh ]; then bash "$REPO/scripts/olaf-init.sh" "$@" < /dev/null
    else pwsh -NoProfile -File "$REPO/scripts/olaf-init.ps1" "$@" < /dev/null; fi
}
run_doctor() {
    local impl="$1"; shift
    if [ "$impl" = sh ]; then bash "$REPO/scripts/olaf-doctor.sh" "$@"
    else pwsh -NoProfile -File "$REPO/scripts/olaf-doctor.ps1" "$@"; fi
}
new_repo() { rm -rf "${WORK:?}/$1"; mkdir -p "$WORK/$1"; git -C "$WORK/$1" init -q; }
# Proje bölümünün raporu (ortam satırları araçlara göre değişir; klasör adı ve tarih normalize edilir)
project_report() { sed -n '/^-- Proje/,/^$/p' | sed -e '1d' -e 's/[0-9]\{8\}-[0-9]\{6\}-doctor/STAMP/'; }

echo "== VERSION ve CHANGELOG =="
VER="$(tr -d '[:space:]' < "$REPO/VERSION")"
check "CHANGELOG.md içinde [$VER] bölümü var" 'grep -q "^## \[$VER\] - [0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}$" "$REPO/CHANGELOG.md"'
check "en üstteki sürüm bölümü VERSION ile aynı" '[ "$(grep -m1 "^## \[[0-9]" "$REPO/CHANGELOG.md" | sed "s/^## \[\([^]]*\)\].*/\1/")" = "$VER" ]'
check "release betiği sürüm notunu çıkarıyor" '[ -n "$(bash "$REPO/.github/ci/release-notes.sh" "$VER" "$REPO/CHANGELOG.md")" ]'

for impl in "${IMPLS[@]}"; do
    export HOME="$WORK/home-$impl"; mkdir -p "$HOME"

    echo "== [$impl] A. Sağlam kurulum =="
    new_repo "a-$impl"; cd "$WORK/a-$impl" || exit 1
    run_init "$impl" --ide agents,claude > init.log 2>&1
    out="$(run_doctor "$impl" 2>&1)"; rc=$?
    check "hata yok (rc=$rc)" '[ $rc -eq 0 ]'
    check "proje bölümünde HATA/UYARI yok" '! echo "$out" | project_report | grep -q "^\[\(HATA\|UYARI\)"'
    check "eksik global komut uyarısı" 'echo "$out" | grep -q "Global komut eksik: olaf-init olaf-update olaf-status olaf-doctor"'

    echo "== [$impl] B. Bozuk kurulum bulunur ve onarılır =="
    new_repo "b-$impl"; cd "$WORK/b-$impl" || exit 1
    run_init "$impl" --ide agents,claude --model docs=large > init.log 2>&1
    rm -f .olaf/workflows/pm.md .olaf/memory/active-sprint.md AGENTS.md
    printf 'ide=agents,claude,cursr\nprofile=webb\nagents=pm,backend,qaa\nmodel.backnd=large\nmodel.docs=large\nbudget.warn=150\nstack.mode=sometimes\nmodel.docs=small\n' > .olaf/config
    mkdir .olaf/memory/.board.lock; touch -d '1 hour ago' .olaf/memory/.board.lock 2>/dev/null || touch -t 202001010000 .olaf/memory/.board.lock
    touch .olaf/x.olaf-tmp .olaf/memory/project-brain.tmp
    chmod -x .git/hooks/pre-commit
    echo '{bozuk' > .claude/settings.local.json
    out="$(run_doctor "$impl" 2>&1)"; rc=$?
    echo "$out" | project_report > "$WORK/report-$impl.txt"
    check "hata kodu 1 (rc=$rc)" '[ $rc -eq 1 ]'
    check "bilinmeyen ide" 'echo "$out" | grep -q "bilinmeyen ide değeri .cursr."'
    check "bilinmeyen profil" 'echo "$out" | grep -q "bilinmeyen profil .webb."'
    check "bilinmeyen ajan" 'echo "$out" | grep -q "bilinmeyen ajan .qaa."'
    check "bilinmeyen ajan için model" 'echo "$out" | grep -q ".model.backnd. bilinmeyen ajan"'
    check "budget.warn aralık dışı" 'echo "$out" | grep -q "budget.warn 1-100"'
    check "stack.mode geçersiz" 'echo "$out" | grep -q "stack.mode .sometimes. olamaz"'
    check "tekrarlanan anahtar" 'echo "$out" | grep -q ".model.docs. birden fazla"'
    check "eksik Olaf dosyası" 'echo "$out" | grep -q "1 Olaf dosyası eksik: workflows/pm.md"'
    check "eksik hafıza" 'echo "$out" | grep -q "Hafıza dosyası eksik: memory/active-sprint.md"'
    check "kayıp köprü" 'echo "$out" | grep -q "IDE köprüsü bozuk: AGENTS.md (yok)"'
    check "geçersiz JSON" 'echo "$out" | grep -q "settings.local.json geçersiz JSON"'
    check "eski kilit" 'echo "$out" | grep -q "kilidi 10 dakikadan eski"'
    check "geçici dosyalar" 'echo "$out" | grep -q "geçici dosya: .olaf/memory/project-brain.tmp .olaf/x.olaf-tmp"'
    check "çalıştırılamayan kanca" 'echo "$out" | grep -q "pre-commit kancası çalıştırılabilir değil"'
    check "onarım önerisi" 'echo "$out" | grep -q "olaf-doctor --fix"'
    check "rapor dosyaları değiştirmedi" '[ ! -f AGENTS.md ] && [ -d .olaf/memory/.board.lock ]'

    out="$(run_doctor "$impl" --fix 2>&1)"; rc=$?
    check "--fix sonrası yalnızca elle düzeltilecek JSON hatası kaldı (rc=$rc)" '[ $rc -eq 1 ] && [ "$(echo "$out" | sed -n "/Onarım sonrası/,\$p" | grep -c "^\[HATA")" = 1 ]'
    check "config yedeklendi" '[ -n "$(find .olaf/custom/backup -path "*-doctor/config" 2>/dev/null)" ]'
    check "config temizlendi" '! grep -q "cursr\|webb\|qaa\|backnd\|budget.warn\|sometimes\|model.docs=small" .olaf/config && grep -qx "model.docs=large" .olaf/config'
    check "geçerli seçimler korundu" 'grep -qx "ide=agents,claude" .olaf/config && grep -qx "agents=pm,backend" .olaf/config && grep -qx "profile=custom" .olaf/config'
    check "eksik dosyalar geri geldi" '[ -f .olaf/workflows/pm.md ] && [ -f .olaf/memory/active-sprint.md ] && grep -q "AI OLAF TEAM" AGENTS.md'
    check "kilit ve geçici dosyalar silindi" '[ ! -e .olaf/memory/.board.lock ] && [ ! -e .olaf/x.olaf-tmp ] && [ ! -e .olaf/memory/project-brain.tmp ]'
    check "kanca çalıştırılabilir" '[ -x .git/hooks/pre-commit ]'
    check "global komutlar kuruldu" '[ -f "$HOME/.local/bin/olaf-doctor" ] && grep -q "AI_OLAF_TEAM_DIR=\"$REPO\"" "$HOME/.local/bin/olaf-doctor"'
    check "kullanıcının JSON dosyasına dokunulmadı" '[ "$(cat .claude/settings.local.json)" = "{bozuk" ]'
    echo '{}' > .claude/settings.local.json
    out="$(run_doctor "$impl" --fix 2>&1)"; rc=$?
    check "JSON düzeltilince kanca eklendi ve hata kalmadı (rc=$rc)" '[ $rc -eq 0 ] && grep -q olaf-budget .claude/settings.local.json'

    echo "== [$impl] C. Kayıp config yeniden kurulur =="
    new_repo "c-$impl"; cd "$WORK/c-$impl" || exit 1
    run_init "$impl" --profile minimal --ide agents,skills > init.log 2>&1
    rm -f .olaf/config
    out="$(run_doctor "$impl" 2>&1)"; rc=$?
    check "config yok hatası (rc=$rc)" '[ $rc -eq 1 ] && echo "$out" | grep -q ".olaf/config yok"'
    out="$(run_doctor "$impl" --fix 2>&1)"; rc=$?
    check "onarıldı (rc=$rc)" '[ $rc -eq 0 ]'
    check "ajanlar kurulu dosyalardan bulundu" 'grep -qx "agents=pm,architect,backend,qa,docs" .olaf/config'
    check "köprüler bulundu" 'grep -qx "ide=agents,skills" .olaf/config'
    check "ajan sayısı değişmedi" '[ "$(find .olaf/base-agents -maxdepth 1 -name "*-agent.md" | wc -l | tr -d " ")" = 5 ]'

    echo "== [$impl] D. Git'e girmiş .olaf dosyaları =="
    git add -f .olaf/OLAF.md && git -c user.email=t@t -c user.name=t commit -q --no-verify -m "kaza"
    out="$(run_doctor "$impl" 2>&1)"; rc=$?
    check "takipteki dosya bulundu (rc=$rc)" '[ $rc -eq 1 ] && echo "$out" | grep -q "1 .olaf dosyası git takibinde"'
    run_doctor "$impl" --fix > /dev/null 2>&1; rc=$?
    check "takipten çıkarıldı (rc=$rc)" '[ $rc -eq 0 ] && [ -z "$(git ls-files .olaf)" ] && [ -f .olaf/OLAF.md ]'

    echo "== [$impl] E. Bozuk global komut ve kurulmamış proje =="
    mkdir -p "$HOME/.local/bin"
    printf '#!/usr/bin/env bash\nexport AI_OLAF_TEAM_DIR="/yok/ai-olaf-team"\n' > "$HOME/.local/bin/olaf-init"
    printf '@echo off\nset "AI_OLAF_TEAM_DIR=C:\\yok\\ai-olaf-team"\n' > "$HOME/.local/bin/olaf-init.cmd"
    out="$(run_doctor "$impl" 2>&1)"; rc=$?
    check "taşınmış repoyu gösteren komut bulundu (rc=$rc)" '[ $rc -eq 1 ] && echo "$out" | grep -q "silinmiş veya taşınmış bir repoyu gösteriyor: olaf-init"'
    run_doctor "$impl" --fix > /dev/null 2>&1; rc=$?
    check "komut yeniden kuruldu (rc=$rc)" '[ $rc -eq 0 ] && grep -q "AI_OLAF_TEAM_DIR=\"$REPO\"" "$HOME/.local/bin/olaf-init"'
    new_repo "e-$impl"; cd "$WORK/e-$impl" || exit 1
    out="$(run_doctor "$impl" 2>&1)"; rc=$?
    check "kurulu olmayan proje: rc=1 ve olaf-init önerisi" '[ $rc -eq 1 ] && echo "$out" | grep -q "kurulu değil. Kurmak için: olaf-init"'

    echo "== [$impl] F. Sonradan eklenen CLAUDE.md (Claude Code AGENTS.md'yi okumaz) =="
    new_repo "f-$impl"; cd "$WORK/f-$impl" || exit 1
    run_init "$impl" > /dev/null 2>&1
    printf '# Proje kuralları\n' > CLAUDE.md
    out="$(run_doctor "$impl" 2>&1)"
    check "CLAUDE.md uyarısı verildi" 'echo "$out" | grep -q "Claude Code AGENTS.md.yi okumaz"'
    run_doctor "$impl" --fix > /dev/null 2>&1
    out="$(run_doctor "$impl" 2>&1)"
    check "onarım CLAUDE.local.md yazdı, uyarı kalktı" 'grep -qF "AI OLAF TEAM (olaf-init" CLAUDE.local.md && ! echo "$out" | grep -q "AGENTS.md.yi okumaz" && [ "$(cat CLAUDE.md)" = "# Proje kuralları" ]'
done

if [ ${#IMPLS[@]} -eq 2 ]; then
    echo "== bash ve PowerShell raporları =="
    if diff "$WORK/report-sh.txt" "$WORK/report-ps.txt" > "$WORK/report.diff"; then
        ok "B senaryosunun proje raporu iki sürümde aynı"
    else
        bad "B senaryosunun proje raporu farklı"; cat "$WORK/report.diff"
    fi
fi

echo ""
echo "Sonuç: $PASS başarılı, $FAIL başarısız"
[ "$FAIL" -eq 0 ]
