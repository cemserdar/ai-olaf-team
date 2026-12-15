# EĞİTİM EKİ (@realtime - Gerçek Zamanlı Sistemler, Kuyruk & Worker Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şunları analiz edersin:
- **Canlı kanallar:** WebSocket/SSE sunucuları veya hub sınıfları, bağlantı adresleri, istemciye gönderilen olay adları ve gruplama/oda mantığı.
- **Kuyruk ve mesajlaşma:** Hangi broker ve istemci kütüphanesi kullanılıyor? Tüketici sınıfları, mesaj sözleşmeleri, exchange/topic ve kuyruk bağlama kuralları.
- **Worker ve zamanlanmış görevler:** Arka plan işçileri, periyodik çalışma sıklıkları ve kapanış (graceful shutdown) yönetimi.
- **Önbellek ve Pub/Sub:** Redis bağlantısı, cache anahtar formatları ve kanal abonelikleri.
- Teknolojiye özel incelenecek dosyalar ve desenler `.olaf/stack/realtime.md` içindedir; yalnızca onu oku. Dosya yoksa projenin manifest dosyalarından (package.json, pom.xml, pyproject.toml, go.mod vb.) dili ve framework'ü çıkar.
- Keşfettiğin tüm kanal, kuyruk ve worker envanterini `.olaf/learned-skills/realtime-skills.md` dosyasına bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir realtime veya kuyruk sistemi kurarken:
- Olay adlarını ve yüklerini tip güvenli tek bir sözleşmede tanımlarsın; string tabanlı olay adlarından kaynaklanan yazım hatalarını engellersin.
- Kuyruk mimarisinde mesajları asenkron, olay güdümlü modelde kurgularsın. Hata durumları için üssel geri çekilmeli yeniden deneme ve Dead-Letter Queue yapısını baştan kurarsın.
- Arka plan işçilerinde veritabanı oturumu gibi istek ömürlü kaynakları her iş için yeniden açar, işi bitince kapatırsın.
- Çoklu sunucu (multi-instance) ölçeklenebilirliği için canlı kanallarda Redis backplane veya benzeri paylaşılan bir dağıtım katmanını hazır tutarsın.
