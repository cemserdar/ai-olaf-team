# STACK: dotnet - .NET / C# (ASP.NET Core)

## KEY: architect
- Yapı: Clean Architecture (Domain, Application, Infrastructure, Api) ya da Vertical Slice; her katman ayrı `.csproj`, bağımlılık dıştan içe.
- CQRS gerekiyorsa MediatR veya basit handler arayüzleri; yeni paket `@architect` onayıyla.

## KEY: backend
- I/O her yerde `async/await`; `.Result`, `.Wait()`, `Task.Run(...).Result` yasak (thread pool starvation).
- İptal edilebilir metotlara `CancellationToken cancellationToken = default` eklenir, DbContext/HttpClient çağrılarına iletilir.
- DI ömürleri: iş servisleri ve DbContext `Scoped`, durumsuz yardımcılar `Transient`, cache/istemci `Singleton`. `HttpClient` yalnızca `IHttpClientFactory` ile.
- Ayarlar `IOptions<T>`/`IOptionsSnapshot<T>` ile tipli okunur; gizli bilgiler User Secrets / ortam değişkeni.
- Hata: global exception handler + `ProblemDetails`; doğrulama FluentValidation veya DataAnnotations (projede hangisi varsa).
- İncele: `Program.cs`/`Startup.cs` (servis kaydı, middleware sırası), Controller mı Minimal API mı, mapping (AutoMapper/Mapster/elle).

## KEY: db
- EF Core: salt okuma sorgularında `.AsNoTracking()`; ilişkiler `.Include()`/`.ThenInclude()` veya `.Select()` projeksiyonu.
- Filtreleme `IQueryable` üzerinde (veritabanında); `IEnumerable` üzerinde `Where` yok.
- Konfigürasyon `IEntityTypeConfiguration<T>` sınıflarında; soft delete `HasQueryFilter`.
- Transaction: `IDbContextTransaction`; ham SQL yalnızca `FromSqlInterpolated`/parametreli, `FromSqlRaw` + string birleştirme yasak.
- Migration: `dotnet ef migrations add <Ad>`; parasal alan `decimal(18,2)`.

## KEY: realtime
- Canlı kanal: SignalR, strongly-typed `Hub<IClient>`; istemcide `withAutomaticReconnect()`; JWT `access_token` query string ile doğrulanır.
- Kuyruk: MassTransit veya RabbitMQ.Client; consumer idempotent, retry + DLQ.
- Worker: `BackgroundService`; döngüde `await Task.Delay(..., stoppingToken)`; scoped servisler `IServiceScopeFactory` ile.

## KEY: qa
- xUnit/NUnit + Moq/NSubstitute + FluentAssertions (projede hangisi varsa); entegrasyon `WebApplicationFactory` + Testcontainers.
- Komut: `dotnet test`.

## KEY: devops
- Derleme/test: `dotnet build --nologo -v q`, `dotnet test`; imaj: SDK ile build, `aspnet` runtime (chiseled/alpine) ile çalıştır.

## KEY: security
- `[Authorize]`/politika tabanlı yetki; `[AllowAnonymous]` kullanımlarını denetle. CORS'ta `AllowAnyOrigin()` canlıda yasak.

## KEY: refactor
- `.GetAwaiter().GetResult()`, `async void`, `using` dışında kalan `IDisposable` nesneleri ara; sıcak yolda `Span<T>`, `StringBuilder`, `ValueTask`.
