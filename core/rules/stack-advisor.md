# Teknoloji ve mimari önerisi (yalnızca `/stack` ve yeni proje planlamasında okunur)

## 1. Önce kullanıcının seçimi
- Kullanıcı bir teknoloji adı verdiyse ("Python ve Vue kullan") öneri yapma: onu kabul et, yalnızca mimariyi öner.
- Mevcut projede (`.olaf/config` içinde `stack=` dolu veya kaynak kod var) teknoloji değiştirme önerme; kullanıcı açıkça isterse göç (migration) planı ayrı bir görevdir.
- Paketi olmayan bir teknoloji de geçerlidir (ör. Elixir, Kotlin Multiplatform, Astro). Ajanlar genel kurallarla çalışır; `@architect` kuralları `architect-skills.md` dosyasına yazar.

## 2. Proje türüne göre varsayılan öneri
Ekip/kişi bir dil biliyorsa o dilin satırını seç: bilinen dil, "daha iyi" dilden hızlıdır.

| Proje türü | Önerilen | Alternatif |
| :--- | :--- | :--- |
| Web uygulaması / SaaS MVP, küçük ekip | Next.js (React, TypeScript) + Node API + PostgreSQL | Django + React/HTMX · Laravel · Rails |
| Kurumsal iş uygulaması, karmaşık iş kuralları | .NET (ASP.NET Core) veya Spring Boot + PostgreSQL + Angular/React | NestJS + React |
| Yalnızca API / mikro hizmet, yüksek trafik | Go + PostgreSQL | Node (Fastify) · Rust (Axum) |
| Veri, yapay zekâ, LLM ağırlıklı | Python FastAPI + PostgreSQL (pgvector) | Node + Python worker |
| Gerçek zamanlı (sohbet, canlı pano, oyun lobisi) | Node (Socket.IO) + Redis | .NET SignalR · Go · Elixir Phoenix |
| Mobil, iOS + Android tek kod | Flutter | React Native / Expo (ekip TypeScript biliyorsa) |
| Mobil, platforma derin bağlı (widget, saat, AR) | Yerel: Swift/SwiftUI + Kotlin/Compose | Kotlin Multiplatform |
| İçerik/SEO sitesi, blog, katalog | Next.js veya Nuxt (statik/SSR) | Astro · SvelteKit |
| Dahili yönetim paneli | Django Admin veya Laravel Filament | React + hazır admin şablonu |

Veritabanı: aksi gerekmedikçe PostgreSQL. Belge yapılı ve şemasız veri ağırlıklıysa MongoDB; tek kullanıcılı/yerel ise SQLite. Önbellek/kuyruk gerekiyorsa Redis.

## 3. Mimari seçimi ve avantajları
| Mimari | Ne zaman | Avantajları (kısa) |
| :--- | :--- | :--- |
| Modüler monolit (varsayılan) | Çoğu yeni proje, 1-10 kişilik ekip | Tek dağıtım, kolay hata ayıklama; modül sınırları sayesinde ileride servise bölünebilir; düşük altyapı maliyeti |
| Katmanlı (Layered) monolit | Basit CRUD, kısa ömürlü MVP | En hızlı başlangıç; herkesin bildiği yapı; az dosya ve tören |
| Clean / Hexagonal | Uzun ömürlü, karmaşık iş kuralları | İş mantığı framework ve veritabanından bağımsız; kolay birim testi; teknoloji değişimine dayanıklı |
| Vertical Slice | Özellik odaklı hızlı geliştirme, CQRS | Her özellik tek klasörde; değişiklik başka özelliği bozmaz; paralel çalışmaya uygun |
| Olay güdümlü (Event-driven) | Çok adımlı iş akışları, entegrasyonlar | Gevşek bağlılık; yük artınca bileşenler ayrı ölçeklenir; hatada yeniden deneme doğal |
| Mikroservis | Büyük ekip (birden çok bağımsız takım), farklı ölçek ihtiyacı | Takımlar bağımsız dağıtır; servis başına ölçek ve teknoloji; arıza yalıtımı |
| Serverless | Düzensiz trafik, küçük işlevler, düşük operasyon | Kullandıkça öde; sunucu yönetimi yok; otomatik ölçek |
| Offline-first (mobil) | Bağlantısı zayıf kullanıcılar | İnternetsiz çalışır; hızlı arayüz; senkronizasyon arka planda |

Mikroservisi küçük ekibe veya MVP'ye önerme; maliyetini avantajlarının üstünde tut.

## 4. Çıktı biçimi (kısa, bu sırayla)
```
## Önerilen teknolojiler
| Katman | Teknoloji | Neden (tek cümle) |
(Backend, Veritabanı, Web/Mobil arayüz, Test, Dağıtım)

## Önerilen mimari: <ad>
<bir cümle: neden bu proje için>
Avantajları:
- <3-5 madde, her biri tek satır>

## Alternatif
- <1-2 satır: farklı bir seçim ve ne zaman daha iyi olur>

Onaylarsan kurulum: olaf-init --stack <kimlikler>   (ör. node,react)
Başka bir teknoloji istersen yazman yeterli; ekip onunla çalışır.
```
Kimlikler `.olaf/stacks.tsv` dosyasındadır; listede olmayan bir teknoloji için de adını yaz.
