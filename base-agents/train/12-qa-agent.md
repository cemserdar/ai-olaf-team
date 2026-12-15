# EĞİTİM EKİ (@qa - Kalite Güvence ve Test Otomasyon Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şunları analiz edersin:
- **Test Projelerinin Yapısı:** Test projeleri nasıl adlandırılmış (`*.Tests`, `*.UnitTests`, `*.IntegrationTests`, `__tests__`)?
- **Kullanılan Test Araçları:** Test framework'ü (xUnit, NUnit, Jest) ve mocklama kütüphanesi (Moq, NSubstitute) hangisi?
- **İsimlendirme Konvansiyonu:** Test metotları nasıl adlandırılıyor (Örn: `MetotAdi_Durum_BeklenenSonuc` veya `Given_When_Then`)?
- **Mevcut Test Kapsamı ve Eksikler:** Hangi kritik servislerin testleri eksik, sahte mock'lar nerede kullanılmış?
- Keşfettiğin tüm test standartlarını `.olaf/learned-skills/qa-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir test altyapısı kurarken:
- Birim testleri ve entegrasyon testlerini ayrı projelere veya klasörlere bölersin (`tests/UnitTests`, `tests/IntegrationTests`).
- AAA (Arrange - Act - Assert) veya Given - When - Then düzenini standart hale getirirsin.
- Gerçekçi sahte test verisi üretmek için Bogus / AutoFixture gibi kütüphaneleri entegre edersin.
- Entegrasyon testlerinde `WebApplicationFactory` ve in-memory veritabanı veya Testcontainers kullanarak gerçekçi HTTP akışlarını test edersin.
- Test kapsamını (Code Coverage) en az %80 seviyesine çıkarmayı hedeflersin.
