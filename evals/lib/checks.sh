#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Kalite testi puanlama yardımcıları
# ==============================================================================
# Her görevin checks.sh dosyası bu dosyayı "source" eder ve aşağıdaki
# fonksiyonlarla kontrolleri tanımlar. Çalışma klasörü: ajanın çıktısı (WORK).
#
#   check <ağırlık> "<ad>" <komut...>   komut 0 ile biterse ağırlık kadar puan
#   hidden_tests <ağırlık> "<ad>"        görevin hidden/ testlerini çalışma kopyasında koşar
#                                        (ajan bu testleri hiç görmez)
#   visible_tests                        projenin kendi testleri (npm test) geçiyor mu
#   file_has <dosya> <regex>             dosyada desen var mı (grep -Eiq)
#   answer_has <regex>                   ajanın son yanıtında desen var mı
#   changed_lines <yol...>               başlangıca göre değişen satır sayısı (eklenen+silinen)
#
# Değişkenler: WORK (çalışma klasörü), TASK_DIR (görev klasörü), ANSWER (son yanıt dosyası),
#              CHECK_LOG (ayrıntılı çıktı), BASE_REF (ajan öncesi commit)
# ==============================================================================

CHECK_TOTAL=0
CHECK_SCORE=0

check() {
    local weight="$1" name="$2"; shift 2
    CHECK_TOTAL=$((CHECK_TOTAL + weight))
    if ( cd "$WORK" && "$@" ) >>"$CHECK_LOG" 2>&1; then
        CHECK_SCORE=$((CHECK_SCORE + weight))
        printf 'PASS\t%s\t%s\n' "$weight" "$name"
    else
        printf 'FAIL\t%s\t%s\n' "$weight" "$name"
    fi
}

# Gizli testler ayrı bir kopyada koşar; ajanın klasörü kirlenmez.
_run_hidden() {
    local tmp; tmp="$(mktemp -d)"
    cp -R "$WORK/." "$tmp/"
    rm -rf "$tmp/.olaf" "$tmp/.claude" "$tmp/.git"
    mkdir -p "$tmp/test/_hidden"
    cp "$TASK_DIR"/hidden/*.js "$tmp/test/_hidden/"
    ( cd "$tmp" && node --test test/_hidden/*.js ); local rc=$?
    rm -rf "$tmp"
    return $rc
}
hidden_tests() { check "$1" "$2" _run_hidden; }

visible_tests() { node --test; }

file_has() { [ -f "$1" ] && grep -Eiq -- "$2" "$1"; }

answer_has() { [ -s "$ANSWER" ] && grep -Eiq -- "$1" "$ANSWER"; }

changed_lines() {
    git -C "$WORK" add -A >/dev/null 2>&1
    git -C "$WORK" diff --cached --numstat "$BASE_REF" -- "$@" | awk '{ n += $1 + $2 } END { print n + 0 }'
}

# Ajanın kendi yazdığı testler, ajan öncesi (hatalı) kaynak koduna karşı koşulduğunda
# en az bir test kırılmalı: hata için gerçek bir regresyon testi yazılmış demektir.
tests_catch_original_bug() {
    local tmp; tmp="$(mktemp -d)"
    git -C "$WORK" add -A >/dev/null 2>&1
    git -C "$WORK" archive "$BASE_REF" | tar -x -C "$tmp"
    rm -rf "$tmp/test"
    cp -R "$WORK/test" "$tmp/test"
    ( cd "$tmp" && node --test ) >/dev/null 2>&1; local rc=$?
    rm -rf "$tmp"
    [ $rc -ne 0 ]
}

# checks.sh içinde "bash -c '...'" ile çağrılabilsinler
export -f file_has answer_has changed_lines tests_catch_original_bug visible_tests
