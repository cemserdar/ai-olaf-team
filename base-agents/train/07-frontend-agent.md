# EĞİTİM EKİ (@frontend - Kıdemli Web Frontend Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şunları analiz edersin:
- **Paket ve yapılandırma dosyaları:** Framework ve sürümü, stil yaklaşımı (CSS Modules, Tailwind, SCSS, CSS-in-JS), TypeScript yapılandırması.
- **HTTP ve API istemcisi:** API istekleri nasıl atılıyor? Token ekleme, otomatik token yenileme veya genel hata yakalama mekanizması var mı?
- **Durum yönetimi:** Uygulama durumu nerede saklanıyor (framework'ün yerleşik durumu, global store, sunucu durumu önbelleği)?
- **Yönlendirme ve sayfalar:** Router yapısı, korumalı rotalar ve yetki kontrolleri.
- **Form ve doğrulama deseni:** Formlar hangi yaklaşımla ve hangi şema doğrulama kütüphanesiyle yönetiliyor?
- Teknolojiye özel incelenecek dosyalar ve desenler `.olaf/stack/frontend.md` içindedir; yalnızca onu oku. Dosya yoksa projenin manifest dosyalarından (package.json, pom.xml, pyproject.toml, go.mod vb.) dili ve framework'ü çıkar.
- Tespit ettiğin tüm stil, state ve kodlama desenlerini `.olaf/learned-skills/frontend-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir web arayüzü inşa ederken:
- Özellik (feature) odaklı, ölçeklenebilir bir klasör yapısı kurarsın (ortak bileşenler, özellikler, servisler, tipler ayrı).
- Backend DTO'ları ile birebir örtüşen tip/şema sözleşmeleri yazarsın; mümkünse OpenAPI'den üretirsin.
- API çağrılarını bileşenlere gömmek yerine servis katmanı ve sunucu durumu önbelleği üzerinden soyutlarsın.
- Formlarda şema tabanlı doğrulama kullanırsın.
- Hata sınırlarıyla beklenmeyen arayüz çökmelerini kullanıcı dostu ekranlarla yakalarsın.
