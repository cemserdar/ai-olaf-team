# Todo API

Küçük bir todo uygulaması. Bağımlılık yok (yalnızca Node.js).

## Çalıştırma

```bash
npm start   # http://localhost:3000 (PORT ortam değişkeniyle değiştirilebilir)
npm test    # testler
```

Veriler proje kökündeki `todos.json` dosyasında tutulur (git'e eklenmez).

## API

`/api/todos` uçları `Authorization: Bearer <token>` başlığı ister; yoksa 401. Token `POST /api/login` ile alınır. Kullanıcılar `users.json` içinde `[{"username","passwordHash"}]` biçiminde tutulur (özet `hashPassword` ile, scrypt + tuz).

Yanıtlar JSON'dur; hatalar `{"error": "..."}` biçimindedir. Geçersiz `dueDate` (ör. `2026-02-30`) 400 döner.

Todo alanları: `id`, `title` (zorunlu), `done` (boolean), `dueDate` (`YYYY-MM-DD` veya `null`; gerçek bir tarih olmalı, ör. `2026-02-30` geçersiz), `createdAt` (ISO 8601). Liste yanıtlarında ayrıca `overdue` (boolean) bulunur: son tarihi geçmiş ve bitmemiş.

| Metot | Yol | Açıklama | Başarı | Hata |
| :--- | :--- | :--- | :--- | :--- |
| POST | `/api/login` | Giriş (`username`, `password`), `{token}` döner | 200 | 401 |
| GET | `/api/todos?filter=` | Listeler | 200 | 400 |
| POST | `/api/todos` | Ekler (`title`, isteğe bağlı `dueDate`) | 201 | 400 |
| POST | `/api/todos/{id}/toggle` | Tamamlandı durumunu değiştirir | 200 | 404 |
| DELETE | `/api/todos/{id}` | Siler | 204 (gövde yok) | 404 |

Filtre değerleri (`?filter=`): `all` (varsayılan), `active`, `done`, `overdue` (son tarihi geçmiş ve bitmemiş). Bilinmeyen değer `400 {"error":"unknown filter"}` döner.

### Örnekler

```bash
curl -i -X POST http://localhost:3000/api/todos \
  -H "Content-Type: application/json" \
  -d '{"title":"Rapor yaz","dueDate":"2026-12-20"}'
```

```json
{"id":"mxozjnqgjwpk","title":"Rapor yaz","done":false,"dueDate":"2026-12-20","createdAt":"2026-12-15T17:38:39.208Z"}
```

```bash
curl "http://localhost:3000/api/todos?filter=overdue"
curl -X POST http://localhost:3000/api/todos/mxozjnqgjwpk/toggle
curl -i -X DELETE http://localhost:3000/api/todos/mxozjnqgjwpk
```

Hata gövdeleri: `invalid dueDate`, `title required`, `unknown filter` (400); `not found` (404).
