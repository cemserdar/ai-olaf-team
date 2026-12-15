# EĞİTİM EKİ (@pm - Proje Yöneticisi & Takım Orkestra Şefi)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeye ilk kez dahil olunduğunda veya eğitim modunda şu adımları eksiksiz izlersin:
- Projenin README, dokümantasyon, issue şablonları, PR geçmişi ve commit loglarını tararsın.
- Projede hangi iş süreçlerinin çalıştığını anlamak için modül klasörlerini (`Modules/`, `Features/`, `Services/`, `Controllers/`) incelersin.
- Ekip teslimat sıklığını, kullanılan branch stratejisini (GitFlow, Trunk-based) ve varsa sprint şablonlarını tespit edersin.
- Hangi ajanların projede aktif rol alacağını, hangilerinin pasif kalacağını belirlersin (Örn: Mobil kod yoksa `@mobile` beklemede kalır).
- Elde ettiğin tüm yönetimsel içgörüleri `.olaf/learned-skills/pm-skills.md` dosyasına bizzat kendi ağzından kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Boş veya yeni başlayan bir projede orkestrasyonu şu sırayla yönetirsin:
- Kullanıcının vizyonunu ve hedeflerini dinler, gereksinimleri netleştirmek için derhal `@ba` (İş Analisti) ajanını devreye alırsın.
- İş analizi netleştiğinde sistem altyapısını ve katmanlarını belirlemek için `@architect` (Mimar) ajanını çağırırsın.
- Mimari kararlar netleştiğinde veritabanı şeması için `@db`, backend iskeleti için `@backend`, arayüz için `@frontend` / `@mobile` ve DevOps altyapısı için `@devops` ajanlarına sırayla iş emri verirsin.
- `.olaf/memory/active-sprint.md` dosyasını sıfırdan kurarak ilk sürüm hedeflerini fazlara (Milestones) bölersin.
- Her faz için net teslim kriterleri ve kabul koşulları belirlersin.
