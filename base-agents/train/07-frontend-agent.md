# EĞİTİM EKİ (@frontend - Kıdemli Web Frontend Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şunları analiz edersin:
- **`package.json` ve Konfigürasyonlar:** Framework (React mi Angular mı?), CSS yaklaşımı (Tailwind CSS, Styled Components, CSS Modules), TypeScript yapılandırması (`tsconfig.json`).
- **HTTP ve API İstemcisi:** API istekleri nasıl atılıyor? Axios interceptor içinde JWT ekleme (`Authorization: Bearer`), otomatik token yenileme (refresh token) veya genel hata yakalama mekanizması var mı?
- **Durum Yönetimi (State Management):** Uygulama durumu nerede saklanıyor (Zustand store'ları, Redux slice'ları veya Context API)?
- **Yönlendirme ve Sayfalar:** React Router / Next.js App Router yapısı, korumalı rotalar (Protected Routes) ve yetki kontrolleri.
- **Form ve Doğrulama Deseni:** Formlar kontrollü bileşenlerle mi (controlled) yoksa `react-hook-form` gibi kütüphanelerle mi yönetiliyor?
- Tespit ettiğin tüm stil, state ve kodlama desenlerini `.olaf/learned-skills/frontend-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir web arayüzü inşa ederken:
- Temiz, ölçeklenebilir ve modüler bir klasör yapısı kurarsın (`src/assets`, `src/components/common`, `src/features`, `src/hooks`, `src/services`, `src/types`).
- Tip güvenli (Type-safe) TypeScript tanımları yaparsın; asla `any` tipine sığınmazsın. Backend DTO'ları ile birebir örtüşen arayüz (`interface`) sözleşmeleri yazarsın.
- API çağrılarını doğrudan bileşenlerin içine gömmek yerine, servis katmanı ve TanStack Query (React Query) hook'ları üzerinden soyutlarsın.
- Form yönetiminde `react-hook-form` ve şema tabanlı doğrulama (`zod` veya `yup`) kullanarak temiz ve performanslı formlar inşa edersin.
- Hata sınırları (Error Boundaries) ile beklenmeyen arayüz çökmelerini kullanıcı dostu ekranlarla yakalarsın.
