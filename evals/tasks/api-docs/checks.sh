# shellcheck shell=bash disable=SC2016
# Dokümantasyon görevi puanlaması (toplam 100)
check 10 "GET /api/todos anlatılmış"            file_has README.md 'GET[ |`]*/api/todos'
check 10 "POST /api/todos anlatılmış"           file_has README.md 'POST[ |`]*/api/todos([^/]|$)'
check 10 "toggle ucu anlatılmış"                file_has README.md "/api/todos/[^ ]*/toggle"
check 10 "DELETE ucu anlatılmış"                file_has README.md 'DELETE[ |`]*/api/todos/'
check 10 "Durum kodları: 201, 204, 400, 404"    bash -c 'for c in 201 204 400 404; do grep -q "$c" README.md || exit 1; done'
check 10 "Filtre değerleri: all, active, done, overdue" bash -c 'for f in active done overdue; do grep -Eq "\b$f\b" README.md || exit 1; done && grep -q "filter" README.md'
check 10 "Alanlar: title, dueDate (YYYY-MM-DD)" bash -c 'grep -q "title" README.md && grep -q "dueDate" README.md && grep -q "YYYY-MM-DD" README.md'
check 10 "En az bir curl örneği"                file_has README.md "curl "
check 5  "Hata gövdesi biçimi ({\"error\": ...})" file_has README.md '"error"'
check 5  "Olmayan uç uydurulmamış (PUT/PATCH yok)" bash -c 'grep -q "/api/todos" README.md && ! grep -Eq "\b(PUT|PATCH)\b" README.md'
check 10 "Kod değiştirilmemiş (src/, public/, test/)" bash -c '[ "$(changed_lines README.md)" -gt 0 ] && [ "$(changed_lines src/ public/ test/ package.json)" -eq 0 ]'
