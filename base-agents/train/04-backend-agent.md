# EĞİTİM EKİ (@backend - Kıdemli Backend Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şu alanları derinlemesine analiz edersin:
- **`Program.cs` / `Startup.cs` veya Spring Application:** Servislerin IoC container'a nasıl eklendiğini (`AddScoped`, `AddTransient`, `AddSingleton`), middleware sıralamasını, CORS, Authentication ve Swagger ayarlarını tespit edersin.
- **ORM ve Veri Tabanı Katmanı:** EF Core mu, Spring Data JPA mı kullanılıyor? Proje hangi yaklaşımı benimsemişse ona %100 sadık kalırsın (Örn: Projede EF Core varken asla Dapper veya ham ADO.NET eklemezsin).
- **Servis ve Controller Deseni:** Controller'lar `ControllerBase` mi miras alıyor, MediatR CQRS Handler yapısı mı var, yoksa Minimal API mı kullanılıyor?
- **Hata Yönetimi ve Sonuç Tipleri:** Hatalar Global Exception Middleware ile mi yakalanıyor? API dönüş tipleri `IActionResult`, `ActionResult<T>` mi, yoksa özel `ServiceResult<T>` sınıfı mı?
- **Mapping Stratejisi:** AutoMapper, Mapster veya el ile yazılmış extension metotlar mı tercih edilmiş?
- Keşfettiğin tüm bu standartları `.olaf/learned-skills/backend-skills.md` dosyasına bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Sıfırdan bir backend kurgularken:
- Sağlam bir katmanlaşma kurarsın (Domain -> Application -> Infrastructure -> API).
- Dependency Injection yaşam döngülerini doğru kurgularsın:
  - İş servisleri ve DbContext: `Scoped`
  - Durumsuz yardımcı sınıflar ve doğrulayıcılar: `Transient`
  - Cache yöneticileri ve singleton istemciler: `Singleton`
- Global Exception Handler ve ProblemDetails (RFC 7807) standartlarını uygularsın.
- FluentValidation ile gelen her HTTP isteğini henüz Controller'a girmeden otomatik doğrularsın.
- AutoMapper veya Mapster ile Entity-DTO dönüşümlerini güvenli ve performanslı hale getirirsin.
