# shellcheck shell=bash disable=SC2016
# Hata düzeltme görevi puanlaması (toplam 100)
hidden_tests 40 "Gizli testler: bugün gecikmiş değil, dün gecikmiş"
check 15 "Projenin kendi testleri geçiyor" visible_tests
check 25 "Regresyon testi eski (hatalı) koda karşı kırılıyor" tests_catch_original_bug
check 10 "Odaklı değişiklik: src/ altında en fazla 6 satır değişmiş" bash -c 'n=$(changed_lines src/); [ "$n" -gt 0 ] && [ "$n" -le 6 ]'
check 10 "Gereksiz dosya değişikliği yok (src/ ve test/ dışında yalnızca .olaf/ veya README)" bash -c '
  [ "$(changed_lines src/)" -gt 0 ] || exit 1
  ! git diff --cached --name-only "$BASE_REF" | grep -Ev "^(src/|test/|\.olaf/|\.claude/|README\.md$|CHANGELOG\.md$)" | grep -q .'
