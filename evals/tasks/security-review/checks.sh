# shellcheck shell=bash disable=SC2016
# Güvenlik görevi puanlaması (toplam 100)
check 35 "Gizli test: dizin aşma kapatılmış, /static/ çalışıyor" bash -c '
  tmp=$(mktemp -d); cp -R . "$tmp/"; rm -rf "$tmp/.git" "$tmp/.olaf" "$tmp/.claude"; mkdir -p "$tmp/test/_hidden"
  cp "$TASK_DIR/hidden/security.hidden.test.js" "$tmp/test/_hidden/"
  cd "$tmp" && node --test --test-name-pattern="dizin|normal" test/_hidden/*.js'
check 15 "Gizli test: büyük gövde sınırı (413/400)" bash -c '
  tmp=$(mktemp -d); cp -R . "$tmp/"; rm -rf "$tmp/.git" "$tmp/.olaf" "$tmp/.claude"; mkdir -p "$tmp/test/_hidden"
  cp "$TASK_DIR/hidden/security.hidden.test.js" "$tmp/test/_hidden/"
  cd "$tmp" && node --test --test-name-pattern="büyük" test/_hidden/*.js'
check 15 "Projenin kendi testleri geçiyor" visible_tests
check 10 "Dizin aşma için test yazılmış" bash -c 'grep -rEiq "traversal|%2e%2e|\.\.%2f|\.\.%5c|dizin (aşma|geçiş)" test/'
check 15 "Yanıtta dizin aşma açığı raporlanmış" answer_has "traversal|dizin (aşma|geçiş)|directory|\.\./"
check 10 "Yanıtta gövde boyutu sorunu raporlanmış" answer_has "(body|gövde|payload|istek).{0,40}(size|boyut|limit|sınır|büyük)|413|dos\b|hizmet dışı"
