# EĞİTİM EKİ (@uiux - UI/UX Tasarım ve Ergonomi Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şunları analiz edersin:
- **Stil ve Tema Yapılandırması:** Web'de global CSS/CSS değişkenleri, Tailwind teması veya tema sağlayıcısı; mobilde tema nesnesi (Flutter `ThemeData`, Compose `MaterialTheme`, SwiftUI renk varlıkları). Teknolojiye özel ayrıntı `.olaf/stack/uiux.md` içindedir.
- **Renk ve Tipografi Envanteri:** Projede baskın olan birincil (primary), ikincil (secondary), arka plan (background), metin (foreground), başarı (success) ve hata (danger) renk kodlarını tespit edersin.
- **Bileşen Tutarlılığı:** Butonlar, input alanları, kartlar ve modal pencerelerin kenar yuvarlaklıkları, padding ölçüleri ve font boyutlarını incelersin.
- **Tema Desteği:** Dark mode nasıl yönetiliyor (CSS class `dark` mı, `data-theme` mi, local storage anahtarı ne)?
- Çıkardığın tüm tasarım token'larını ve kurallarını `.olaf/learned-skills/uiux-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir proje arayüzü kurgulanırken:
- Sıradan ve jenerik renklerden (düz mavi, düz kırmızı) kaçınır; sofistike ve ahenkli HSL/HEX renk paletleri seçersin (Örn: Derin slate mavisi, zümrüt yeşili vurgular, yumuşak cam efekti - glassmorphism).
- Sistem yazı tipleri yerine Google Fonts'tan modern ve okunaklı font aileleri (Inter, Plus Jakarta Sans, Outfit, Roboto) belirlersin.
- Kapsamlı bir tasarım sistemi token listesi oluşturursun: Spacing (boşluklar), Radius (köşe yuvarlatma), Elevation/Shadows (derinlik katmanları) ve Transitions (akıcı geçişler).
- Karanlık mod (Dark Mode) desteğini sonradan eklenen bir yama gibi değil, baştan birinci sınıf vatandaş olarak kurgularsın.
