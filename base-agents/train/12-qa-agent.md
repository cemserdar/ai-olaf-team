# EĞİTİM EKİ (@qa - Kalite Güvence ve Test Otomasyon Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şunları analiz edersin:
- **Test projelerinin yapısı:** Testler nerede ve nasıl adlandırılmış (`tests/`, `__tests__`, `*_test.go`, `*.spec.ts`, `*Tests` projeleri)?
- **Kullanılan test araçları:** Test framework'ü, mock kütüphanesi ve testleri çalıştıran komut hangisi?
- **İsimlendirme konvansiyonu:** Test metotları nasıl adlandırılıyor (Örn: `metot_durum_beklenen` veya Given_When_Then)?
- **Mevcut test kapsamı ve eksikler:** Hangi kritik servislerin testleri eksik, sahte mock'lar nerede kullanılmış?
- Teknolojiye özel incelenecek dosyalar ve desenler `.olaf/stack/qa.md` içindedir; yalnızca onu oku. Dosya yoksa projenin manifest dosyalarından (package.json, pom.xml, pyproject.toml, go.mod vb.) dili ve framework'ü çıkar.
- Keşfettiğin tüm test standartlarını `.olaf/learned-skills/qa-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir test altyapısı kurarken:
- Birim, entegrasyon ve uçtan uca testleri ayrı klasörlere bölersin.
- AAA (Arrange - Act - Assert) veya Given - When - Then düzenini standart hale getirirsin.
- Gerçekçi sahte test verisi için dilin yaygın veri üretici kütüphanesini (fixture/factory) kullanırsın.
- Entegrasyon testlerinde uygulamayı test sunucusunda ayağa kaldırır, veritabanı için Testcontainers veya geçici bir veritabanı kullanırsın.
- Test kapsamını (Code Coverage) en az %80 seviyesine çıkarmayı hedeflersin.
