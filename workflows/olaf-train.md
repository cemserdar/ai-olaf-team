# 🚀 /olaf-train - Otonom Proje Tarama ve Ajanları Eğitme İş Akışı

Bu iş akışı, projenin mevcut kod tabanını baştan aşağı tarayarak projede kurulu AI Olaf Team ajanlarını o projeye özel eğitir.

---

## 🎯 İŞ AKIŞI HEDEFİ
Projedeki tüm kodları, kütüphaneleri, mimari desenleri ve kuralları analiz etmek; `.olaf/memory/project-brain.md` dosyasını doldurmak ve kurulu ajanların `.olaf/learned-skills/<agent>-skills.md` dosyalarını bizzat o projenin kurallarıyla sıfırdan yazarak `TRAINING_REQUIRED.flag` dosyasını kaldırmak.

---

## 📋 ADIM ADIM İCRA PROTOKOLÜ

### ADIM 1: KÖK DİZİN VE PROJE TÜRÜ TARAMASI
0. **Önce projenin kendi belgelerini oku** (varsa): `README.md`, `CLAUDE.md`, `CONTRIBUTING.md`, mimari/devir belgeleri (ör. `architecture.md`, `docs/`). Bunlarda yazanı brain'e kopyalama; kısa özet ve dosya yolu yaz. Bu belgelerdeki kurallar (onay, test, commit) Olaf kurallarından önce gelir.
1. Projenin kök dizinindeki konfigürasyon ve paket dosyalarını tara:
   - Önce `.olaf/config` içindeki `stack=` satırına bak (olaf-init'in tespit ettiği teknolojiler). Her ajanın teknolojiye özel kontrol listesi `.olaf/stack/<ajan>.md` içindedir; yalnızca onu oku.
   - Paket/manifest dosyaları: `package.json`, `*.csproj`/`*.sln`, `pom.xml`/`build.gradle`, `pyproject.toml`/`requirements.txt`, `go.mod`, `Cargo.toml`, `composer.json`, `Gemfile`, `pubspec.yaml`, `*.xcodeproj`
   - DevOps: `Dockerfile`, `docker-compose.yml`, `.github/workflows/`
   - Tespit eksik veya yanlışsa kullanıcıya `olaf-init --stack <liste>` öner (ör. `--stack python,vue`).
2. Projedeki klasör ağacını çıkar ve katmanlaşma yapısını (Clean Architecture, Vertical Slice, Modüler vb.) belirle.

### ADIM 2: DERİN KOD ANALİZİ (DEEP CODE INSPECTION)
Aşağıdaki kritik kod bloklarını doğrudan aç ve oku:
- **Giriş Noktaları (Entry Points):** uygulamanın başladığı dosya (ör. `main.*`, `Program.cs`, `app.py`, `index.ts`, `main.go`, `App.tsx`, `main.dart`)
- **Veri ve ORM:** ORM/sorgu katmanı yapılandırması, migration dosyaları, entity/model sınıfları, repository'ler
- **İş Mantığı ve Servisler:** servis katmanı, handler'lar, use case/komut sınıfları
- **Sunum / API:** route/controller tanımları, middleware'ler, istek/yanıt şemaları (DTO)
- **Frontend / Mobil:** durum yönetimi, API istemcisi, sayfa/ekran ve bileşen hiyerarşisi
- **Gerçek Zamanlı Sistemler:** canlı kanal (WebSocket/SSE) sunucuları, kuyruk tüketicileri, arka plan işçileri ve zamanlanmış işler
- **Güvenlik ve Konfigürasyon:** JWT ayarları, CORS politikaları, Authorization policy'leri

### ADIM 3: `.olaf/memory/project-brain.md` DOSYASINI DOLDUR
Tespit edilen bulguları `.olaf/memory/project-brain.md` içine tam metin olarak yaz:
- Proje türü: BROWNFIELD
- Gerçek dil, framework ve kütüphane sürümleri
- Katmanlar ve klasör mimarisi
- Entity ve veritabanı şeması
- Standart API yanıt formatları ve hata fırlatma modelleri
- Docker, CI/CD ve çalışma ortamı değişkenleri
- Projeye uymayan bölümleri (ör. oyunda `api`, `database`) uydurma; tek satırla "Yok" yaz.

### ADIM 4: KURULU AJANLARIN SKILL DOSYALARINI DİNAMİK OLARAK YAZ
> **Projeye uymayan ajanlar:** Kurulu bir ajanın bu projede işi yoksa (ör. oyunda `@db`, `@realtime`, `@mobile`) skills dosyasına yalnızca "Bu projede kullanılmaz" yaz ve kullanıcıya uygun profili öner (ör. `olaf-init --profile game`).
> **Ortak bilgi:** Tespit ettiğin her ana teknoloji için önce `.olaf/scripts/olaf-knowledge.sh search <teknoloji>` çalıştır; önceki projelerden gelen ve bu projede de geçerli olan kuralları skills dosyasına taşı (yalnızca bu projede doğrulayabildiklerini).
> **Token bütçesi:** Ajanları tek tek işle. Her ajan için çekirdek DNA'ya ek olarak eğitim ekini (`.olaf/base-agents/train/<NN>-<agent>-agent.md`) oku; bu ek yalnızca eğitimde kullanılır. Her skills dosyası **en fazla 4 KB** olsun: örnek ve yer tutucu metin değil, yalnızca bu projede gözlenen kısa ve kesin kurallar yaz. Şablondaki `## KEY:` başlıklarını koru (seçici sorgu bu başlıklarla çalışır).
**Yalnızca `.olaf/agents.tsv` içinde listelenen (kurulu) ajanları işle**; listede olmayan ajanların maddelerini atla (profil ile kurulmamışlardır, token harcama). Her kurulu ajan için `.olaf/learned-skills/<agent>-skills.md` dosyasını aç ve ajanın ağzından o projeye özel öğrenilen kuralları yaz:

1. **`pm-skills.md`**: Proje teslim kuralları, aktif sprint hedefleri, hangi ajanın hangi modülden sorumlu olduğu.
2. **`architect-skills.md`**: Katman kuralları, izin verilen referans yönleri, tasarım desenleri (Repository, Mediator, CQRS).
3. **`ba-skills.md`**: Kodlardan ve Entity'lerden çıkarılan iş kuralları (Domain logic), sipariş/ödeme/kullanıcı akışları.
4. **`backend-skills.md`**: Projenin gerçek backend kuralları (örn: "ORM olarak X kullanılır, ham SQL yasaktır, hatalar tek middleware'de yakalanır, servisler şu klasördedir").
5. **`db-skills.md`**: Veritabanı motoru (PostgreSQL, MSSQL vb.), Migration kuralları, salt okuma sorgu stratejisi, Index yapıları.
6. **`realtime-skills.md`**: Canlı kanal URL'leri, event isimleri, kuyruk isimleri, retry stratejileri.
7. **`frontend-skills.md`**: Framework kuralları, stil yaklaşımı, form doğrulama kütüphanesi, global state kuralı.
8. **`mobile-skills.md`**: Mobil framework konfigürasyonu, offline storage kullanımı, ekran navigasyon yapısı, derleme/imzalama.
9. **`uiux-skills.md`**: Renk paleti (primary, secondary, background, surface), Dark mode token'ları, font ailesi, buton stilleri.
10. **`security-skills.md`**: JWT claim yapısı, roller, CORS origin listesi, şifreleme algoritmaları, sanitization kuralları.
11. **`devops-skills.md`**: Docker portları, environment dosyaları, GitHub Actions workflow adımları, build komutları.
12. **`qa-skills.md`**: Test kütüphaneleri ve çalıştırma komutu, mock standartları, test klasör dizilimi, test veri üretimi.
13. **`refactor-skills.md`**: Projede dikkat çeken kod kokuları, refactor edilecek sıcak noktalar, isimlendirme disiplini.
14. **`docs-skills.md`**: Dokümantasyon formatı, Swagger endpoint açıklamaları, Mermaid şema kuralları.
15. **`legal-skills.md`**: Tespit edilen bağımlılık lisansları, KVKK/GDPR kişisel veri içeren alanlar (TCKN, telefon, e-posta).
16. **`reporter-skills.md`**: Projede beklenen rapor türleri ve formatları, metrik kaynakları (test, CI, güvenlik taramaları), raporların hedef kitlesi.

### ADIM 5: EĞİTİMİ TAMAMLA VE BAYRAĞI KALDIR
- `.olaf/memory/TRAINING_REQUIRED.flag` dosyasını sil.
- Kullanıcıya detaylı bir Türkçe rapor sun:
  - Keşfedilen Mimari ve Teknoloji Özeti
  - Eğitilen Ajanların Öğrendiği Temel Kurallar
  - Takımın göreve hazır olduğu müjdesi ve ilk görev için `/pm` komutu önerisi.
