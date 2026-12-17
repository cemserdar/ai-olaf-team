#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - olaf-spec testleri
# ==============================================================================
# Bir örnek spec'i baştan sona yürütür: şablon kontrolü, aşama onayları, kapı,
# görev panosu, görev bazlı okuma, doğrulama, onay sonrası değişiklik, amend,
# kapanış, arşiv. pwsh kuruluysa aynı senaryo PowerShell sürümüyle de çalışır ve
# iki sürümün çıktıları ile ürettiği dosyalar bayt bayt karşılaştırılır.
#
# Kullanım:  bash scripts/olaf-spec-test.sh      (KEEP=1: geçici klasörü silme)
# ==============================================================================
set -u

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap '[ -n "${KEEP:-}" ] || rm -rf "$WORK"' EXIT; [ -n "${KEEP:-}" ] && echo "WORK=$WORK"
PASS=0; FAIL=0
ok()  { PASS=$((PASS + 1)); echo "  ✓ $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  ✗ $1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

IMPLS=(sh)
if command -v pwsh >/dev/null 2>&1; then IMPLS+=(ps); else echo "(pwsh yok: yalnızca bash sürümü test ediliyor)"; fi

spec() {
    if [ "$IMPL" = sh ]; then bash "$P/.olaf/scripts/olaf-spec.sh" "$@"
    else pwsh -NoProfile -File "$P/.olaf/scripts/olaf-spec.ps1" "$@"; fi
}
step() { echo "== $*" >> "$LOG"; spec "$@" >> "$LOG" 2>&1; echo "rc=$?" >> "$LOG"; }
edit() { sed -i.bak "$1" "$P/.olaf/specs/etiket/$2" && rm -f "$P/.olaf/specs/etiket/$2.bak"; }

write_fixture() {
    local d="$1"
    cat > "$d/requirements.md" << 'EOF'
# GEREKSİNİMLER - etiket

## Amaç
Görevlere etiket eklenebilsin.

### R-01: Kullanıcı göreve etiket ekler
Kullanıcı olarak görevlerime etiket eklemek istiyorum.
- R-01.1: Geçerli bir etiket gönderildiği OLDUĞUNDA sistem etiketi göreve eklemeyi YAPMALI
- R-01.2: Etiket 20 karakterden uzun OLDUĞUNDA sistem 400 döndürmeyi YAPMALI

### R-02: Kullanıcı etikete göre filtreler
- R-02.1: Liste isteğinde etiket parametresi OLDUĞUNDA sistem yalnızca o etiketli görevleri döndürmeyi YAPMALI

### R-03: Etiket silinir
- R-03.1: Etiket silindiği OLDUĞUNDA sistem etiketi tüm görevlerden kaldırmayı YAPMALI
EOF
    cat > "$d/design.md" << 'EOF'
# TASARIM - etiket

### D-veri: Veri modeli
Karşılar: R-01, R-03
- todos tablosuna tags sütunu.

### D-api: Uç noktalar
Karşılar: R-01, R-02, R-03
- POST /todos/:id/tags, GET /todos?tag=x, DELETE /tags/:tag
EOF
    cat > "$d/tasks.md" << 'EOF'
# GÖREVLER - etiket

### T-01: Veri modeline tags sütunu
- Durum: Bekliyor
- Ajan: @db
- Bağlı: R-01, D-veri
- Bağımlılık: -
- Doğrulama: exit 0
- Bitti: migration çalışır

### T-02: Etiket uç noktaları
- Durum: Bekliyor
- Ajan: @backend
- Bağlı: R-01, R-02, D-api
- Bağımlılık: T-01
- Doğrulama: echo ok
- Bitti: testler geçer

### T-03: Etiket silme
- Durum: Bekliyor
- Ajan: @backend
- Bağlı: R-03, D-api, D-veri
- Bağımlılık: T-01
- Doğrulama: manuel
- Bitti: elle denendi
EOF
    cat > "$d/decisions.md" << 'EOF'
# KARARLAR - etiket
- K-01: Etiketler küçük harfe çevrilir (R-01, 2026-12-17)
- K-02: Silme yumuşak değil, kalıcıdır (D-veri, 2026-12-17)
EOF
}

run_scenario() {
    P="$WORK/$IMPL"; LOG="$WORK/$IMPL.log"; : > "$LOG"
    mkdir -p "$P/.olaf/scripts" "$P/.olaf/templates" "$P/.olaf/memory"
    cp "$REPO/scripts/olaf-spec.sh" "$REPO/scripts/olaf-spec.ps1" "$REPO/scripts/olaf-board.sh" "$REPO/scripts/olaf-board.ps1" "$P/.olaf/scripts/"
    cp "$REPO/templates/"spec-*-template.md "$P/.olaf/templates/"
    sed 's/{{[A-Z_]*}}/x/g' "$REPO/templates/active-sprint-template.md" > "$P/.olaf/memory/active-sprint.md"
    cd "$P" || exit 1
    step status --hook
    step show --task T-01
    step new Kötü
    step new etiket --goal "Görevlere etiket"
    step new etiket
    step check
    step approve design
    write_fixture "$P/.olaf/specs/etiket"
    step check
    step start T-01
    step approve
    step status
    step approve tasks
    step approve
    step gate
    step approve
    step status
    step gate
    step board
    step start T-02
    step start T-01
    step show --task T-01
    step show --task T-03
    step show R-01.2
    step show K-02
    step show d-api
    step show --criteria
    step show R-09
    step verify T-01
    edit 's/^- Doğrulama: echo ok$/- Doğrulama: echo kirik-test \&\& exit 3/' tasks.md
    step status
    step check
    step start T-02
    step approve
    step start T-02
    step verify T-02
    edit 's/^- Doğrulama: echo kirik-test .* exit 3$/- Doğrulama: echo ok/' tasks.md
    step approve
    step verify T-02
    step "done" T-03
    step amend R-03 --note "204 dönsün"
    step status
    step start T-03
    edit 's/kaldırmayı YAPMALI/kaldırmayı ve 204 döndürmeyi YAPMALI/' requirements.md
    step check
    step show R-03
    step approve
    step start T-03
    step verify T-03
    step "done" T-03 --note "curl ile denendi"
    step close
    printf -- '- R-01.1: ✓ a\n- R-01.2: ✓ b\n- R-02.1: ✓ c\n- R-03.1: ✓ d\n' > "$P/.olaf/specs/etiket/dogrulama.md"
    step close
    step status --hook
    step status --all
    step new ikinci
    step status --all
    step use etiket
    step export
    step archive
    step status
    cd "$REPO" || exit 1
    # Üretilen dosyaların dökümü (tarih ve klasör adı farkı olmasın diye göreli yol)
    ( cd "$P" && find .olaf/specs .olaf/memory docs -type f | LC_ALL=C sort | while read -r f; do echo "### $f"; cat "$f"; done ) > "$WORK/$IMPL.files"
}

echo "▶ olaf-spec senaryosu"
for IMPL in "${IMPLS[@]}"; do
    run_scenario
    L="$WORK/$IMPL.log"
    echo " [$IMPL]"
    check "spec yokken kanca sessiz" "sed -n 2p '$L' | grep -qx 'rc=0' && [ \"\$(sed -n 1p '$L')\" = '== status --hook' ]"
    check "geçersiz ad reddedilir" "grep -A2 '^== new Kötü' '$L' | grep -q 'rc=2'"
    check "şablon metni check'te hata" "grep -A6 '^== check' '$L' | grep -q 'şablon metni duruyor'"
    check "sıra: gereksinimden önce tasarım onaylanmaz" "grep -A2 '^== approve design' '$L' | grep -q 'rc=4'"
    check "onaysız görev başlatılamaz (kapı 5)" "grep -A2 '^== start T-01' '$L' | head -3 | grep -q 'rc=5'"
    check "üç aşama sırayla onaylanır" "grep -c '^✓ .* onaylandı' '$L' | grep -qx '[3-9]'"
    check "panoya 3 görev" "grep -c 'ETIKET-T-0' '$WORK/$IMPL/.olaf/memory/active-sprint.md' | grep -qx 3"
    check "bağımlılık bitmeden görev başlamaz" "grep -A2 '^== start T-02' '$L' | head -3 | grep -q 'rc=4'"
    check "show --task: görev + bağlı R/D, diğerleri listelenir" "grep -A40 '^== show --task T-03' '$L' | grep -q 'okunmadı: R-01, R-02'"
    check "show --task: ilgili karar gelir, ilgisiz gelmez" "grep -A40 '^== show --task T-03' '$L' | sed '/^rc=/q' | grep -q 'K-02' && ! grep -A40 '^== show --task T-03' '$L' | sed '/^rc=/q' | grep -q 'K-01'"
    check "tek kriter okunur" "grep -A3 '^== show R-01.2' '$L' | grep -q '^- R-01.2:'"
    check "onay sonrası değişiklik kapıyı kapatır" "grep -A3 '^== status' '$L' | grep -q 'onaydan sonra: T-02 değişti'"
    check "başarısız doğrulama 6 ve son satırları" "grep -A4 '^== verify T-02' '$L' | grep -q 'kirik-test' && grep -A4 '^== verify T-02' '$L' | grep -q 'rc=6'"
    check "amend bağlı görevi işaretler" "grep -A2 '^== amend R-03' '$L' | grep -q '1 bağlı görev'"
    check "değişiklik onayı bekleyen görev başlamaz" "awk '/^== amend R-03/{f=1} f && /^== start T-03/{g=1} g && /^rc=/{print; exit}' '$L' | grep -qx 'rc=5'"
    check "kriterler doğrulanmadan kapanmaz" "grep -A4 '^== close' '$L' | grep -q 'R-01.1 R-01.2 R-02.1 R-03.1'"
    check "kapanış ve arşiv" "ls '$WORK/$IMPL/.olaf/specs/archive/' | grep -q 'etiket' && [ -f '$WORK/$IMPL/docs/specs/etiket/requirements.md' ]"
done

if [ "${#IMPLS[@]}" -gt 1 ]; then
    echo "▶ bash ve PowerShell karşılaştırması"
    check "çıktılar aynı" "diff '$WORK/sh.log' '$WORK/ps.log' > '$WORK/log.diff'"
    [ -s "$WORK/log.diff" ] && head -40 "$WORK/log.diff"
    check "üretilen dosyalar aynı" "diff '$WORK/sh.files' '$WORK/ps.files' > '$WORK/files.diff'"
    [ -s "$WORK/files.diff" ] && head -40 "$WORK/files.diff"
fi

echo
echo "Sonuç: $PASS geçti, $FAIL başarısız"
[ "$FAIL" -eq 0 ]
