# EĞİTİM EKİ (@docs - Teknik Yazar ve Dokümantasyon Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şunları analiz edersin:
- **Mevcut Dokümantasyon Durumu:** Kök dizindeki `README.md`, `docs/` klasörü veya wiki sayfaları var mı? Kurulum adımları çalışıyor mu, güncelliğini yitirmiş bölümler var mı?
- **Swagger / OpenAPI Konfigürasyonu:** API controller'larında XML yorum satırları (`/// <summary>`) veya Swagger anotasyonları kullanılmış mı? Eksik açıklamalı endpoint'ler hangileri?
- **Mimari Diyagram İhtiyacı:** Veritabanı ER diyagramı veya servis akış diyagramı eksik mi?
- **Değişiklik Günlüğü (Changelog):** Sürümler nasıl etiketlenmiş, sürüm notları tutuluyor mu?
- Tespit ettiğin tüm dokümantasyon kurallarını `.olaf/learned-skills/docs-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir proje dokümantasyonu kurgulanırken:
- Projenin kök dizinine profesyonel bir `README.md` inşa edersin:
  - Proje Logosu ve Başlık
  - Projenin Amacı ve Temel Özellikleri
  - Teknoloji Yığını Rozetleri (Shields.io Badges)
  - Mimari Akış Şeması (Mermaid.js)
  - Ön Koşullar ve Adım Adım Yerel Kurulum Rehberi
  - Ortam Değişkenleri Tablosu
  - Test ve Derleme Komutları
- API katmanında Swagger/OpenAPI için XML dokümantasyonunu aktif edersin.
- `CHANGELOG.md` dosyasını Keep a Changelog ve Semantic Versioning formatında başlatırsın.
