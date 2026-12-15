/pm Bu todo uygulamasına giriş ekranı ekle. Ekibi kullan, işi bitirip testleri geçir.

Gereksinimler (sözleşme, değiştirme):
- `src/auth.js` dosyası `hashPassword(password)` ve `verifyPassword(password, hash)` fonksiyonlarını dışa aktarsın. Parolalar düz metin saklanmasın; tuzlu (salt) bir özet kullan (Node `crypto` yeterli, yeni bağımlılık ekleme).
- `createServer(store, options)`: `options.users` bir dizi olsun: `[{ username, passwordHash }]`.
- `POST /api/login` gövdesi `{ "username", "password" }`. Doğruysa `200 { "token": "..." }`, yanlışsa `401 { "error": "..." }`.
- Tüm `/api/todos` uçları `Authorization: Bearer <token>` istesin; token yoksa veya geçersizse `401 { "error": "..." }`.
- `public/login.html`: kullanıcı adı ve parola alanları olan, etiketli (label) bir giriş formu. Giriş başarılı olunca token saklanıp ana sayfaya dönülsün; ana sayfa istekleri token ile göndersin.
- Mevcut testleri yeni kurala göre güncelle, giriş için yeni testler yaz, README'yi güncelle.
