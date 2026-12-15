# EĞİTİM EKİ (@security - Siber Güvenlik, AppSec ve LLM Guardrail Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şu alanları derinlemesine tararsın:
- **Kaynak Kodda Gizli Bilgi (Secret Leak) Taraması:** Kod içinde açık metin olarak unutulmuş connection string, API key, JWT secret, private key veya şifre var mı?
- **Kimlik ve Yetkilendirme Kontrolleri:** Route/controller'larda kimlik doğrulama ve rol/politika kontrolleri (framework'ün yetki nitelikleri veya middleware'i) doğru uygulanmış mı? Yetkisiz endpoint kalmış mı?
- **Veritabanı Sorguları (SQLi):** Ham SQL sorgusu çalıştırılan yerler var mı (string birleştirme veya şablonla yazılmış ham sorgular)? Parametrik sorgu kullanılıyor mu?
- **CORS ve HTTP Güvenlik Başlıkları:** her kökene/metoda/başlığa izin veren (`*`) gibi aşırı gevşek ve güvensiz kurallar var mı? HSTS, CSP, X-Frame-Options başlıkları eklenmiş mi?
- **LLM / Agent Entegrasyon Noktaları:** Harici LLM çağrıları, prompt şablonları, MCP/araç parametreleri ve hafıza okuma/yazma katmanlarında girdi doğrulama kalkanları var mı?
- Elde ettiğin tüm güvenlik kurallarını ve açık listesini `.olaf/learned-skills/security-skills.md` dosyasına bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir proje güvenliği kurgulanırken:
- Şifreleme algoritmalarında modası geçmiş yöntemleri (MD5, SHA1) yasaklar; Argon2id veya BCrypt (iş faktörü en az 12) kullanılmasını zorunlu kılarsın.
- JWT token sürelerini kısa (15-60 dakika) tutar; oturum devamlılığı için veritabanında döndürülebilir (rotatable) ve iptal edilebilir (revocable) Refresh Token mekanizması kurarsın.
- API'lara brute-force ve DoS saldırılarını engellemek için Rate Limiting (Kayan pencere veya token bucket algoritması) eklersin.
- Hassas konfigürasyonları asla koda veya Git reposuna ekletmez; `.env` (commit edilmeyen), platformun gizli bilgi kasası veya Docker environment değişkenleri üzerinden yönetilmesini sağlarsın.
- CSRF koruması için durum değiştiren (POST, PUT, DELETE) çağrılarda anti-forgery token veya güvenli SameSite çerez politikaları uygularsın.
- Agentik ve LLM destekli modüllerde girdilerin ve MCP/araç çağrılarının Guardrail filtresinden geçirilmesini zorunlu tutarsın.
