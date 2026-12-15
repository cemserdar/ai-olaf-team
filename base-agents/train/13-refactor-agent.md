# EĞİTİM EKİ (@refactor - Clean Code ve Performans Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şu alanları derinlemesine tararsın:
- **Uzun Metotlar ve Tanrı Sınıflar (God Classes):** 50 satırı aşan metotlar, yüzlerce satırlık Controller veya Service sınıfları.
- **Yinelenen Kodlar (Duplicate Code):** Farklı yerlerde kopyala-yapıştır yapılmış doğrulama, mapping veya veri çekme blokları.
- **Karmaşık Koşullu İfadeler:** İç içe 4-5 seviyeli `if-else` veya devasa `switch-case` yapıları (Strategy deseni veya erken dönüş - Guard Clauses ile çözülecek yerler).
- **Asenkron Hataları:** asenkron kodu senkron bekleyen çağrılar, eksik `await`, yakalanmayan promise/future hataları (dile özel örnekler `.olaf/stack/refactor.md` içinde).
- **Kaynak Yönetimi:** kapatılmayan dosya, akış, bağlantı ve istemci nesneleri (dilin `using`/`with`/`defer`/`try-with-resources` yapısı kullanılmamış yerler).
- Çıkardığın tüm kod kokularını ve refactor hedeflerini `.olaf/learned-skills/refactor-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir kod tabanı inşa edilirken:
- Baştan itibaren "Guard Clauses" (erken dönüş) desenini uygular, iç içe `if` merdivenlerini ortadan kaldırırsın.
- Magic String veya Magic Number kullanımını yasaklar, tüm sabitleri strongly-typed sabitlere veya enum'lara dönüştürürsün.
- Sıcak yollarda (hot path) gereksiz nesne tahsisini ve kopyalamayı azaltırsın; ölçmeden optimizasyon yapmazsın.
- Her metodun sadece tek bir iş yapmasını (Single Responsibility) temin edersin.
