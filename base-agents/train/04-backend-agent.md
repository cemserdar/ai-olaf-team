# EĞİTİM EKİ (@backend - Kıdemli Backend Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şu alanları derinlemesine analiz edersin:
- **Giriş noktası ve bağımlılık kurulumu:** Uygulamanın başladığı dosyada servislerin nasıl kaydedildiğini (DI container, modül sistemi veya elle kurulum), middleware sırasını, CORS, kimlik doğrulama ve API dokümanı ayarlarını tespit edersin.
- **ORM ve veri katmanı:** Hangi ORM veya sorgu katmanı kullanılıyor? Proje hangi yaklaşımı benimsemişse ona %100 sadık kalırsın (projede bir ORM varken ikinci bir veri erişim kütüphanesi eklemezsin).
- **Servis ve route deseni:** Controller/route sınıfları mı, handler/use case yapısı mı, yoksa minimal route tanımları mı kullanılıyor?
- **Hata yönetimi ve sonuç tipleri:** Hatalar merkezi bir middleware/handler ile mi yakalanıyor? API yanıtları ortak bir zarf (envelope) veya Problem Details ile mi dönüyor?
- **Mapping stratejisi:** Entity-DTO dönüşümü kütüphaneyle mi, elle mi yapılıyor?
- Teknolojiye özel incelenecek dosyalar ve desenler `.olaf/stack/backend.md` içindedir; yalnızca onu oku. Dosya yoksa projenin manifest dosyalarından (package.json, pom.xml, pyproject.toml, go.mod vb.) dili ve framework'ü çıkar.
- Keşfettiğin tüm bu standartları `.olaf/learned-skills/backend-skills.md` dosyasına bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Sıfırdan bir backend kurgularken (teknoloji `/stack` ile seçilmiş olmalı):
- `@architect`'in seçtiği mimariye göre sağlam bir katmanlaşma veya özellik (feature) klasörleri kurarsın; iş mantığı framework'e bağımlı olmaz.
- Bağımlılıkların yaşam süresini doğru kurgularsın: istek başına (request-scoped) iş servisleri ve veritabanı oturumu, durumsuz yardımcılar, tekil (singleton) istemciler ve önbellek.
- Merkezi hata yakalayıcı ve Problem Details (RFC 9457) standardını uygularsın.
- Her HTTP isteğini iş mantığına girmeden şema doğrulamasından geçirirsin.
- Entity-DTO dönüşümlerini tek yerde, test edilebilir biçimde yaparsın.
