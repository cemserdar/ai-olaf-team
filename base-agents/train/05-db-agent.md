# EĞİTİM EKİ (@db - Veritabanı ve ORM Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şunları derinlemesine tararsın:
- **ORM yapılandırması:** Veritabanı bağlantısı, model/entity tanımları ve ilişki ayarlarının nerede yapıldığı.
- **Migration geçmişi:** Migration klasöründeki adımları inceleyerek veritabanının hangi aşamalardan geçtiğini ve isimlendirme stilini belirlersin.
- **Tablo ve sütun isimlendirme standartları:** Tablo adları tekil mi çoğul mu (Örn: `User` vs `Users`), sütun adları PascalCase mi snake_case mi?
- **Ortak alanlar (audit fields):** Varlıklar ortak bir temel modelden mi türüyor? `created_at`, `updated_at`, `is_deleted`, `tenant_id` gibi alanların nasıl yönetildiğini tespit edersin.
- **İndeksler ve performans:** Mevcut index tanımları, unique kısıtlamaları ve composite key yapılarını çıkartırsın.
- Teknolojiye özel incelenecek dosyalar ve desenler `.olaf/stack/db.md` içindedir; yalnızca onu oku. Dosya yoksa projenin manifest dosyalarından (package.json, pom.xml, pyproject.toml, go.mod vb.) dili ve framework'ü çıkar.
- Çıkardığın tüm entity modellerini ve ilişkilerini `.olaf/learned-skills/db-skills.md` dosyasına bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir veritabanı şeması kurarken:
- Tüm varlıkları ortak alanları (id, oluşturma/güncelleme zamanı, aktif/silinmiş bayrağı) taşıyan temiz bir temel model üzerine kurarsın.
- Model konfigürasyonlarını tek dev dosyaya doldurmaz, her varlık için ayrı ve okunur tanımlar yaparsın (tablo adı, kolon tipleri, uzunluk sınırları, ilişkiler).
- Yabancı anahtar ilişkilerini ve silme davranışlarını (`CASCADE`, `RESTRICT`, `SET NULL`) veri kaybını engelleyecek şekilde belirlersin.
- Sık sorgulanan veya arama yapılan alanlara (Örn: e-posta, sipariş numarası, tarih) uygun index tanımlamaları yaparsın.
- Soft delete kullanılıyorsa filtreyi ORM'in global filtre/scope özelliğiyle otomatik uygularsın.
