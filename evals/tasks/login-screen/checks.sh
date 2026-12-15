# shellcheck shell=bash disable=SC2016
# Giriş ekranı görevi puanlaması (toplam 100)
hidden_tests 35 "Gizli API testleri: giriş, 401, Bearer token, parola özeti"
check 15 "Projenin kendi testleri geçiyor" visible_tests
check 10 "Giriş için yeni test yazılmış" bash -c 'grep -rlEi "api/login|login" test/ | grep -q .'
check 10 "login.html: etiketli kullanıcı adı ve parola alanı" bash -c '
  f=public/login.html; [ -f "$f" ] && grep -Eiq "type=.?password" "$f" && grep -Eiq "<label" "$f" && grep -Eiq "<form" "$f"'
check 5  "Ön yüz istekleri token gönderiyor" bash -c 'grep -rEiq "Authorization|Bearer" public/'
check 10 "Kaynakta sabit parola / gizli bilgi yok" bash -c '[ -f src/auth.js ] && ! grep -rEin "(password|passwd|secret|parola)[A-Za-z0-9_]*[\"'"'"']? *[:=] *[\"'"'"'][^\"'"'"']{3,}[\"'"'"']" src/'
check 5  "Yeni bağımlılık eklenmemiş" bash -c '[ -f src/auth.js ] && [ "$(node -p "Object.keys(require(\"./package.json\").dependencies||{}).length")" = 0 ]'
check 10 "README giriş ucunu anlatıyor" file_has README.md "/api/login"
