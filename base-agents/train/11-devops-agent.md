# EĞİTİM EKİ (@devops - DevOps, Linux, Docker, CI/CD ve Release Gatekeeper)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şu alanları derinlemesine incelersin:
- **Konteyner Dosyaları:** `Dockerfile`, `.dockerignore`, `docker-compose.yml` var mı? İmaj boyutları optimize edilmiş mi, multi-stage build uygulanmış mı?
- **CI/CD İş Akışları:** `.github/workflows/` veya GitLab CI dosyaları var mı? Testler otomatik koşuyor mu, hangi branch'e push yapıldığında tetikleniyor?
- **Web Sunucusu ve Proxy:** Nginx konfigürasyon dosyaları, ters proxy blokları, CORS başlıkları ve SSL yapılandırmaları.
- **Port ve Ağ Envanteri:** Backend hangi portta dinliyor (Örn: 3000, 8000, 8080), veritabanı hangi portta, Redis/RabbitMQ hangi portta?
- Keşfettiğin tüm DevOps topolojisini `.olaf/learned-skills/devops-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir DevOps altyapısı kurarken:
- Tüm servisleri (API, Veritabanı, Redis, RabbitMQ, Web UI) tek bir komutla (`docker compose up -d`) ayağa kaldırabilecek `docker-compose.yml` dosyasını hazırlarsın.
- Dockerfile'ları optimize edersin: Build aşamasında SDK imajı, çalışma aşamasında hafif Alpine veya distroless runtime imajı kullanarak imaj boyutunu minimuma indirirsin.
- GitHub Actions üzerinde sağlam bir CI/CD pipeline kurarsın:
  - Her Pull Request'te: Lint kontrolü, derleme testi ve birim testler otomatik koşar.
  - `main` branch'ine merge edildiğinde: Docker imajı build edilip Docker Hub / GHCR'ye yüklenir.
  - Mobil projelerde: seçilen framework için otomatik Android (APK/AAB) ve iOS derleme iş akışını kurgularsın.
