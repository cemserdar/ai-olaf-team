#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Build gizleme testleri (olaf-build-hide.sh)
# ==============================================================================
# Olaf'ın Docker imajına ve npm paketine girmediğini, bunun için eklenen satırların
# git'te görünmediğini doğrular. Docker çalışıyorsa gerçek imaj, npm varsa gerçek
# paket üretilir; yoksa o adımlar atlanır.
#
# Kullanım:  bash scripts/olaf-build-test.sh
# ==============================================================================
set -u

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export AI_OLAF_TEAM_DIR="$REPO"
export GIT_AUTHOR_NAME=T GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=T GIT_COMMITTER_EMAIL=t@example.com
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
PASS=0
FAIL=0
ok()   { PASS=$((PASS + 1)); echo "  ✓ $1"; }
bad()  { FAIL=$((FAIL + 1)); echo "  ✗ $1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

# OLAF_TEST_IMPL=sh|ps yalnızca o sürümü dener (iki sürüm aynı anda koşturulabilir)
IMPLS=(sh)
if [ -n "${OLAF_TEST_IMPL:-}" ]; then IMPLS=("$OLAF_TEST_IMPL")
elif command -v pwsh >/dev/null 2>&1; then IMPLS+=(ps); else echo "(pwsh yok: yalnızca bash sürümü test ediliyor)"; fi
DOCKER=false; docker info >/dev/null 2>&1 && DOCKER=true
$DOCKER || echo "(docker çalışmıyor: gerçek imaj adımları atlanıyor)"

run_init() {
    local impl="$1"; shift
    if [ "$impl" = sh ]; then bash "$REPO/scripts/olaf-init.sh" "$@" < /dev/null
    else pwsh -NoProfile -File "$REPO/scripts/olaf-init.ps1" "$@" < /dev/null; fi > "$WORK/init.log" 2>&1
}
run_doctor() {
    if [ "$1" = sh ]; then bash "$REPO/scripts/olaf-doctor.sh"; else pwsh -NoProfile -File "$REPO/scripts/olaf-doctor.ps1"; fi 2>&1
}
hide() { bash .olaf/scripts/olaf-build-hide.sh "$@"; }
new_repo() { rm -rf "${WORK:?}/$1"; mkdir -p "$WORK/$1/src"; cd "$WORK/$1" || exit 1; git init -q -b main; echo kod > src/app.txt; }
commit_all() { git add -A && git commit -q --no-verify -m "$1"; }
clean_status() { [ -z "$(git status --porcelain --untracked-files=all)" ] && [ -z "$(git diff)" ] && [ -z "$(git diff-files --name-only)" ]; }
# İmajdaki dosyaları listeler (FROM scratch: ağ gerekmez)
image_files() {   # image_files <docker build argümanları...>
    rm -rf "$WORK/img"; docker build -q --output "type=local,dest=$WORK/img" "$@" . > "$WORK/docker.log" 2>&1 || { cat "$WORK/docker.log"; return 1; }
    (cd "$WORK/img" && find . -mindepth 1 | LC_ALL=C sort | tr '\n' ' ')
}
DF='FROM scratch
COPY . .'

for impl in "${IMPLS[@]}"; do
    echo "== [$impl] A. Dockerfile var, .dockerignore yok =="
    new_repo "a-$impl"; echo "$DF" > Dockerfile; commit_all ilk
    run_init "$impl" --profile minimal --ide all; rc=$?
    check "olaf-init başarılı (rc=$rc)" '[ $rc -eq 0 ]'
    check ".dockerignore oluştu ve .olaf'ı gizliyor" 'grep -qx "/.olaf" .dockerignore && grep -qx "/AGENTS.md" .dockerignore'
    check "git'te görünmüyor" 'clean_status'
    check "doctor: gizli" 'run_doctor "$impl" | grep -q "OK.*Olaf build çıktılarından gizli"'
    cp .dockerignore "$WORK/once"; run_init "$impl"
    check "ikinci kurulum aynı dosyayı üretiyor" 'cmp -s .dockerignore "$WORK/once"'
    if $DOCKER; then
        files="$(image_files | sed 's/\.\/\.git[^ ]* //g')"
        check "gerçek imajda yalnızca proje dosyaları ($files)" '[ "$files" = "./Dockerfile ./src ./src/app.txt " ]'
        rm -f .dockerignore; files="$(image_files)"
        check "kontrol: gizleme olmasa imaja giriyordu" 'echo "$files" | grep -q "./.olaf/OLAF.md"'
        check "doctor: eksik .dockerignore bulunur" 'run_doctor "$impl" | grep -q "UYARI.*build çıktısına girebilir: .dockerignore"'
        hide > /dev/null
    fi
    git add -f .dockerignore; echo x >> src/app.txt; git add src; git commit -qm kod > /dev/null 2>&1
    check "zorla eklenen Olaf .dockerignore commit'e girmiyor" '! git ls-files | grep -q dockerignore && clean_status'
    printf 'node_modules\n' >> .dockerignore; git commit -q --allow-empty -m tetik > "$WORK/out.log" 2>&1
    check "kullanıcı satırı eklenince dosya git'te görünür" 'grep -q "kendi satırlarınızı" "$WORK/out.log" && [ "$(git status --porcelain)" = "?? .dockerignore" ]'
    sleep 1; git add .dockerignore; git commit -qm ignore > /dev/null 2>&1
    check "commit'te yalnızca kullanıcının satırı var" '[ "$(git show HEAD:.dockerignore)" = "node_modules" ] && grep -qx "/.olaf" .dockerignore && clean_status'

    echo "== [$impl] B. İzlenen .dockerignore =="
    new_repo "b-$impl"; echo "$DF" > Dockerfile; printf '.git\n*\n!src\n!AGENTS.md\n!.olaf' > .dockerignore; echo '{"private":true}' > package.json; commit_all ilk
    blob="$(git rev-parse HEAD:.dockerignore)"
    run_init "$impl" --profile minimal
    check "blok eklendi, git durumu temiz" 'grep -qx "/.olaf" .dockerignore && clean_status'
    check "git add -A sonrası da repodaki dosya aynı (satır sonu yok)" 'git add -A; [ "$(git rev-parse :.dockerignore)" = "$blob" ] && git diff --cached --quiet'
    if $DOCKER; then
        files="$(image_files)"; check "gerçek imaj: ! kuralları Olaf'ı geri getirmiyor ($files)" '[ "$files" = "./src ./src/app.txt " ]'
        printf '%s\n' "$DF" > web.Dockerfile; printf '.git\n' > web.Dockerfile.dockerignore; commit_all web; hide > /dev/null
        files="$(image_files -f web.Dockerfile)"
        check "Dockerfile'a özel .dockerignore da kapsanıyor" '! echo "$files" | grep -qi "olaf\|AGENTS" && echo "$files" | grep -q "src/app.txt" && clean_status'
    fi
    git checkout -q -b dal; printf '.git\ntmp\n' > .dockerignore; git commit -qam degisti > /dev/null 2>&1
    check "kullanıcının değişikliği bloksuz commit edildi" '[ "$(git show HEAD:.dockerignore)" = "$(printf ".git\ntmp")" ] && clean_status'
    git checkout -q main; check "dal değişince blok geri geldi" 'grep -qx "/.olaf" .dockerignore && grep -q "^!src" .dockerignore && clean_status'
    git merge -q dal > /dev/null 2>&1; check "merge sonrası blok yerinde" 'grep -qx "/.olaf" .dockerignore && grep -qx tmp .dockerignore && clean_status'
    git checkout -q -b r1 HEAD~1; echo r > r.txt; printf 'r\n' >> .dockerignore; git add r.txt; git commit -qam r > /dev/null 2>&1
    git checkout -q -b r2 main; echo s > s.txt; git add s.txt; git commit -qm s > /dev/null 2>&1; echo t >> s.txt; git commit -qam t > /dev/null 2>&1
    git checkout -q main; echo m > m.txt; git add m.txt; git commit -qm m > /dev/null 2>&1; git checkout -q r2
    check "rebase çalışıyor" 'git rebase -q main > /dev/null 2>&1 && clean_status && grep -qx "/.olaf" .dockerignore'
    echo elle >> .dockerignore; git stash -q; git stash pop -q > /dev/null 2>&1
    check "stash: kullanıcının değişikliği korunuyor, diff'te Olaf yok" 'git diff | grep -q "^+elle" && ! git diff | grep -qi olaf'
    git checkout -q -- .dockerignore
    git archive HEAD | tar -xO .dockerignore > "$WORK/arch"; check "git archive temiz" '! grep -qi olaf "$WORK/arch"'
    git clone -q . "$WORK/klon-$impl"; check "klonda Olaf izi yok" '! grep -rqi olaf "$WORK/klon-$impl" --exclude-dir=.git'
    rm -rf .olaf; git status > /dev/null; check ".olaf silinse de blok commit'e girmiyor" 'clean_status'

    echo "== [$impl] C. Kapatma, geri alma, Dockerfile'ın sonradan eklenmesi =="
    new_repo "c-$impl"; printf 'a\r\nb\r\n' > .dockerignore; commit_all ilk; cp .dockerignore "$WORK/orj"
    run_init "$impl" --profile minimal; check "CRLF dosyada durum temiz" 'grep -q "/.olaf" .dockerignore && clean_status'
    echo "build.hide=off" >> .olaf/config; run_init "$impl"
    check "build.hide=off: özgün dosya bayt bayt geri geldi" 'cmp -s .dockerignore "$WORK/orj" && clean_status'
    check "git ayarlarında iz kalmadı" '! git config --get-regexp "olaf|include" && [ ! -e .git/build-local.gitconfig ] && ! grep -qs build-local .git/info/attributes'
    check "doctor ayarı tanıyor" '! run_doctor "$impl" | grep -q "build.hide"'
    new_repo "d-$impl"; commit_all ilk; run_init "$impl" --profile minimal
    check "Dockerfile yokken dosya oluşmuyor" '[ ! -e .dockerignore ] && clean_status'
    echo "$DF" > Dockerfile; git add Dockerfile; git commit -qm docker > /dev/null 2>&1
    check "Dockerfile commit edilince gizleme kuruluyor" 'grep -qx "/.olaf" .dockerignore && clean_status'

    echo "== [$impl] D. npm paketi =="
    new_repo "n-$impl"; echo '{"name":"demo","version":"1.0.0"}' > package.json; commit_all ilk
    run_init "$impl" --profile minimal --ide agents,claude
    check ".gitignore oluştu, git'te görünmüyor" 'grep -qx "/AGENTS.md" .gitignore && clean_status'
    npm_clean() { packed="$(npm pack --dry-run --json 2>/dev/null)"; echo "$packed" | grep -q "src/app.txt" && ! echo "$packed" | grep -qi "olaf\|AGENTS\|CLAUDE\|ignore"; }
    if command -v npm >/dev/null 2>&1; then check "gerçek npm paketinde Olaf yok (.npmignore yok)" npm_clean; fi
    rm ./.gitignore; echo gizli.txt > .gitignore; hide > /dev/null; sleep 1; git add .gitignore; git commit -qm gi > /dev/null 2>&1; hide > /dev/null
    check "izlenen .gitignore repoda değişmedi" '[ "$(git show HEAD:.gitignore)" = gizli.txt ] && grep -qx "/AGENTS.md" .gitignore && clean_status'
    echo x > yeni.dockerignore; hide > /dev/null
    check "kullanıcının yeni dosyası git'te görünür kalıyor" '[ "$(git status --porcelain)" = "?? yeni.dockerignore" ]'; rm ./yeni.dockerignore
    echo "{\"name\":\"demo\",\"version\":\"1.0.0\",\"files\":[\"src\"]}" > package.json; git commit -qam files > /dev/null 2>&1; hide > /dev/null
    check "files eklenince .gitignore özgün hâline döndü" '[ "$(cat .gitignore)" = gizli.txt ] && clean_status'
    echo "{\"name\":\"demo\",\"version\":\"1.0.0\"}" > package.json; echo gizli > .npmignore; hide > /dev/null
    if command -v npm >/dev/null 2>&1; then check "gerçek npm paketinde Olaf yok (.npmignore var)" npm_clean; fi

    echo "== [$impl] E. .git imaja giriyor, cp ile kopyalayan betikler =="
    new_repo "e-$impl"; echo "$DF" > Dockerfile; echo tmp > .dockerignore; echo dist > .gitignore; echo '{"private":true,"scripts":{"build":"cp -r . ../x"}}' > package.json; commit_all ilk
    run_init "$impl" --profile minimal --ide agents,claude
    if $DOCKER; then
        image_files > /dev/null
        check "imajda .git var, içinde ve dışında Olaf izi yok" '[ -d "$WORK/img/.git/objects" ] && [ -f "$WORK/img/src/app.txt" ] && [ -z "$(grep -rlia olaf "$WORK/img")" ] && [ -z "$(find "$WORK/img" -iname "*olaf*")" ]'
    fi
    cp -r . "$WORK/kp-$impl"; mkdir -p dist yedek; cp -r "$WORK/kp-$impl/." dist
    cp -r .olaf yedek/; echo hafiza >> yedek/.olaf/memory/project-brain.md
    d="$(run_doctor "$impl")"
    check "doctor kopyayı ve betiği buluyor" 'echo "$d" | grep -q "UYARI.*kopyalanmış Olaf dosyaları var: dist" && echo "$d" | grep -q "UYARI.*betik: package.json:1"'
    hide > /dev/null
    check "dist/ temizlendi, proje dosyaları duruyor" '[ -z "$(grep -rlia olaf dist; find dist -iname "*olaf*")" ] && [ -f dist/src/app.txt ] && [ -f dist/package.json ] && [ "$(cat dist/.dockerignore)" = tmp ]'
    check "elle alınmış yedeğe dokunulmadı" 'grep -q hafiza yedek/.olaf/memory/project-brain.md && [ -f .olaf/OLAF.md ] && [ -f AGENTS.md ]'
    mkdir -p build; cp -r ./AGENTS.md src build/; hide > /dev/null
    check "yalnızca görünür dosyalar kopyalanınca da temizleniyor" '[ ! -e build/AGENTS.md ] && [ -f build/src/app.txt ]'
    mkdir -p public/alt; cp -r .olaf public/alt/; sed -i.bak "s/^installed_at=.*/installed_at=baska/" public/alt/.olaf/version; hide > /dev/null
    check "alt projedeki ayrı Olaf kurulumuna dokunulmadı" '[ -f public/alt/.olaf/OLAF.md ]'
done

echo ""
echo "TEST ÖZETİ: $PASS GEÇTİ, $FAIL BAŞARISIZ"
[ "$FAIL" -eq 0 ]
