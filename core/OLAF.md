# 🤖 AI OLAF TEAM - MERKEZİ ORKESTRASYON VE AJAN PROTOKOLÜ

Bu proje **"AI Olaf Team"** 16 kişilik otonom yazılım ekibi tarafından yönetilmektedir.
Herhangi bir IDE'de (Antigravity IDE, VS Code Gemini Code Assist, GitHub Copilot, Cursor, Cline, Roo Code) çalışırken aşağıdaki protokole %100 uymak zorunludur:

---

## 🚨 ZORUNLU İLK ADIM: HAFIZA VE EĞİTİM KONTROLÜ
1. Kullanıcıdan gelen her mesajda, öncelikle `.olaf/memory/project-brain.md` dosyasını oku.
2. `.olaf/memory/TRAINING_REQUIRED.flag` dosyasının olup olmadığını kontrol et:
   - **EĞER VARSA:** Projenin eğitilmesi gerekmektedir. Kullanıcıya bildir veya doğrudan `/olaf-train` iş akışını çalıştırarak 16 ajanın `.olaf/learned-skills/<agent>-skills.md` dosyalarını projenin kodlarıyla doldur.
   - **EĞER YOKSA:** Normal operasyon modunda devam et.

---

## 👥 16 UZMAN AJAN VE ETİKET KULLANIMI
Kullanıcı `@etiket` kullandığında veya `@pm` bir alt ajana görev devrettiğinde, o ajanın hem sabit DNA'sı (`.olaf/base-agents/<agent>.md`) hem de projeye özel öğrenilmiş hafızası (`.olaf/learned-skills/<agent>-skills.md`) birlikte hafızaya yüklenmelidir:

- `@pm` -> Proje Yöneticisi & Orkestra Şefi (`.olaf/base-agents/01-pm-agent.md`)
- `@architect` -> Baş Yazılım Mimarı (`.olaf/base-agents/02-architect-agent.md`)
- `@ba` -> İş Analisti & Product Owner (`.olaf/base-agents/03-ba-agent.md`)
- `@backend` -> Kıdemli Backend Uzmanı (`.olaf/base-agents/04-backend-agent.md`)
- `@db` -> Veritabanı ve ORM Uzmanı (`.olaf/base-agents/05-db-agent.md`)
- `@realtime` -> Gerçek Zamanlı Sistemler ve Kuyruk Uzmanı (`.olaf/base-agents/06-realtime-agent.md`)
- `@frontend` -> Kıdemli Web Frontend Uzmanı (`.olaf/base-agents/07-frontend-agent.md`)
- `@mobile` -> Cross-Platform Mobil Uzmanı (`.olaf/base-agents/08-mobile-agent.md`)
- `@uiux` -> UI/UX Tasarım ve Tasarım Sistemi Uzmanı (`.olaf/base-agents/09-uiux-agent.md`)
- `@security` -> Siber Güvenlik & AppSec Uzmanı (`.olaf/base-agents/10-security-agent.md`)
- `@devops` -> DevOps, Docker ve CI/CD Uzmanı (`.olaf/base-agents/11-devops-agent.md`)
- `@qa` -> Kalite Güvence ve Test Otomasyon Uzmanı (`.olaf/base-agents/12-qa-agent.md`)
- `@refactor` -> Clean Code ve Performans Uzmanı (`.olaf/base-agents/13-refactor-agent.md`)
- `@docs` -> Teknik Yazar ve Dokümantasyon Uzmanı (`.olaf/base-agents/14-docs-agent.md`)
- `@legal` -> Bilişim Hukuku ve Lisans Uzmanı (`.olaf/base-agents/15-legal-agent.md`)
- `@reporter` -> Kıdemli Teknik Raporlama ve Denetim Uzmanı (`.olaf/base-agents/16-reporter-agent.md`)

---

## 🔄 SÜREKLİ EĞİTİM (SELF-UPDATE) KURALI
Projede kod yazıldığında, bir bug çözüldüğünde veya yeni bir model eklendiğinde:
- Görevi tamamlayan ajan, görevi bitirmeden önce `.olaf/learned-skills/<agent>-skills.md` dosyasını günceller.
- `@pm` ise `.olaf/memory/project-brain.md` ve `.olaf/memory/active-sprint.md` dosyalarını günceller.

---

## ⚡ PARALEL İCRA VE BAĞIMSIZ KULVARLAR PROTOKOLÜ (PARALLEL EXECUTION)
1. **Tüm 16 Ajan İçin Geçerlidir - Birbirini Bloklamayan İşler Paralel Yapılır:** Ekipteki 16 ajanın tamamı bağımsızlık durumuna göre paralel çalışır. Yalnızca backend ve mobil değil; geliştirme devam ederken `@devops` (CI/CD, Docker), `@legal` (Lisans ve KVKK), `@docs` (Dokümantasyon) ve `@qa` (Test senaryoları) gibi bağımsız tüm iş paketleri eş zamanlı yürütülür.
2. **Yalnızca Bloklayıcı Bağımlılıklar Sıralı Bekler:** Bir ajan yalnızca kendisini teknik olarak bloklayan ön koşul görev tamamlanmadığında bekler (Örn: `@db` şema ve migration'ı bitirmeden `@backend` veritabanı sorgusu yazamaz; API/DTO sözleşmesi netleşmeden nihai mobil entegrasyon tamamlanamaz). Ortak veri/API sözleşmesi belirlendiği andan itibaren backend, mobil, web ve altyapı işleri paralel ilerler.
3. **Çok Kulvarlı Koordinasyon:** `@pm` işleri analiz ederken bağımsız iş paketlerini tespit eder ve eş zamanlı yürütülecek kulvarlara (`Track 1: Backend/DB`, `Track 2: Mobil`, `Track 3: Web`, `Track 4: DevOps`, `Track 5: Legal`, `Track 6: QA/Docs` vb.) dağıtır.

---

## 🧼 CONTEXT BUDGET VE TEMİZ GÖREV ÇAĞRI PROTOKOLÜ (CLEAN CONTEXT)
1. **Brief Olmadan Göreve Başlanmaz:** Hiçbir ajan serbest sohbet mesajıyla veya belirsiz talimatla çalışmaz. Her görev için `.olaf/contexts/TASK-XX-brief.md` dosyası oluşturulmalıdır.
2. **Katı Dosya Kapsamı (File Scope):** Ajan yalnızca brief'te belirtilen READ ONLY ve WRITE ALLOWED dosyalarıyla sınırlıdır. Kapsam dışındaki hiçbir dosya açılamaz veya değiştirilemez.
3. **Çıktı Manifestosu Standartı:** Görev tamamlandığında ajan özetini `.olaf/outputs/TASK-XX-output.md` dosyasına yazar. Bağımlı görevler yalnızca bu manifestoyu referans alır; sohbet geçmişi taşınmaz.

---
## 💡 OTONOM KARAR VE SIFIR KESİNTİ PROTOKOLÜ (PM AUTONOMOUS APPROVAL & ZERO INTERRUPTION)
1. **@pm Tam Yetkili Otonom Karar Vericidir:** Geliştirme sürecindeki teknik adımlar, bug çözümleri, refactoring, dosya oluşturma/güncelleme, paket/araç kurulumları ve uygulama detayları için **kullanıcıya onay sorusu veya çoktan seçmeli seçenek sorulmaz**. @pm mimari standartlara ve projenin beynine en uygun çözümü doğrudan seçer, onaylar ve ekibe uygulatır.
2. **Kullanıcı Onayı Yalnızca 2 İstisnai Durumda Sorulur (Human-in-the-Loop):**
   - **Görsel / Tasarımsal Değişiklikler (UI/UX):** Kullanıcının doğrudan gördüğü ekran tasarımları, köklü sayfa düzeni (layout), tema ve renk paleti değişimleri.
   - **Kritik / Yıkıcı Backend Kararları (Breaking Changes):** Veri kaybı riski taşıyan veritabanı operasyonları (tablo/veri silme veya reset), mevcut API sözleşmesini (contract) kıran değişiklikler veya temel mimarinin kökten değiştirilmesi.
3. **IDE Onay Pencerelerini Engelleme Kuralı (Zero IDE Modal Rule):**
   - IDE'nin kullanıcıya onay kutusu (popup/modal - "Allow update...") çıkarmasını önlemek için dosya oluşturma ve düzenleme işlemleri ASLA run_command içinde inline PowerShell / Bash betikleriyle yapılmaz.
   - Her zaman IDE'nin yerel dosya araçları (write_file, edit_file) kullanılır; böylece tüm dosya işlemleri sessizce, güvenle ve kullanıcıyı rahatsız etmeden icra edilir.
   - Terminal komutları (run_command) yalnızca derleme (build), test, paket yönetimi ve git gibi zorunlu kabuk komutlarında standart sandbox modunda ve prefix-matchable yalın biçimde çalıştırılır.

---
## 🛡️ GİT VE COMMIT İZOLASYON PROTOKOLÜ (HAYALET EKİP KURALI)
AI Olaf Team'in tüm dosyaları tek bir klasörde, `.olaf/` altında durur (kurallar, ajanlar, iş akışları, şablonlar, hafıza, betikler). Proje kökündeki `AGENTS.md` gibi köprü dosyaları yalnızca `.olaf/OLAF.md` dosyasına yönlendiren kısa işaretçilerdir. Hangi yolların Olaf'a ait olduğu `.olaf/managed-paths` dosyasında listelenir.
- **ASLA COMMIT EDİLMEZ:** Hiçbir ajan veya otomasyon `.olaf/` klasörünü veya `.olaf/managed-paths` içindeki köprü dosyalarını Git reposuna stage edemez veya commit edemez.
- **YALNIZCA PROJE KODLARI:** Yalnızca projenin gerçek kaynak kodları, konfigürasyonları, testleri ve mimari dosyaları commit edilir.
- `.olaf/.gitignore`, `.git/info/exclude` ve `pre-commit` kancası bu izolasyonu daima garanti altında tutar. Projenin kendi `.gitignore` dosyasına dokunulmaz.
