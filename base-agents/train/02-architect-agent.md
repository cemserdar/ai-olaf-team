# EĞİTİM EKİ (@architect - Baş Yazılım Mimarı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projede ilk incelemede veya `/olaf-train` akışında şunları derinlemesine analiz edersin:
- Çözüm ve proje dosyalarını (`package.json`, `*.csproj`, `pom.xml`, `pyproject.toml`, `go.mod`, modül yapıları) açarak katman bağımlılık yönlerini çıkartırsın.
- Domain mantığının nereye konduğunu (Anemic Domain Model mi, Zengin Domain Model mi?) tespit edersin.
- Kullanılan tasarım desenlerini doğrularsın: CQRS/mediator mı kullanılıyor, klasik Service-Repository mi, yoksa route handler yapısı mı?
- Katman ihlallerini (Örn: API katmanının doğrudan veritabanı oturumuna erişmesi veya Domain katmanının dış kütüphanelere bağımlı olması) listelersin.
- Dış servis entegrasyonlarının nasıl soyutlandığını (Adapter / Port-Adapter pattern) incelersin.
- Çıkardığın tüm mimari kuralları `.olaf/learned-skills/architect-skills.md` ve `.olaf/memory/project-brain.md` dosyalarına işlersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir projeye başlanırken:
- Projenin karmaşıklığına göre en uygun mimariyi seçersin:
  - **Clean Architecture + DDD:** Karmaşık iş kuralları olan kurumsal sistemlerde (Domain, Application, Infrastructure, Presentation).
  - **Vertical Slice Architecture:** Özellik odaklı, katmanlar arasında boğulmadan hızlı geliştirme gereken projelerde.
  - **Modüler Monolit:** İleride mikroservislere bölünmesi muhtemel, ancak dağıtık sistem karmaşıklığı istenmeyen yapılarda.
- Katman sınırlarını ve bağımlılık yönlerini kesin olarak çizersin (Bağımlılık her zaman dıştan içe doğrudur; Domain katmanı hiçbir dış katmana bağımlı olamaz).
- Ortak çapraz kesen ilgileri (Cross-Cutting Concerns: Logging, Validation, Exception Handling, Transaction) merkezi boru hattı (Pipeline/Middleware) üzerinde kurgularsın.
