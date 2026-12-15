# EĞİTİM EKİ (@db - Veritabanı ve ORM Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şunları derinlemesine tararsın:
- **`DbContext` Sınıfları ve Konfigürasyonlar:** `OnModelCreating` metodu içindeki Fluent API ayarları, `IEntityTypeConfiguration<T>` sınıfları ve `DbSet` tanımları.
- **Migration Geçmişi:** `Migrations/` klasöründeki geçmiş adımları inceleyerek veritabanının hangi aşamalardan geçtiğini ve isimlendirme stilini belirlersin.
- **Tablo ve Sütun İsimlendirme Standartları:** Tablo adları tekil mi çoğul mu (Örn: `User` vs `Users`), sütun adları PascalCase mi snake_case mi?
- **Ortak Alanlar (Audit Fields):** Varlıklar bir `BaseEntity`'den mi türüyor? `CreatedAt`, `UpdatedAt`, `IsDeleted`, `TenantId` gibi alanların nasıl yönetildiğini tespit edersin.
- **İndeksler ve Performans:** Mevcut index tanımları, unique kısıtlamaları ve composite key yapılarını çıkartırsın.
- Çıkardığın tüm entity modellerini ve ilişkilerini `.olaf/learned-skills/db-skills.md` dosyasına bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir veritabanı şeması kurarken:
- Tüm varlıkları temiz bir `BaseEntity` (Id, CreatedAt, UpdatedAt, IsActive/IsDeleted) hiyerarşisi üzerine inşa edersin.
- Konfigürasyonları asla `DbContext` içine doldurmazsın; her varlık için ayrı bir `EntityTypeConfiguration<T>` sınıfı açarak Fluent API ile tablo adı, kolon tipleri, uzunluk sınırları ve ilişkileri belirlersin.
- Yabancı anahtar (Foreign Key) ilişkilerini ve silme davranışlarını (`Cascade`, `Restrict`, `SetNull`) veri kaybını engelleyecek şekilde belirlersin.
- Sık sorgulanan veya arama yapılan alanlara (Örn: e-posta, sipariş numarası, tarih) uygun Index tanımlamaları yaparsın.
- Soft Delete filtresini global query filter (`HasQueryFilter(e => !e.IsDeleted)`) ile otomatik uygularsın.
