# 🚀 AI OLAF TEAM - Otonom, Projeden Bağımsız ve Kendi Kendini Eğiten (Self-Training) 16 Kişilik Yazılım Takımı

[![License: MIT](https://img.shields.io/badge/Lisans-MIT-blue.svg)](LICENSE)
[![Platform: Cross-Platform](https://img.shields.io/badge/Platform-Linux%20%7C%20macOS%20%7C%20Windows-blue.svg)]()
[![IDE: Antigravity & VS Code](https://img.shields.io/badge/IDE-Antigravity%20%7C%20VS%20Code%20%7C%20Cursor-purple.svg)]()
[![Agents: 16 Experts](https://img.shields.io/badge/Ekip-16%20Uzman%20Ajan-brightgreen.svg)]()

> **"Tek bir terminal komutuyla (`olaf-init`) istediğiniz herhangi bir projeye bağlanan; mimarisini inceleyip kendi kurallarını kendisi yazan ve masaüstü/laptop bilgisayarlarınız arasında GitHub üzerinden kusursuz senkronize olan profesyonel AI yazılım takımı."**

## ⚡ Tek Komutla Kurulum

Projenizin klasöründe tek satır çalıştırın. Komut merkezi repoyu `~/ai-olaf-team` klasörüne indirir (varsa günceller), `olaf-init`, `olaf-update`, `olaf-status` ve `olaf-doctor` komutlarını kurar ve bir git projesinin içindeyseniz Olaf'ı o projeye kurar. Aynı satırı tekrar çalıştırmak her şeyi günceller.

**Linux / macOS / Git Bash:**
```bash
curl -fsSL https://raw.githubusercontent.com/cemserdar/ai-olaf-team/main/install.sh | bash
```

**Windows (PowerShell):**
```powershell
irm https://raw.githubusercontent.com/cemserdar/ai-olaf-team/main/install.ps1 | iex
```

Seçenek vermek isterseniz (profil, IDE köprüleri):
```bash
curl -fsSL https://raw.githubusercontent.com/cemserdar/ai-olaf-team/main/install.sh | bash -s -- --profile web --ide agents,claude
```
```powershell
$env:OLAF_ARGS = "--profile web --ide agents,claude"; irm https://raw.githubusercontent.com/cemserdar/ai-olaf-team/main/install.ps1 | iex
```

Terminalden ilk kez kurarken komut, orkestratör (@pm) ve diğer ajanlar için modeli şimdi seçmek isteyip istemediğinizi sorar (Enter ile geçebilirsiniz). Soru sormadan seçmek için: `bash -s -- --model orchestrator=opus,default=sonnet` (PowerShell'de `$env:OLAF_ARGS` içine aynı seçenek). Ayrıntı: [Model seçimi](#-model-se%C3%A7imi).

Gereken tek şey `git`. Sadece komutları kurup projeye dokunmamak için bash'te `--no-init`, PowerShell'de `$env:OLAF_NO_INIT = "1"` kullanın. Elle kurulum adımları aşağıda, 3. bölümde.

### 🧭 Komut Özeti

| Komut | Ne yapar? | Ayrıntı |
|---|---|---|
| `olaf-init` | Projeye kurar: her şey `.olaf/` içinde, kökte yalnızca `AGENTS.md` | [Tek klasör düzeni](#-projede-ne-olu%C5%9Fur-tek-klas%C3%B6r-kurulumu) |
| `olaf-init --profile web` | Yalnızca gereken ajanları kurar (`full`, `web`, `mobile`, `backend`, `minimal`) | [Profiller](#-profiller-yaln%C4%B1zca-gereken-ajanlar%C4%B1-kurun) |
| `olaf-init --ide agents,claude,skills` | IDE köprüleri: Claude Code alt ajanları ve slash komutları, SKILL.md, Gemini, Copilot... | [`--ide` seçenekleri](#-projede-ne-olu%C5%9Fur-tek-klas%C3%B6r-kurulumu) |
| `olaf-update --pull` | Merkezi repoyu çeker ve projeyi kayıtlı seçimlerle günceller | [Güncelleme](#4-ad%C4%B1m-halihaz%C4%B1rda-olaf-kullanan-projeleri-g%C3%BCncelleme-olaf-update) |
| `olaf-update --add legal` / `--remove realtime` | Ajan ekler veya çıkarır (hafıza silinmez) | [Profiller](#-profiller-yaln%C4%B1zca-gereken-ajanlar%C4%B1-kurun) |
| `olaf-status` | Sürüm, güncelleme var mı, profil, ajanların modelleri, elle değişen dosyalar | [Güncelleme](#4-ad%C4%B1m-halihaz%C4%B1rda-olaf-kullanan-projeleri-g%C3%BCncelleme-olaf-update) |
| `olaf-doctor` / `olaf-doctor --fix` | Kurulumu denetler (eksik dosya, hatalı config, kayıp köprü, git koruması, bozuk komutlar) ve onarır | [Sorun giderme](#-sorun-giderme-olaf-doctor) |
| `olaf-init --stack python,vue` | Teknolojiyi elle seç (varsayılan: projeden otomatik bulur); ajanlara yalnızca bu teknolojilerin kuralları kurulur | [Teknoloji](#-teknoloji-her-dil-ve-frameworkle-%C3%A7al%C4%B1%C5%9F%C4%B1r) |
| `/stack [proje tarifi]` | Yeni projede teknoloji ve mimari önerir, altında mimarinin avantajlarını yazar; onayla kurar | [Teknoloji](#-teknoloji-her-dil-ve-frameworkle-%C3%A7al%C4%B1%C5%9F%C4%B1r) |
| `olaf-init --models` | Model seçici: önce orkestratör (@pm), sonra diğer ajanlar, istersen ajan ajan | [Model seçimi](#-model-se%C3%A7imi) |
| `olaf-init --model orchestrator=opus,default=sonnet,docs=haiku` | Aynı seçim soru sormadan; katman (`small`/`medium`/`large`/`inherit`/`auto`) ya da gerçek model adı | [Model seçimi](#-model-se%C3%A7imi) |
| `.olaf/scripts/olaf-model.sh report` | Hangi model hangi ajanda kaç hata çıkardı; çok hata çıkaran model o ajana verilmez | [Model seçimi](#-model-se%C3%A7imi) |
| `.olaf/custom/<ajan>.md` | Ajana kalıcı ek talimat; güncellemede hiç dokunulmaz | [Güncelleme](#4-ad%C4%B1m-halihaz%C4%B1rda-olaf-kullanan-projeleri-g%C3%BCncelleme-olaf-update) |
| `.olaf/config` → `budget.limit=100000` | Oturum token bütçesi: uyarı, sınırda otomatik devir ve yeni sohbet önerisi | [Token bütçesi](#-15-token-b%C3%BCt%C3%A7esi-g%C3%B6rev-panosu-ortak-bilgi-ve-kullan%C4%B1m-istatisti%C4%9Fi) |
| `.olaf/scripts/olaf-board.sh next --agent qa` | Ortak görev panosu: `claim`, `done`, `handoff`, `block` (paralel ajanlar aynı işi almaz) | [Görev panosu](#-15-token-b%C3%BCt%C3%A7esi-g%C3%B6rev-panosu-ortak-bilgi-ve-kullan%C4%B1m-istatisti%C4%9Fi) |
| `.olaf/scripts/olaf-knowledge.sh search flutter` | Projeler arası ortak bilgi (`~/.olaf/knowledge/`) | [Ortak bilgi](#-15-token-b%C3%BCt%C3%A7esi-g%C3%B6rev-panosu-ortak-bilgi-ve-kullan%C4%B1m-istatisti%C4%9Fi) |
| `/spec yeni <ad> "<amaç>"` | Spec ile geliştirme: gereksinim, tasarım ve görevler ayrı ayrı onaylanır, kod ancak sonra yazılır; bağlam koptuğunda ajan yalnızca kendi görevini okur | [Spec](#-17-spec-%C4%B0le-gel%C4%B0%C5%9Ft%C4%B0rme-spec) |
| `.olaf/scripts/olaf-stats.sh` | Ajan başına gerçek token kullanımı (Claude Code kayıtları) ve görev dağılımı | [İstatistik](#-15-token-b%C3%BCt%C3%A7esi-g%C3%B6rev-panosu-ortak-bilgi-ve-kullan%C4%B1m-istatisti%C4%9Fi) |

---

## 📑 İÇİNDEKİLER
1. [🧠 Mimari Felsefe: Sabit DNA vs. Dinamik Hafıza](#-1-mimari-felsefe-sabit-dna-vs-dinamik-haf%C4%B1za)
2. [👥 16 Kişilik Uzman Kadro](#-2-16-ki%C5%9Filik-uzman-kadro)
3. [💻 İlk Kurulum ve GitHub Senkronizasyonu (Masaüstü & Laptop)](#-3-%C4%B0lk-kurulum-ve-github-senkronizasyonu-masa%C3%BCst%C3%BC--laptop)
4. [⚡ Senaryo 1: Mevcut Bir Projeye Entegrasyon (Brownfield)](#-4-senaryo-1-mevcut-bir-projeye-entegrasyon-brownfield)
5. [🌱 Senaryo 2: Sıfırdan Yeni Proje Başlatma (Greenfield)](#-5-senaryo-2-s%C4%B1f%C4%B1rdan-yeni-proje-ba%C5%9Flatma-greenfield)
6. [🛠️ Günlük İş Akışları ve /Slash Komutları](#-6-g%C3%BCnl%C3%BCk-%C4%B0%C5%9F-ak%C4%B1%C5%9Flar%C4%B1-ve-slash-komutlar%C4%B1)
7. [🏷️ Doğrudan Ajan Çağırma Örnekleri (@etiket)](#-7-do%C4%9Frudan-ajan-%C3%87a%C4%9F%C4%B1rma-%C3%96rnekleri-etiket)
8. [🛡️ Git ve Commit İzolasyonu: Sıfır Kirlilik (Ghost Modu)](#-8-git-ve-commit-izolasyonu-s%C4%B1f%C4%B1r-kirlilik-ghost-modu)
9. [📁 Merkezi Repo Dizin Mimarisi](#-9-merkezi-repo-dizin-mimarisi)
10. [⚡ Çok Kulvarlı Paralel İcra ve DevOps Release Kapısı (/orchestrate-parallel)](#-10-%C3%A7ok-kulvarl%C4%B1-paralel-%C4%B0cra-ve-devops-release-kap%C4%B1s%C4%B1-orchestrate-parallel)
11. [🧹 Temiz Context ve Görev Devir Protokolü (/context-handover)](#-11-temiz-context-ve-g%C3%B6rev-devir-protokol%C3%BC-context-handover)
12. [🧠 Seçici Hafıza ve İsteğe Bağlı Getirme (Selective Memory Retrieval — ADR-11 İla ADR-14)](#-12-se%C3%A7ici-haf%C4%B1za-ve-%C4%B0ste%C4%9Fe-ba%C4%9Fl%C4%B1-getirme-selective-memory-retrieval--adr-11-%C4%B0la-adr-14)
13. [🏛️ Proaktif Mimari İnceleme (/arch-review)](#-13-proaktif-mimari-%C4%B0nceleme-arch-review)
14. [📊 Sektör Standartlarında Raporlama Motoru (/report & @reporter)](#-14-sekt%C3%B6r-standartlar%C4%B1nda-raporlama-motoru-report--reporter)
15. [⏱️ Token Bütçesi, Görev Panosu, Ortak Bilgi ve Kullanım İstatistiği](#-15-token-b%C3%BCt%C3%A7esi-g%C3%B6rev-panosu-ortak-bilgi-ve-kullan%C4%B1m-istatisti%C4%9Fi)
16. [🧪 Ajan Çıktı Kalitesi Testleri](#-16-ajan-%C3%A7%C4%B1kt%C4%B1-kalitesi-testleri)
17. [📐 Spec ile Geliştirme (/spec)](#-17-spec-%C4%B0le-gel%C4%B0%C5%9Ft%C4%B0rme-spec)

---

## 🧠 1. MİMARİ FELSEFE: SABİT DNA VS. DİNAMİK HAFIZA

Geleneksel AI prompt sistemlerinin en büyük sorunu şudur: Her projede aynı genel tavsiyeleri verirler ve projenizin kendine has mimarisini, kütüphanelerini veya özel kurallarını unuturlar.

**AI Olaf Team** bu problemi **İki Kademeli Hafıza Modeli** ile çözer:

```text
┌──────────────────────────────────────────────────────────────┐
│  ~/ai-olaf-team/base-agents/ (SABİT ÇEKİRDEK DNA)            │
│  - 16 Ajanın evrensel mesleki uzmanlığı, temiz kod ilkeleri  │
│  - GitHub ile Masaüstü ve Laptop arasında senkronize olur    │
└──────────────────────────────┬───────────────────────────────┘
                               │ olaf-init ile projeye bağlanır
                               ▼
┌──────────────────────────────────────────────────────────────┐
│  <projeniz>/.olaf/ (DİNAMİK ÖĞRENİLMİŞ HAFIZA)               │
│  ├── memory/project-brain.md (Projenin mimari beyni)         │
│  └── learned-skills/<agent>-skills.md (Her ajanın o          │
│      projede kendi eliyle yazdığı kurallar ve modeller)       │
└──────────────────────────────────────────────────────────────┘
```

1. **Sabit Çekirdek DNA (`base-agents/`):** Ajanların genel mühendislik bilgisi, SOLID kuralları, güvenlik hassasiyetleri ve mesleki refleksleridir. Projeden bağımsız olarak `~/ai-olaf-team/` altında yaşar.
2. **Projeye Özel Dinamik Hafıza (`.olaf/learned-skills/`):** Takım bir projeye girdiğinde, o projenin kaynak kodlarını okur. Örneğin `@backend` ajanı projede Entity Framework Core kullanıldığını, servislerin `ServiceResult<T>` döndürdüğünü ve Dapper'ın yasak olduğunu anlar ve bunu bizzat kendi `backend-skills.md` dosyasına yazar.
3. **Temiz Context ve Görev Devir Protokolü (`.olaf/contexts/` & `.olaf/outputs/`):** Ajanlar geçmiş sohbet kirliliğini belleğe yüklemez. Her görev için `@pm` izole bir Context Brief üretir; ajan yalnızca izin verilen dosya kapsamı (`File Scope`) içinde çalışır ve çıktısını standart manifesto dosyasına yazar. Bağımlı görevler yalnızca bu manifestoyu referans alır.

---

## 👥 2. 16 KİŞİLİK UZMAN KADRO

| No | Etiket | Rol | Uzmanlık ve Sorumluluk Alanı |
| :---: | :--- | :--- | :--- |
| **01** | `@pm` | Proje Yöneticisi & Orkestra Şefi | İşi atomik görevlere böler, sprint tahtasını yönetir, ajanları koordine eder. |
| **02** | `@architect` | Baş Yazılım Mimarı | Clean Architecture, Vertical Slice, DDD, CQRS, katman sınırları ve desenler. |
| **03** | `@ba` | İş Analisti & Product Owner | İş kuralları, kullanıcı hikayeleri, kabul kriterleri (Gherkin) ve uç durumlar. |
| **04** | `@backend` | Kıdemli Backend Uzmanı | Seçilen dil ve framework (Node, Python, Java, .NET, Go, PHP, Ruby, Rust...), API tasarımı, SOLID. |
| **05** | `@db` | Veritabanı ve ORM Uzmanı | PostgreSQL, MySQL, SQL Server, MongoDB; projenin ORM'i, migration, indeksleme ve N+1 çözümleri. |
| **06** | `@realtime` | Gerçek Zamanlı Sistemler Uzmanı | WebSocket/SSE kanalları, kuyruklar (RabbitMQ, Kafka, Redis), worker ve zamanlanmış işler. |
| **07** | `@frontend` | Kıdemli Web Frontend Uzmanı | React, Angular, Vue, Svelte; TypeScript, durum yönetimi, erişilebilir ve hızlı arayüz. |
| **08** | `@mobile` | Cross-Platform Mobil Uzmanı | Flutter, React Native/Expo, yerel Android ve iOS; offline-first, derleme ve dağıtım. |
| **09** | `@uiux` | UI/UX Tasarım ve Ergonomi | Minimalist tasarım, HSL renk paletleri, dark mode, skeleton screens, WCAG. |
| **10** | `@security` | Siber Güvenlik & AppSec Uzmanı | OWASP Top 10, JWT, RBAC, SQLi, XSS, CORS, rate limiting ve gizli anahtar denetimi. |
| **11** | `@devops` | DevOps, Linux ve CI/CD | Linux, multi-stage Dockerfile, Docker Compose, GitHub Actions, Nginx. |
| **12** | `@qa` | Kalite Güvence ve Test Uzmanı | Projenin test aracıyla birim, entegrasyon (Testcontainers) ve E2E testleri, edge-case. |
| **13** | `@refactor` | Clean Code ve Performans | Kod kokuları, DRY/KISS/YAGNI, bellek sızıntıları, Guard Clauses, CPU optimizasyonu. |
| **14** | `@docs` | Teknik Yazar & Dokümantasyon | README, Swagger/OpenAPI, Mermaid.js akış diyagramları, ADR kayıtları, Changelog. |
| **15** | `@legal` | Bilişim Hukuku ve Lisans | KVKK/GDPR kişisel veri gizliliği, veri anonimleştirme, bağımlılık lisans denetimi. |
| **16** | `@reporter` | Kıdemli Teknik Raporlama Uzmanı | ISO/IEC 25010, IEEE 829, DORA ve OWASP uyumlu operasyonel & yönetsel denetim raporları. |

---

## 💻 3. İLK KURULUM VE GITHUB SENKRONİZASYONU (MASAÜSTÜ & LAPTOP)

> Kısa yol: her bilgisayarda yukarıdaki [tek komutla kurulum](#-tek-komutla-kurulum) satırını çalıştırmanız yeterli. Bu bölüm adımları elle yapmak veya kendi fork'unuzu kullanmak isteyenler içindir.

Takımınızı bir kere kurduktan sonra hem masaüstü hem laptop bilgisayarınızda aynı güncel versiyonu kullanabilirsiniz.

### 1. Adım: Ana Bilgisayarınızda (Örn: Masaüstü) Repoyu Hazırlayın ve GitHub'a Yükleyin
```bash
# Merkezi repo dizinine geçin
cd ~/ai-olaf-team

# Git reposunu başlatın
git init
git add .
git commit -m "feat: AI Olaf Team 16 kişilik otonom takım ilk kurulumu"

# GitHub üzerinde özel (private) bir repo oluşturun ve bağlayın
git branch -M main
git remote add origin git@github.com:KULLANICI_ADINIZ/ai-olaf-team.git
git push -u origin main
```

### 2. Adım: Global Komut Kurulumunu Yapın (`olaf-init`)

Sisteminizin türüne göre ilgili kurulum betiğini bir defa çalıştırın:

#### 🐧 Linux & 🍎 macOS (Bash / Zsh):
Bu komut `~/.local/bin`, `~/.bashrc`, `~/.zshrc` ve macOS `~/.zprofile` dosyalarınıza `olaf-init` komutunu ve PATH ayarlarını ekler:
```bash
bash ~/ai-olaf-team/scripts/install-global-alias.sh

# Terminalinizi yenileyin
source ~/.bashrc   # veya zsh kullanıyorsanız: source ~/.zshrc
```

#### 🪟 Windows (PowerShell, CMD veya Git Bash):
Windows kullanıcıları için **tek tıkla kurulum** veya terminal komutları hazırlanmıştır:

**1. Yöntem (En Kolay - Tek Tık):**
Repo klasöründeki `install-windows.bat` dosyasına çift tıklayın! Betik çalıştırma izinlerini (ExecutionPolicy) otomatik yapılandırır, PATH ve çalıştırıcıları hazırlar.

**2. Yöntem (PowerShell):**
```powershell
cd ai-olaf-team
powershell -ExecutionPolicy Bypass -File scripts\install-global-alias.ps1
```

**3. Yöntem (CMD):**
```cmd
cd ai-olaf-team
install-windows.bat
```

> **💡 Not:** Kurulum tamamlandıktan sonra terminalinizi (PowerShell, CMD, Git Bash veya VS Code) bir kez kapatıp yeniden açın. Artık herhangi bir proje klasöründe doğrudan `olaf-init` yazabilirsiniz!
*(CMD ve Batch için `olaf-init.cmd` / `.bat`, Git Bash için `olaf-init` kabuk betiği otomatik olarak PATH'e eklenmiştir.)*

### 3. Adım: İkinci Bilgisayarınızda (Örn: Laptop) Repoyu Klonlayın
```bash
# Linux / macOS:
cd ~
git clone git@github.com:KULLANICI_ADINIZ/ai-olaf-team.git
cd ~/ai-olaf-team && bash scripts/install-global-alias.sh

# Windows (PowerShell / CMD):
cd $HOME
git clone git@github.com:KULLANICI_ADINIZ/ai-olaf-team.git
cd ai-olaf-team && .\install-windows.bat
```

### 4. Adım: Halihazırda Olaf Kullanan Projeleri Güncelleme (`olaf-update`)

Merkezi repoda (`ai-olaf-team`) bir ajanın DNA'sına yeni bir yetenek eklediğinizde (örneğin `@security` 20 Tehditli LLM Guardrail Çerçevesi), yeni slash komutları eklediğinizde veya kural dosyalarını güncellediğinizde:

```bash
cd ~/Projelerim/eticaret-backend
olaf-status          # kurulu sürüm, güncelleme var mı, profil, ajanların modelleri, elle değişen dosyalar
olaf-status --fetch  # merkezi reponun GitHub'daki son hâliyle de karşılaştır
olaf-update --pull   # merkezi repoyu çek (git pull --ff-only) ve projeyi güncelle
olaf-update          # yalnızca projeyi merkezi repodaki mevcut sürüme eşitle
```

Merkezi reponun sürümü `VERSION` dosyasındadır; her projeye kurulan sürüm `.olaf/version` dosyasına yazılır. Her sürümde neyin değiştiği [CHANGELOG.md](CHANGELOG.md) dosyasında ve [GitHub Releases](https://github.com/cemserdar/ai-olaf-team/releases) sayfasında (`vX.Y.Z` etiketleriyle) yazar; belirli bir sürüme sabitlemek için merkezi repoda `git checkout v2.4.0` kullanabilirsiniz. `olaf-update`, `.olaf/config` içindeki seçimlerinizi (IDE köprüleri, profil, ajanlar, model seçimleri) aynen kullanır.

**🛡️ Akıllı ve Güvenli Güncelleme Garantisi:**
- ✅ **Yenilenenler:** `.olaf/OLAF.md` (ana protokol), `.olaf/base-agents/` (Ajan çekirdek DNA'ları), `.olaf/workflows/` (Tüm slash iş akışları) ve seçtiğiniz IDE köprüleri son sürüme yükseltilir.
- 🧹 **Eski sürümden geçiş:** Eski sürümün proje köküne dağıttığı `GEMINI.md`, `.cursorrules`, `.clinerules`, `.idx/`, `.gemini/`, `.github/copilot-instructions.md`, `.agent/workflows/` kopyaları ve projenin `.gitignore` dosyasına eklenen Olaf bloğu otomatik temizlenir. Yalnızca Olaf'ın oluşturduğu dosyalar silinir; sizin kendi dosyalarınıza dokunulmaz.
- 💾 **Elle yaptığınız değişiklikler kaybolmaz:** Kurulumda her Olaf dosyasının özeti `.olaf/manifest.sha256` dosyasına yazılır. Bir ajan DNA'sını veya iş akışını elle değiştirdiyseniz `olaf-update` onu üzerine yazmadan önce `.olaf/custom/backup/<tarih>/` altına yedekler ve sizi uyarır. Kalıcı ekler için ajan dosyasını değil `.olaf/custom/<ajan>.md` dosyasını kullanın (ör. `.olaf/custom/backend.md`); ajan çağrılınca bu dosya da okunur ve güncelleme ona hiç dokunmaz.
- 🔒 **Kesinlikle Korunanlar:** Projenizin o ana kadar edindiği özel dinamik hafıza (`.olaf/learned-skills/`), aktif sprint panonuz (`.olaf/memory/active-sprint.md`) ve projenizin mimari beyni (`.olaf/memory/project-brain.md`) **asla ezilmez, silinmez veya sıfırlanmaz.** Projenizin geçmiş tecrübesi korunurken ekibin mesleki bilgisi güncellenir!

### 🩺 Sorun Giderme (`olaf-doctor`)

Bir şey ters gidiyorsa (komut bulunamıyor, ajan dosyası silinmiş, `.olaf/config` elle bozulmuş, `AGENTS.md` kaybolmuş) önce doktoru çalıştırın:

```bash
olaf-doctor          # yalnızca denetler, hiçbir dosyayı değiştirmez
olaf-doctor --fix    # onarılabilenleri onarır ve sonucu yeniden denetler
```

Her satır `[ OK  ]`, `[UYARI]` veya `[HATA ]` ile başlar. Hata yoksa çıkış kodu 0, varsa 1'dir; betiklerde ve CI'da da kullanılabilir.

| Denetim | `--fix` ne yapar? |
|---|---|
| Merkezi repo, `AI_OLAF_TEAM_DIR`, git, jq | Bilgi verir (elle kurulur) |
| `~/.local/bin` komutları eksik veya taşınmış bir repoyu gösteriyor | Komutları yeniden kurar |
| `.olaf/config`: bilinmeyen ide/profil/ajan, bilinmeyen ajan için `model.*`, geçersiz `stack.mode`, `budget.limit`, `budget.warn`, tekrarlanan anahtar | Eskisini `.olaf/custom/backup/<tarih>-doctor/config` olarak yedekler, hatalı satırları ayıklar |
| `.olaf/config` tamamen silinmiş | Kurulu ajanlardan ve köprülerden yeniden oluşturur |
| Build çıktısına (Docker imajı) girebilecek Olaf dosyası, eksik Olaf dosyası, hafıza dosyası, IDE köprüsü, `.git/info/exclude` bloğu, pre-commit kancası, bütçe kancası | Kayıtlı seçimlerle `olaf-init` çalıştırır (hafıza ve `.olaf/custom` korunur) |
| Git takibine girmiş `.olaf` dosyaları | Takipten çıkarır (ardından commit edin) |
| Yarım kalmış görev panosu kilidi, `*.olaf-tmp` dosyaları | Siler |
| Elle değiştirilmiş Olaf dosyaları, sürüm farkı | Bilgi verir (`olaf-update` yedekleyip yeniler) |
| `.claude/settings.local.json` geçersiz JSON | Bilgi verir; kendi dosyanıza dokunmaz |

### 📦 Projede Ne Oluşur? (Tek Klasör Kurulumu)

`olaf-init` her şeyi tek bir klasöre, `.olaf/` altına kurar. Proje kökünde varsayılan olarak yalnızca küçük bir `AGENTS.md` yönlendirmesi oluşur (6 satır; "kurallar `.olaf/OLAF.md` içinde" der). Antigravity, Cursor, GitHub Copilot, Cline ve Codex bu dosyayı otomatik okur.

```text
proje/
├── AGENTS.md            # 6 satırlık yönlendirme (varsayılan tek kök dosya)
└── .olaf/               # AI Olaf Team'in TAMAMI
    ├── OLAF.md          # Ana orkestrasyon protokolü (tek kaynak)
    ├── base-agents/     # 16 ajanın DNA'sı
    ├── learned-skills/  # Projeye özel öğrenilmiş hafıza (güncellemede korunur)
    ├── memory/          # project-brain.md, active-sprint.md (güncellemede korunur)
    ├── workflows/       # /pm, /olaf-train, /report ... iş akışları
    ├── templates/  contexts/  outputs/  scripts/
    ├── agents.tsv       # Kurulu ajanlar ve etkin modelleri
    ├── stack/           # Ajan başına teknoloji kuralları (ör. stack/backend.md); yalnızca projedeki teknolojiler
    ├── custom/          # Kalıcı ajan ekleriniz + güncelleme yedekleri (güncellemede korunur)
    ├── config           # IDE köprüleri, profil, ajanlar, model.<ajan> ayarları (olaf-update aynısını kullanır)
    ├── version          # Kurulu Olaf sürümü
    ├── manifest.sha256  # Olaf dosyalarının özeti (elle değişiklikleri yakalamak için)
    ├── managed-paths    # Olaf'ın proje kökünde oluşturduğu dosyaların listesi
    └── .gitignore       # "*" — klasör kendini git'ten gizler
```

Ek IDE köprüleri isteğe bağlıdır ve `--ide` ile seçilir (Windows'ta `-Ide` de olur):

| `--ide` değeri | Oluşan dosya | Ne işe yarar? |
|---|---|---|
| `agents` (varsayılan) | `AGENTS.md` | Antigravity, Cursor, Copilot, Cline, Codex okur |
| `antigravity` | `.agents/workflows/*.md` | Antigravity'de `/pm`, `/olaf-train` gibi komutların menüde görünmesi (her biri `.olaf/workflows/` dosyasına yönlendiren 6 satırlık dosya) |
| `claude` | `CLAUDE.md`, `.claude/agents/olaf-*.md`, `.claude/skills/<komut>/SKILL.md` | Claude Code: her ajan kendi modeliyle gerçek bir alt ajan olur (`olaf-docs` → haiku, `olaf-architect` → opus), `/pm` gibi komutlar yerel slash komutu olur; orkestratör modeli seçildiyse `/pm` o modelle çalışır |
| `skills` | `.agents/skills/<komut>/SKILL.md` | Agent Skills standardını okuyan araçlar (Codex vb.): `/pm`, `/olaf-train` gibi komutlar ihtiyaç anında yüklenir |
| `gemini` | `GEMINI.md`, `.gemini/agents/olaf-*.md` | Gemini CLI / Gemini Code Assist; Gemini CLI'de her ajan kendi modeliyle bir alt ajan olur (`@olaf-docs` gibi) |
| `copilot` | `.github/copilot-instructions.md`, `.github/agents/olaf-*.agent.md` | VS Code ve Copilot CLI: her ajan kendi modeliyle bir özel ajan olur |
| `cursor` | `AGENTS.md`, `.cursor/agents/olaf-*.md` | Cursor: her ajan kendi modeliyle bir alt ajan olur |
| `codex` | `AGENTS.md`, `.codex/agents/olaf-*.toml` | Codex: her ajan kendi modeliyle bir alt ajan olur (komutlar için `skills` ekleyin) |
| `vscode` | `.vscode/tasks.json` | VS Code'da "Olaf Team: Projeyi Tara ve Güncelle" görevi |
| `all` / `none` | hepsi / hiçbiri | `none` ile proje kökünde hiçbir dosya oluşmaz |

> **Projede zaten `CLAUDE.md` varsa:** Claude Code bu durumda `AGENTS.md`'yi okumaz. `--ide claude` seçilmediyse `olaf-init` Olaf yönlendirmesini git'e girmeyen `CLAUDE.local.md` dosyasına da yazar; izlenen `CLAUDE.md` dosyanıza dokunulmaz. `olaf-doctor` bu durumu denetler ve onarır.

```bash
olaf-init                              # yalnızca .olaf/ + AGENTS.md
olaf-init --ide agents,antigravity     # Antigravity slash komutlarıyla birlikte
olaf-init --ide none                   # proje köküne hiç dokunma
olaf-init --ide agents,claude          # Claude Code alt ajanları ve slash komutlarıyla birlikte
```

Yerel formattaki dosyalar (`.claude/`, `.gemini/agents/`, `.cursor/agents/`, `.github/agents/`, `.codex/agents/`, `.agents/skills/`) yalnızca birkaç satırlık yönlendirmelerdir; asıl içerik `.olaf/` içinde kalır, git dışında tutulur ve `--ide` seçiminden çıkarıldığında silinir. Kendi yazdığınız skill ve alt ajan dosyalarına dokunulmaz. Not: Claude Code alt ajan açıklamalarını her oturumda bağlama ekler; 16 ajanla bu yaklaşık 800 token eder, profil kullanırsanız daha az.

### 🎯 Profiller: Yalnızca Gereken Ajanları Kurun

16 ajanın hepsi her projede gerekmez. Profil seçince yalnızca o ajanlar kurulur; `/olaf-train`, `/review-all` gibi iş akışları da yalnızca kurulu ajanları işler, böylece hem dosya hem token tasarrufu olur. `@pm` her profilde vardır.

| Profil | Ajanlar |
|---|---|
| `full` (varsayılan) | 16 ajanın tamamı |
| `web` | pm, architect, ba, backend, db, frontend, uiux, security, devops, qa, refactor, docs |
| `mobile` | pm, architect, ba, backend, db, mobile, uiux, security, qa, refactor, docs |
| `backend` | pm, architect, ba, backend, db, realtime, security, devops, qa, refactor, docs |
| `game` | pm, architect, ba, backend, frontend, uiux, qa, refactor, devops, docs (oyun motoru bulununca önerilir) |
| `minimal` | pm, architect, backend, qa, docs |

```bash
olaf-init --profile web                # web projesi
olaf-init --agents pm,backend,db,qa    # ajanları tek tek seç
olaf-update --add legal                # sonradan ajan ekle
olaf-update --remove realtime          # ajan çıkar (öğrenilmiş hafızası silinmez, geri eklenince kaldığı yerden devam eder)
```

Mevcut bir projeye `olaf-init` çalıştırdığınızda betik tespit ettiği teknolojiye göre bir profil önerir. Profiller `core/profiles.conf` dosyasında tanımlıdır.

### 🧩 Teknoloji: Her Dil ve Framework'le Çalışır

Ajanların ana dosyaları (DNA) hiçbir teknolojiye bağlı değildir: SOLID, N+1, test disiplini, güvenlik gibi her dilde geçerli kurallar içerir. Dile ve framework'e özel kurallar `stacks/` altındaki küçük paketlerdedir ve projeye **yalnızca kullanılan teknolojinin, yalnızca ilgili ajana ait bölümü** kopyalanır. Örneğin Python + Vue projesinde `@backend` yalnızca Python kurallarını, `@frontend` yalnızca Vue kurallarını okur; .NET veya React satırları hiç yüklenmez (tek paketli bir ajan dosyası 1 KB'nin altındadır).

| Alan | Paketler (`--stack` kimliği) |
| :--- | :--- |
| Backend | `dotnet`, `java` (Spring), `node` (Express/NestJS/Fastify), `python` (FastAPI/Django/Flask), `go`, `php` (Laravel/Symfony), `ruby` (Rails), `rust` |
| Web | `react` (Next.js), `angular`, `vue` (Nuxt), `svelte` (SvelteKit) |
| Mobil | `flutter`, `react-native` (Expo), `android` (Kotlin/Compose), `ios` (Swift/SwiftUI) |
| Oyun | `godot` (GDScript/C#), `unity` (C#), `unreal` (C++/Blueprint); `project.godot`, `ProjectSettings/ProjectVersion.txt`, `*.uproject` ile otomatik bulunur |

```bash
olaf-init                         # teknolojiyi projeden otomatik bulur (package.json, pom.xml, go.mod, pubspec.yaml...; alt klasörler dahil)
olaf-init --stack python,vue      # kendin seç (Django, Next.js, Spring, Laravel gibi adlar da kabul edilir)
olaf-init --stack elixir          # paketi olmayan teknoloji de olur: ajanlar genel kurallarla çalışır
olaf-init --stack auto            # yeniden otomatik tespite dön
olaf-status                       # kurulu teknolojileri gösterir
```

**Yeni projede öneri (`/stack`):** Boş bir projede sohbete `/stack` ve projeyi bir cümleyle yazın (ya da doğrudan `/pm` ile başlayın, teknoloji seçilmemişse `/pm` önce bu adımı çalıştırır). `@architect` şunları yazar: önerilen teknolojiler tablosu, önerilen mimari ve **altında o mimarinin kısa avantaj listesi**, bir alternatif. Onaylarsanız paketler kurulur; başka bir teknoloji isterseniz adını yazmanız yeterli, ekip onunla çalışır. Öneri kuralları `core/rules/stack-advisor.md` dosyasındadır.

```text
## Önerilen teknolojiler
| Katman      | Teknoloji                     | Neden                                  |
| Backend     | Node.js (Fastify, TypeScript) | Ön yüzle tek dil, hızlı geliştirme     |
| Veritabanı  | PostgreSQL (Prisma)           | İlişkisel veri, güçlü migration aracı  |
| Web arayüz  | React (Next.js)               | SEO ve hızlı ilk yükleme               |

## Önerilen mimari: Modüler monolit
Avantajları:
- Tek dağıtım, kolay hata ayıklama
- Modül sınırları sayesinde ileride servise bölünebilir
- Düşük altyapı maliyeti

Onaylarsan kurulum: olaf-init --stack node,react
```

### 🧠 Model Seçimi

Orkestratör (`@pm`, `/pm`) ile diğer ajanlar için ayrı model seçebilir, isterseniz her ajanı tek tek ayarlayabilirsiniz. Seçimler `.olaf/config` dosyasına yazılır; `olaf-update` ve sonraki `olaf-init` çalıştırmaları aynısını kullanır.

**Etkileşimli seçici:**
```bash
olaf-init --models
```
Önce orkestratörün modelini, sonra diğer tüm ajanların modelini sorar, en sonda "Ajanları tek tek ayarlamak ister misiniz?" der. Her soruda `1` large, `2` medium, `3` small, `4` inherit (IDE'de seçili ana model) seçebilir ya da doğrudan bir model adı yazabilirsiniz (`claude-opus-5-5`, `sonnet`, `gemini-3-pro-preview` gibi). Enter mevcut ayarı korur.

**Soru sormadan (betik, CI veya tek komutlu kurulum için):**
```bash
olaf-init --model orchestrator=opus,default=sonnet,docs=haiku
olaf-init --model default=            # boş değer ayarı siler (ajanlar önerilen katmana döner)
```

**`.olaf/config` içinde karşılığı:**
```text
model.orchestrator=claude-opus-5-5   # @pm ve /pm (pm=... yazmak da aynıdır)
model.default=sonnet                 # diğer tüm ajanlar
model.docs=small                     # yalnızca @docs (default'u ezer)
model.architect=inherit              # ana sohbetin modelini kullan
model.backend=auto                   # otomatik seçim (default'u ezer)
```

Öncelik sırası: `@pm` için `model.pm` > `model.orchestrator` > önerilen katman; diğer ajanlar için `model.<ajan>` > `model.default` > önerilen katman. Önerilen katmanlar `core/agents.tsv` dosyasındadır: `@pm`, `@architect`, `@security` → **large**; `@docs`, `@legal`, `@reporter` → **small**; diğerleri → **medium**.

**Otomatik seçim ve hata geçmişi (`olaf-model`):** Model seçmediğiniz ajanlarda Olaf her göreve modeli kendisi seçer. `@pm` göreve başlamadan işin zorluğunu verir (`easy` bir alt katman, `hard` bir üst katman), review'dan sonra da bulguları işi yapan modele yazar:
```bash
.olaf/scripts/olaf-model.sh pick TASK-07 --agent backend --level normal   # → sonnet | TASK-07 @backend | medium katmanı
.olaf/scripts/olaf-model.sh review TASK-07 --high 1 --medium 2            # bulguları sonnet'e yazar
.olaf/scripts/olaf-model.sh report                                        # model ve ajan başına hata tablosu
```
- Yüksek bulgu 3, orta bulgu 1 puandır. Bir model son 60 günde aynı ajanın en az 3 işinde iş başına ortalama 3 puana ulaşırsa o ajana verilmez, bir üst katman seçilir. Kayıtlar 60 günü geçince model yeniden denenir.
- Karar ajan başınadır: `sonnet` `@backend` için elenirken `@qa` için kullanılmaya devam edebilir. Aynı ailenin sürümleri (`sonnet`, `claude-sonnet-5-6`) birlikte sayılır.
- Large katmanlı ajanlar (`@pm`, `@architect`, `@security`) kolay işte de düşürülmez.
- Elle seçtiğiniz model değiştirilmez; geçmişi kötüyse `pick` "kullanma" diye uyarır.
- Kayıt `.olaf/memory/model-log.tsv` dosyasındadır; silerseniz geçmiş sıfırlanır.
- Gemini CLI, Cursor, Copilot ve Codex'te `pick` seçtiği modeli `olaf-<ajan>` dosyasına yazar; alt ajan o modelle başlar. Birden çok araç kuruluysa `@pm` çalıştığı aracı `--ide` ile belirtir.
- Alt ajana model verilemeyen araçlarda (Antigravity, Cline) model kendiliğinden değişmez. `review` komutuna `--model <ad>` yazılırsa hata tablosu orada da tutulur.

**Hangi araçta nasıl uygulanır?**

| Araç | Nereye yazılır | Katman karşılığı (`core/models.conf`) |
|---|---|---|
| Claude Code (`--ide claude`) | Alt ajanların `model:` alanı; `/pm` ve `/orchestrate-parallel` komutlarının `model:` alanı (varsayılan opus; oturumun modeli için `orchestrator=inherit`) | small → haiku, medium → sonnet, large → opus |
| Gemini CLI (`--ide gemini`) | `.gemini/agents/olaf-*.md` alt ajanlarının `model:` alanı | small → flash-lite, medium → flash, large → pro |
| Cursor (`--ide cursor`) | `.cursor/agents/olaf-*.md` alt ajanlarının `model:` alanı | small → composer-2.5, medium → grok-4.7, large → claude-opus-5-6 |
| Copilot, VS Code ve Copilot CLI (`--ide copilot`) | `.github/agents/olaf-*.agent.md` özel ajanlarının `model:` alanı | small → claude-haiku-5.5, medium → claude-sonnet-5.5, large → claude-opus-5.5 |
| Codex (`--ide codex`) | `.codex/agents/olaf-*.toml` alt ajanlarının `model` alanı | small → gpt-6-luna, medium → gpt-6.2-sol, large → gpt-6.3-astra |
| Antigravity, Cline... | Ajan başına model yok; `@pm` görev dağıtırken `.olaf/agents.tsv` dosyasındaki modeli dikkate alır | — |

Planınızda olmayan bir model varsa katmanın karşılığını `.olaf/config` içinde değiştirin, `olaf-update` korur:
```text
tier.cursor.large=grok-4.7
tier.codex.large=gpt-6.2-sol
```

**Araçların kendi sınırları:**
- Claude Code dışındaki araçlarda `/pm` ana sohbette, sizin seçtiğiniz modelle çalışır. Orkestratörün yüksek modelle çalışması için sohbetin modelini büyük seçin.
- VS Code'da Copilot, alt ajana ana sohbetin maliyet sınıfından pahalı model vermez.
- Cursor, planda olmayan ya da yöneticinin kapattığı modelin yerine uyumlu başka bir model kullanır. Kişisel Anthropic API anahtarıyla çalışan sohbette alt ajanlar ana modelde kalır.

Katman yerine gerçek bir model adı yazarsanız o ad aynen kullanılır. Ad başka bir model ailesine aitse (ör. Claude Code için `gemini-*`, Gemini CLI için `sonnet`), o araçta ajan ana modelle çalışır ve kurulum bir kez uyarır. Katmanlar her araçta çalıştığı için birden fazla araç kullanıyorsanız katman yazmak en güvenlisidir.

Projede zaten kendi `AGENTS.md` (veya `CLAUDE.md`, `GEMINI.md`) dosyanız varsa üzerine yazılmaz: Olaf yönlendirmesi işaretli bir blok olarak dosyanın sonuna eklenir ve köprü kaldırıldığında yalnızca bu blok silinir.

---

## ⚡ 4. SENARYO 1: MEVCUT BİR PROJEYE ENTEGRASYON (BROWNFIELD)

Halihazırda yazılmış kodları olan bir projeye (C#, TypeScript, Java, Python vb.) ekibi dahil etme adımları:

```text
[Mevcut Proje Klasörü] -> olaf-init -> [.olaf Kurulur + Röntgen Çekilir]
           -> IDE'yi Aç -> /olaf-train -> [Ajanlar Eğitilir & Hazır!]
```

### 1. Adım: Proje Klasöründe `olaf-init` Çalıştırın
```bash
cd ~/Projelerim/eticaret-backend
olaf-init
```
**Neler Olur?**
- Betik kaynak kodları otomatik tespit eder ve projeyi **BROWNFIELD** olarak işaretler.
- `package.json`, `*.csproj`, `pom.xml`, `Dockerfile` gibi dosyaları tarar ve ilk röntgeni `.olaf/memory/project-brain.md` dosyasına yazar.
- Eğitimin zorunlu olduğunu belirten `.olaf/memory/TRAINING_REQUIRED.flag` bayrağını diker.
- Tüm kuralları, ajanları ve iş akışlarını `.olaf/` klasörüne kurar; proje kökünde yalnızca kısa bir `AGENTS.md` yönlendirmesi oluşturur (diğer IDE köprüleri `--ide` ile isteğe bağlı).

### 2. Adım: IDE'de /olaf-train Komutunu Çalıştırın
Antigravity IDE veya VS Code sohbet kutusunu açın ve şunu yazın:
```text
/olaf-train
```
**Ajanlar Ne Yapar?**
- Gerçek kod dosyalarını (`Program.cs`, `DbContext`, `Controllers`, `Services`, `App.tsx` vb.) baştan aşağı okurlar.
- Kurulu ajanların her biri kendi `.olaf/learned-skills/<agent>-skills.md` dosyasını açar ve projenin kurallarını ajanın kendi ağzından yazar.
- Eğitim tamamlandığında `TRAINING_REQUIRED.flag` otomatik silinir ve takım göreve hazır hale gelir!

---

## 🌱 5. SENARYO 2: SIFIRDAN YENİ PROJE BAŞLATMA (GREENFIELD)

Tamamen boş bir dizinde sıfırdan kurumsal mimarili bir proje başlatma adımları:

### 1. Adım: Boş Klasör Oluşturup `olaf-init` Çalıştırın
```bash
mkdir ~/Projelerim/yeni-finans-uygulamasi
cd ~/Projelerim/yeni-finans-uygulamasi
olaf-init
```
**Neler Olur?**
- Betik kod olmadığını anlar ve projeyi **GREENFIELD** olarak işaretler.
- Kurulu ajanların temel şablonları hazırlanır, bayrak dosyası konmaz.

### 2. Adım: Teknolojiyi Seçin veya Önerisini Alın
Teknolojiyi siz belirleyebilir ya da ekipten öneri isteyebilirsiniz:
```text
/stack Küçük işletmeler için çok kiracılı (multi-tenant) bir fatura takip sistemi; web ve mobil olacak.
```
`@architect` önerilen teknolojileri, önerilen mimariyi ve altında mimarinin avantajlarını yazar. Onaylayınca yalnızca seçilen teknolojilerin kuralları kurulur. Teknolojiyi kendiniz seçmek isterseniz bu adımı atlayıp 3. adımda yazmanız yeterli (örn. "Go ve Vue ile").

### 3. Adım: IDE'de @pm ile Projeyi Tarif Edin
Antigravity veya VS Code sohbetinde şunu yazın:
```text
/pm Çok kiracılı (multi-tenant) bir fatura takip sistemi kurmak istiyorum. İlk sürümde fatura oluşturma, listeleme ve PDF çıktısı olsun.
```
**Orkestrasyon ve Paralel İcra Nasıl İşler?**
1. `@pm` görevi alır ve `.olaf/memory/active-sprint.md` tahtasına iş paketlerini yazar.
2. `@ba` iş kurallarını, `@architect` ise ortak veri modelleri ve API/DTO sözleşmesini netleştirir.
3. **⚡ Paralel Kulvarlar (Birbirini Bloklamayan İşler Eş Zamanlı Yürütülür):**
   - **Kulvar A (Backend & DB):** `@db` migration ve entity'leri hazırlar, `@backend` servis ve endpoint kodlarını yazar.
   - **Kulvar B (Mobil & Frontend):** `@mobile` ve `@frontend` UI bileşenlerini, state yönetimini ve istemci katmanını backend'i beklemeden eş zamanlı inşa eder.
4. **Konsolidasyon:** Ortak uçlar bağlandıktan sonra `@security` güvenlik taramasını, `@qa` testlerini, `@refactor` temizliğini yapar ve `@pm` sprinti kapatır.
5. Kod yazıldıkça her ajan kendi `learned-skills` dosyasını adım adım doldurur.

---

## 🛠️ 6. GÜNLÜK İŞ AKIŞLARI VE /SLASH KOMUTLARI

Antigravity IDE ve VS Code içinde doğrudan kullanabileceğiniz hazır slash komutları:

| Komut | Açıklama | Hangi Ajanlar Devreye Girer? |
| :--- | :--- | :--- |
| **`/olaf-train`** | Projeyi derinlemesine tarar, mimari beyni (`project-brain.md`) doldurur ve kurulu ajanları eğitir. | Kurulu Ajanlar (en fazla 16) |
| **`/stack [proje]`** | Yeni projede teknoloji ve mimari önerir (altında avantajları), onayla teknoloji paketlerini kurar; mevcut projede kurulu teknolojileri gösterir. | `@architect` |
| **`/pm [görev]`** | Verilen görevi analiz eder, parçalara böler ve doğru sırayla uzman ajanları çalıştırır. | `@pm` (ve atanan alt ajanlar) |
| **`/sync-skills`** | Git diff ve dosya değişikliklerini tarayarak ajanların hafıza dosyalarını günceller. | Değişiklikten etkilenen tüm ajanlar |
| **`/review-all`** | Projeyi Mimari, Güvenlik, Performans, Test ve Hukuk açısından denetler, birleşik rapor sunar. | `@architect`, `@security`, `@refactor`, `@qa`, `@legal` |
| **`/orchestrate-parallel`** | Bağımsız işleri izole Git Worktree alanlarında paralel çalıştırır, `@devops` ile test kapısından geçirip Squash Merge eder. | `@pm`, `@devops`, `@architect` ve atanan paralel ajanlar |
| **`/context-handover`** | Her ajan çağrısını temiz context brief'i, dosya kapsamı kısıtı ve çıktı manifestosu ile yönetir; bağlam kirliliğini sıfırlar. Sohbet uzayınca oturum devri yazar ve yeni sohbet önerir. | `@pm` ve atanan tüm uzman ajanlar |
| **`/olaf-compact`** | Hafıza dosyalarını boyut bütçesine indirir, biten görevleri arşive taşır. | `@pm` |
| **`/spec [iş]`** | İşi önce `requirements.md`, `design.md`, `tasks.md` olarak yazar; her aşama onayınızla geçer, görevler onaylanmadan kod yazılmaz (bölüm 17). | `@ba`, `@architect`, `@pm`, `@qa` ve atanan ajanlar |
| **`/olaf-eval [görev]`** | Ajanlara sabit görevler yaptırıp çıktı kalitesini ve token kullanımını ölçer, önceki çalıştırmayla karşılaştırır (bölüm 16). | `@pm`, `@backend`, `@security`, `@docs` ve ekip |

---

## 🏷️ 7. DOĞRUDAN AJAN ÇAĞIRMA ÖRNEKLERİ (@ETİKET)

İhtiyacınıza göre belirli bir uzmana doğrudan seslenebilirsiniz:

- **Backend Uzmanına:**
  ```text
  @backend Kullanıcı şifre sıfırlama işlemi için bir endpoint ve servis yaz. Projedeki hata modeline ve ORM kurallarına tam uy.
  ```
- **Veritabanı Uzmanına:**
  ```text
  @db Orders tablosuna TenantId ve Status indeksleri ekleyen yeni bir migration hazırla (projenin migration aracıyla).
  ```
- **Gerçek Zamanlı Uzmanına:**
  ```text
  @realtime Canlı borsa fiyat akışını frontend'e basacak bir canlı kanal (WebSocket/SSE) ve kuyruk tüketicisi kurgula.
  ```
- **Mobil Uzmanına:**
  ```text
  @mobile Expo Router kullanan projemize çevrimdışı çalışabilen bir SQLite yerel önbellek katmanı yaz.
  ```
- **Siber Güvenlik Uzmanına:**
  ```text
  @security AuthController üzerindeki refresh token ve cookie akışını OWASP standartlarına göre denetle.
  ```
- **DevOps Uzmanına:**
  ```text
  @devops Bu proje için multi-stage Dockerfile ve GitHub Actions otomatik test/derleme pipeline'ı hazırla.
  ```

---

## 🛡️ 8. GİT VE COMMIT İZOLASYONU: SIFIR KİRLİLİK (GHOST MODU)

AI Olaf Team, projelerinize yardımcı olmak için bağlanan **"Hayalet Bir Mühendislik Ekibi"** gibi çalışır.

> **⚠️ ALTIN KURAL:** AI Olaf Team altyapı ve hafıza dosyaları (`.olaf/` ve Olaf'ın oluşturduğu köprü dosyaları, örn. `AGENTS.md`; tam liste `.olaf/managed-paths` içinde) **çalıştığınız projenin Git geçmişine ASLA dahil edilmez ve commit edilmez!**  
> Repoya yalnızca projenizin gerçek kaynak kodları, testleri ve dokümantasyonları commit edilir.

### 🔒 4 Kademeli Otomatik Koruma Kalkanı:
1. **Kademe 1 - Git Global Ignore (`~/.gitignore_global`):**
   `install-windows.bat` veya `install-global-alias.sh` çalıştırıldığında sistem genelindeki `core.excludesfile` dosyasına yalnızca `.olaf/` eklenir. (Eski sürüm buraya `AGENTS.md`, `GEMINI.md` gibi genel adlar da ekliyordu; bu, diğer projelerinizdeki kendi `AGENTS.md` dosyalarınızı da gizliyordu. Kurulum betiği yeniden çalıştırıldığında eski liste temizlenir.)
2. **Kademe 2 - Yerel Gizleme (`.olaf/.gitignore` & `.git/info/exclude`):**
   `.olaf/` klasörü içindeki `.gitignore` dosyası (`*`) klasörü kendiliğinden gizler. Proje kökündeki köprü dosyaları ise yalnızca bu bilgisayarda geçerli olan `.git/info/exclude` ile gizlenir. **Projenizin kendi `.gitignore` dosyasına dokunulmaz.** `git status` çıktısında Olaf dosyaları untracked olarak bile listelenmez.
3. **Kademe 3 - Pre-Commit Guard (Son Savunma Hattı):**
   Geliştirici veya bir IDE eklentisi kazara `git add .` veya zorla stage işlemi yapsa dahi, `.git/hooks/pre-commit` kancası commit anında devreye girer ve `.olaf/scripts/olaf-pre-commit-guard.sh` betiğini çalıştırır. Bu betik `.olaf/` ve `.olaf/managed-paths` içindeki dosyaları otomatik olarak `un-stage` yapar ve sadece projenin kaynak kodlarının commit edilmesini sağlar. Koruma mantığı `.olaf/` içinde durduğu için `olaf-update` ile kendiliğinden güncellenir.
   > **Mevcut Hook'ları Koruma Güvencesi:** Projenizde zaten var olan `eslint`, `prettier` veya birim test kancaları asla silinmez. Olaf Guard kancanın sonuna eklenir. Eğer projenin kendi lint/test kontrolleri hata verirse, commit **durdurulur**. Hata düzeltildiğinde ise commit devam eder ve Olaf dosyaları commit dışı bırakılır.
4. **Kademe 4 - Build Gizleme (`.olaf/scripts/olaf-build-hide.sh`):**
   Olaf derlenen koda zaten karışmaz; ama klasörü toptan kopyalayan build'ler (Dockerfile'daki `COPY . .`, `npm publish`, `gcloud`/`vercel` yüklemesi) onu da alabilirdi. Olaf artık bu araçların okuduğu yoksayma dosyasına kendi yollarını yazar ve bu satırları git'ten gizler:

   | Durum | Ne olur |
   |---|---|
   | Dockerfile var, `.dockerignore` yok | `.dockerignore` oluşturulur ve git'ten gizlenir. İçine kendi satırınızı eklerseniz sonraki commit denemesinde normal bir proje dosyası olarak görünür. |
   | `.dockerignore` zaten var | Sonuna Olaf bloğu eklenir. Yerel bir git filtresi (`.git/build-local.gitconfig`) bloğu `git diff`, `git status` ve commit'lerden ayıklar; repodaki dosya değişmez. |
   | `<ad>.dockerignore`, `.containerignore`, `.npmignore`, `.vscodeignore`, `.gcloudignore`, `.vercelignore`, `.ebignore`, `.cfignore`, `.funcignore` var | Aynı blok eklenir. Bu dosyalar yoksa oluşturulmaz. |
   | npm paketi, `files` listesi ve `.npmignore` yok | npm bu durumda `.gitignore` dosyasını okur. Blok oraya eklenir ve git'ten gizlenir; repodaki `.gitignore` değişmez. |
   | `.git` klasörü imaja kopyalanıyor | Olaf'ın `.git` içindeki kancaları ve ayarları da aynı blokla dışarıda kalır. |
   | Bir betik klasörü doğrudan kopyalıyor (`cp -r . dist`) | Çıktı klasöründeki (`dist`, `build`, `out`, `public` vb. ya da git'in yok saydığı) Olaf kopyası silinir: her commit'te, dal değişiminde, `olaf-init`/`olaf-update` ile ve ajanlar build çalıştırdığında. |

   - Dockerfile sonradan eklenirse ilk commit'te, dal değiştirince veya `git pull` sonrasında kendiliğinden güncellenir. Hemen uygulamak için: `bash .olaf/scripts/olaf-build-hide.sh`
   - Kapatmak için `.olaf/config` içine `build.hide=off` yazıp `olaf-update` çalıştırın; dosyalar eski hâline döner.
   - **Sınırlar:** Klasörü tek adımda arşivleyen veya sunucuya gönderen kendi betiğiniz (`zip -r paket.zip .`, `rsync . sunucu:`) araya girilemeden biter; `olaf-doctor` bu satırları dosya ve satır numarasıyla gösterir, `.olaf` ve köprü dosyalarını orada hariç tutun. `.npmignore` imaja girerse içindeki Olaf satırları görünür. `.git` imaja giriyorsa imajda `git describe --dirty` sonucu `dirty` olur. Kendi `AGENTS.md` dosyanızın sonuna eklenen Olaf bloğu gizlenmez. Olaf bir deponun alt klasörüne kuruluysa bu adım atlanır.

#### 🧪 Canlı Pre-Commit & Ghost Modu Testi:
Mevcut hook'ların korunduğunu ve lint hatası anında commit'in durduğunu kendiniz test etmek için:
```powershell
# Windows PowerShell:
.\scripts\demo-hook-test.ps1

# Linux & macOS (Bash):
./scripts/demo-hook-test.sh
```

### 🔄 Bilgisayarlar Arası Senkronizasyon:
- Ekibin temel beyni, 16 ajanın mesleki DNA'sı ve iş akışları `~/ai-olaf-team/` merkezi repo dizininizde yaşar.
- Masaüstünüzde veya laptopunuzda `~/ai-olaf-team/` dizinindeyken `git push` ve `git pull` yaparak ekibinizi her zaman güncel tutabilirsiniz.
- Yeni bir bilgisayarda projenizi klonladığınızda, sadece proje klasöründe `olaf-init` yazmanız ekibin projeye anında adapte olması için yeterlidir.

---

## 📁 9. MERKEZİ REPO DİZİN MİMARİSİ

```text
~/ai-olaf-team/
├── evals/                          # Ajan çıktı kalitesi testleri (/olaf-eval; .olaf/evals/ olarak kurulur, bkz. bölüm 16)
├── base-agents/                    # 16 Uzman Ajanın Temel DNA Dosyaları (teknolojiden bağımsız)
│   ├── 01-pm-agent.md              # Proje Yöneticisi & Takım Orkestra Şefi (@pm)
│   ├── 02-architect-agent.md       # Baş Yazılım Mimarı (@architect)
│   ├── 03-ba-agent.md              # İş Analisti & Product Owner (@ba)
│   ├── 04-backend-agent.md         # Kıdemli Backend Uzmanı (@backend)
│   ├── 05-db-agent.md              # Veritabanı, Veri Mimarisi ve ORM Uzmanı (@db)
│   ├── 06-realtime-agent.md        # Gerçek Zamanlı Sistemler ve Worker Uzmanı (@realtime)
│   ├── 07-frontend-agent.md        # Kıdemli Web Frontend Uzmanı (@frontend)
│   ├── 08-mobile-agent.md          # Cross-Platform Mobil Uygulama Uzmanı (@mobile)
│   ├── 09-uiux-agent.md            # UI/UX Tasarım ve Ergonomi Uzmanı (@uiux)
│   ├── 10-security-agent.md        # Siber Güvenlik ve AppSec Uzmanı (@security)
│   ├── 11-devops-agent.md          # DevOps, Linux, Docker ve CI/CD Uzmanı (@devops)
│   ├── 12-qa-agent.md              # Kalite Güvence ve Test Otomasyon Uzmanı (@qa)
│   ├── 13-refactor-agent.md        # Clean Code ve Performans Uzmanı (@refactor)
│   ├── 14-docs-agent.md            # Teknik Yazar ve API Docs Uzmanı (@docs)
│   ├── 15-legal-agent.md           # Bilişim Hukuku ve Lisans Denetçisi (@legal)
│   └── 16-reporter-agent.md        # Kıdemli Teknik Raporlama Uzmanı (@reporter)
├── VERSION                         # Olaf sürümü (olaf-status / olaf-update karşılaştırır)
├── CHANGELOG.md                    # Sürüm notları (her sürüm GitHub Releases'ta da yayınlanır)
├── core/
│   ├── OLAF.md                     # Ana orkestrasyon protokolü (projede .olaf/OLAF.md olur)
│   ├── agents.tsv                  # Ajan kataloğu: etiket, rol, kısa açıklama, model katmanı (tek kaynak)
│   ├── models.conf                 # Model katmanlarının araç karşılıkları (Claude: haiku/sonnet/opus, Gemini: flash-lite/flash/pro)
│   ├── profiles.conf               # Kurulum profilleri (full, web, mobile, backend, game, minimal)
│   ├── rules/model-selection.md    # Göreve model seçme ve hata kaydı kuralı
│   └── rules/stack-advisor.md      # /stack için teknoloji ve mimari öneri tablosu
├── stacks/                         # Teknoloji paketleri: stacks.tsv + dotnet.md, node.md, python.md, react.md, flutter.md ...
├── workflows/                      # Antigravity & VS Code Slash (/komut) İş Akışları
│   ├── olaf-train.md               # /olaf-train : Projeyi baştan aşağı tarar ve eğitir
│   ├── pm.md                       # /pm : PM ajanını başlatır ve koordine eder
│   ├── stack.md                    # /stack : Teknoloji ve mimari önerisi, paket kurulumu
│   ├── sync-skills.md              # /sync-skills : Son kod değişikliklerini hafızaya işler
│   ├── review-all.md               # /review-all : Çoklu ajan denetim raporu sunar
│   ├── orchestrate-parallel.md     # /orchestrate-parallel : 16 ajanlı paralel Git Worktree orkestrasyonu
│   ├── context-handover.md         # /context-handover : Temiz context bütçesi ve görev devri
│   ├── arch-review.md              # /arch-review : Proaktif mimari analiz ve öneri bülteni
│   └── report.md                   # /report : Sektör standartlarında teknik/yönetsel denetim raporu
├── templates/                      # Projeye kopyalanacak boş hafıza ve yetenek şablonları
│   ├── learned-skill-template.md   # Her ajanın projeye özel dolduracağı skill şablonu
│   ├── project-brain-template.md   # Projenin mimari beyni ve teknoloji haritası şablonu
│   ├── active-sprint-template.md   # Aktif görev ve 7 paralel kulvar takip tahtası şablonu
│   ├── task-context-brief-template.md # Görev öncesi izole context brief şablonu
│   ├── task-output-template.md     # Görev tamamlama ve çıktı manifestosu şablonu
│   ├── arch-review-report-template.md # Mimari analiz ve risk envanteri şablonu
│   ├── architecture-advisory-template.md # Proaktif mimari öneri bülteni şablonu
│   └── sector-report-template.md   # Sektör standardı teknik denetim raporu şablonu
├── LICENSE                         # MIT lisansı
├── install-windows.bat             # Windows: Tek tıkla otomatik kurulum sihirbazı başlatıcısı (tek kopya)
├── scripts/
│   ├── olaf-init.sh                # Linux & macOS: Projeye takımı bağlayan entegrasyon betiği (Bash)
│   ├── install-global-alias.sh     # Linux & macOS: Sisteme 'olaf-init' global komutunu ekleyen sihirbaz
│   ├── olaf-init.ps1               # Windows: PowerShell ile projeye takımı bağlayan entegrasyon motoru
│   ├── olaf-init.cmd               # Windows: CMD / Terminal başlatıcısı (Bypass korumalı)
│   ├── olaf-update.sh / .ps1       # Projeyi kayıtlı seçimlerle güncelle (--pull ile merkezi repoyu da çeker)
│   ├── olaf-status.sh / .ps1       # Kurulum durumu: sürüm, profil, ajanların modelleri, elle değişen dosyalar
│   ├── olaf-doctor.sh / .ps1       # Kurulum doktoru: sorunları bulur, --fix ile onarır
│   ├── olaf-doctor-test.sh         # Doktor testleri (kurulumu bozar, onarımı doğrular; VERSION/CHANGELOG uyumu)
│   ├── olaf-install-test.sh        # Kurulum testleri (pwsh varsa bash ve PowerShell çıktılarını karşılaştırır)
│   ├── olaf-board.sh / .ps1        # Ortak görev panosu: next, claim, done, handoff, block, add, list
│   ├── olaf-budget.sh / .ps1       # Oturum token bütçesi ve Claude Code kancaları (uyarı, otomatik devir)
│   ├── olaf-knowledge.sh / .ps1    # Projeler arası ortak bilgi (~/.olaf/knowledge)
│   ├── olaf-stats.sh / .ps1        # Ajan başına gerçek token kullanımı ve görev dağılımı
│   ├── olaf-model.sh / .ps1        # Review bulgularını modele göre sayar, göreve uygun modeli seçer
│   ├── olaf-spec.sh / .ps1         # Spec ile geliştirme: onay kapıları, görev bazlı okuma, doğrulama (/spec)
│   ├── olaf-spec-test.sh           # Spec senaryosu (bash ve PowerShell karşılaştırılır)
│   ├── olaf-features-test.sh       # Pano, bütçe, ortak bilgi ve istatistik testleri (bash ve PowerShell karşılaştırılır)
│   ├── olaf-pre-commit-guard.sh    # Pre-commit kancasının çağırdığı Olaf koruma betiği (.olaf/scripts/ içine kopyalanır)
│   ├── olaf-build-hide.sh         # Olaf'ı Docker imajı ve npm gibi paketlerden gizler (git'te görünmez)
│   ├── olaf-build-test.sh         # Build gizleme testleri (gerçek Docker imajı ve npm paketi)
│   ├── install-global-alias.ps1    # Windows: PowerShell Profiline ve PATH'e 'olaf-init' ekleyen sihirbaz
│   ├── olaf-worktree.ps1           # Windows: İzole Git Worktree, Squash Merge & Release Kapısı motoru
│   ├── olaf-worktree.sh            # Linux & macOS: İzole Git Worktree motoru (Bash)
│   ├── demo-hook-test.ps1          # Windows: Pre-commit lint koruma ve Ghost modu canlı doğrulama testi
│   ├── demo-hook-test.sh           # Linux & macOS: Pre-commit lint koruma canlı doğrulama testi
│   ├── olaf-query-memory.ps1       # Windows: Seçici hafıza sorgulama CLI motoru
│   ├── olaf-query-memory.sh        # Linux & macOS: Seçici hafıza sorgulama CLI motoru
│   ├── olaf-memory-test.ps1        # Windows: Seçici hafıza 5/5 doğrulama test paketi
│   └── olaf-memory-test.sh         # Linux & macOS: Seçici hafıza 5/5 doğrulama test paketi
├── .gitignore                      # Git yoksayma kuralları
└── README.md                       # Çok detaylı Türkçe Kullanım ve Senkronizasyon Kılavuzu
```

---

## ⚡ 10. ÇOK KULVARLI PARALEL İCRA VE DEVOPS RELEASE KAPISI (`/orchestrate-parallel`)

AI Olaf Team, 16 ajanın tamamını bağımsızlık durumuna göre paralel kulvarlarda çalıştırmak üzere **Git Worktree Tabanlı Çok Kulvarlı Orkestrasyon** mimarisini benimser.

```text
                     [@pm Sprint Planlama & Görev Dağıtımı]
                                        │
    ┌──────────────────────┬────────────┴────────────┬──────────────────────┐
    ▼                      ▼                         ▼                      ▼
[Kulvar A: Backend]   [Kulvar B: Mobil]        [Kulvar C: DevOps]     [Kulvar D: QA/Docs]
(.olaf/worktrees/     (.olaf/worktrees/        (.olaf/worktrees/      (.olaf/worktrees/
 task-01)              task-02)                 task-03)               task-04)
    │                      │                         │                      │
    └──────────────────────┴────────────┬────────────┴──────────────────────┘
                                        ▼
                   [@devops Release Gatekeeper & Merge Queue]
                                        │
                         1. Sıralı Squash Merge
                         2. Otomatik Semantik Çakışma Çözümü (Lvl 1 & 2)
                         3. Kalite Kapısı (Build & Test)
                         4. Temiz 'main' Entegrasyonu & Worktree Temizliği
```

### 🔑 Temel Prensipler:
1. **İzole Çalışma Alanı (Git Worktrees):** Her bağımsız görev (`TASK-XX`), `.olaf/worktrees/task-xx/` dizininde kendi fiziksel çalışma alanına ve `task/task-xx` branch'ine sahiptir. Ajanlar birbirinin kodunu ezemez.
2. **Tek Yetkili Git Gatekeeper (`@devops`):** Bireysel geliştirici ajanlar (`@backend`, `@mobile`, `@frontend`) asla doğrudan `main` dalına merge yapamaz. `main` dalına resmi entegrasyon yetkisi **yalnızca `@devops`** ajanındadır.
3. **Squash Merge ile Temiz Tarihçe:** Görev içindeki çok sayıda ara commit `main` dalına tekil, anlamlı bir commit (`feat(task-xx): ...`) olarak yansıtılır.
4. **Kalite Kapısı (Quality Gate):** Merge öncesinde `dotnet build` veya `npm test` otomatik koşturulur. Hata varsa merge reddedilir ve `main` korunur.
5. **Otomatik Çakışma Çözümü (Conflict Resolution):** `package.json`, `.csproj` gibi paket dosyalarında çakışma çıkarsa sistem her iki tarafın paketlerini birleştirerek otomatik çözer.

### 🛠️ Worktree Motoru Komutları:
```powershell
# Windows PowerShell:
.olaf\scripts\olaf-worktree.ps1 -Action start -TaskId "TASK-01" -Agent "@backend"
.olaf\scripts\olaf-worktree.ps1 -Action list
.olaf\scripts\olaf-worktree.ps1 -Action status -TaskId "TASK-01"
.olaf\scripts\olaf-worktree.ps1 -Action merge -TaskId "TASK-01" -Agent "@backend"
.olaf\scripts\olaf-worktree.ps1 -Action cleanup -TaskId "TASK-01"

# Linux & macOS (Bash):
./.olaf/scripts/olaf-worktree.sh start TASK-01 "@backend"
./.olaf/scripts/olaf-worktree.sh list
./.olaf/scripts/olaf-worktree.sh merge TASK-01 "@backend"
./.olaf/scripts/olaf-worktree.sh cleanup TASK-01
```

---

## 🧼 11. TEMİZ CONTEXT BÜTÇESİ VE GÖREV DEVİR PROTOKOLÜ (`/context-handover`)

Herhangi bir ajana iş verilirken önceki konuşmaların tüm sohbet geçmişini belleğe taşımak token maliyetini katlar, ajanın dikkatini dağıtır ve kod kalitesini düşürür. AI Olaf Team, **Temiz Context ve Çift Manifestolu Devir Standardı** uygular.

```text
[@pm] ──(1. Brief Yaz)──► [.olaf/contexts/TASK-01-brief.md]
                                   │
                         (2. Temiz Çağrı)
                                   ▼
                            [@backend İcra]
                      (Yalnızca File Scope'a dokunur)
                                   │
                         (3. Output Manifestosu)
                                   ▼
                       [.olaf/outputs/TASK-01-output.md]
                                   │
      ┌────────────────────────────┴───────────────────────────┐
      ▼                                                        ▼
[@pm Sprint Denetimi]                     [@mobile / TASK-02 Brief'ine Linklenir]
(Gereksiz sohbet geçmişi sıfırlanır)       (Yalnızca kontrat ve DTO'ları okur)
```

### ⚖️ Context Budget: Ne Girer, Ne Girmez?
| ✅ Context'e GİREN Veriler | ❌ Context'e ASLA GİRMEYENLER |
| :--- | :--- |
| **Görev Kimliği & Hedefi:** `TASK-XX` ve kabul kriterleri (DoD) | **Geçmiş Sohbet:** Önceki sprint veya görev sohbet geçmişi |
| **Dosya Kapsamı (File Scope):** Sadece okunacak/yazılacak dosyalar | **İlgisiz Dosyalar:** Görevle doğrudan bağı olmayan dosyalar |
| **Öncel Çıktı:** Bağımlı görevin `.olaf/outputs/TASK-YY-output.md` dosyası | **Diğer Kulvarlar:** Paralel yürüyen bağımsız kulvarların iç detayları |
| **Ajan DNA:** `base-agents/<agent>.md` + `learned-skills/<agent>-skills.md` | **Tüm Kod Tabanı Taraması:** Gereksiz global aramalar |
| **Snapshot Hash:** Görevin başladığı andaki Git commit hash'i | **Kullanıcı Ara Sohbetleri:** Görev dışı genel diyaloglar |

### 📐 Reproducibility (Tekrarlanabilirlik) Garantisi:
Her Context Brief başlangıç Git Snapshot Hash'ini içerir. Aynı girdi, aynı hash ve aynı brief ile icra edilen her görev deterministik olarak aynı sonucu üretir:
$$\text{Deterministik Sonuç} = f(\text{Context Brief}, \text{Snapshot Hash}, \text{Predecessor Outputs})$$

---

## 🧠 12. SEÇİCİ HAFIZA VE İSTEĞE BAĞLI GETİRME (SELECTIVE MEMORY RETRIEVAL — ADR-11 İLA ADR-14)

### 💸 Token ve Bağlam Bütçesi (Kısa Özet)
- **Her mesajda yüklenen tek dosya kısa bir yönlendiricidir** (`.olaf/OLAF.md`, yaklaşık 600 token). Ayrıntılı protokoller `.olaf/rules/` altındadır ve yalnızca ilgili iş yapılırken okunur.
- **Ajan dosyaları ikiye bölünmüştür:** çekirdek DNA her `@etiket` çağrısında, eğitim eki (`.olaf/base-agents/train/`) yalnızca `/olaf-train` sırasında, mod ekleri (`.olaf/base-agents/ref/`) yalnızca `/arch-review` ve LLM güvenlik denetiminde okunur.
- **`project-brain.md` her mesajda okunmaz:** oturum başına bir kez ve yalnızca gereken bölüm çekilir.
- **Hafıza bütçesi:** brain 6 KB, sprint 4 KB, her skills dosyası 4 KB. Aşılınca `/olaf-compact`.
- **Uzun sohbetler:** yaklaşık 40 mesajdan sonra `/context-handover` oturum devri yazar; yeni sohbet yalnızca devir notuyla başlar.
- **Ölçüm:** `.olaf/scripts/olaf-token-report.sh` (Windows: `.ps1`) sabit yükü, ajan başına yükü ve bütçe aşımlarını gösterir. CI için `--strict` (`-Strict`).


Her agent çağrısında tüm hafıza dosyalarını (`project-brain.md`, `active-sprint.md`, `<agent>-skills.md`) baştan sona yüklemek yerine, **yalnızca görevle ilgili bölümler on-demand getirilir**. Bu sayede context token tüketimi **%70 - %88** oranında azaltılır, bayat veri riski önlenir ve context kirliliği sıfırlanır.

### 📊 Token Tüketimi Karşılaştırması:
| Senaryo | Eski Davranış (Tam Yükleme) | Yeni Davranış (Seçici Getirme) | Tasarruf |
| :--- | :--- | :--- | :--- |
| **Dar Görev (Tek Task)** | ~5.000 token | ~600 token | **~88%** |
| **Orta Görev (Mimari Karar)** | ~6.000 token | ~1.200 token | **~80%** |
| **Geniş Görev (Sprint İnceleme)** | ~8.000 token | ~2.500 token | **~69%** |

### 🛠️ Seçici Hafıza Motoru Komutları (`.olaf/scripts/olaf-query-memory`):
```powershell
# Windows PowerShell:
# 1. Yalnızca teknoloji yığınını çek:
.\.olaf\scripts\olaf-query-memory.ps1 -File brain -Section tech-stack

# 2. Sprint tahtasından tek bir görevi çek:
.\.olaf\scripts\olaf-query-memory.ps1 -File sprint -Task TASK-07

# 3. Belirli bir ajanın kodlama standartlarını çek:
.\.olaf\scripts\olaf-query-memory.ps1 -File skills -Agent backend -Section conventions

# 4. Güncellik uyarısı (7 günden eski kararları uyar):
.\.olaf\scripts\olaf-query-memory.ps1 -File brain -Section tech-stack -MaxAgeDays 7

# 5. Geriye dönük uyumluluk (tam dosya yükleme):
.\.olaf\scripts\olaf-query-memory.ps1 -File brain -Full

# Linux & macOS (Bash):
.olaf/scripts/olaf-query-memory.sh -f brain -s tech-stack
.olaf/scripts/olaf-query-memory.sh -f sprint -t TASK-07
.olaf/scripts/olaf-query-memory.sh -f skills -a backend -s conventions
.olaf/scripts/olaf-query-memory.sh -f brain -s tech-stack --max-age 7
.olaf/scripts/olaf-query-memory.sh -f brain --full
```

### 🧪 Doğrulama ve Güvenlik Test Paketi (`scripts/olaf-memory-test`):
```powershell
# Windows PowerShell:
.\scripts\olaf-memory-test.ps1

# Linux & macOS (Bash):
./scripts/olaf-memory-test.sh
```
- **Test A:** Token & satır tasarrufu (seçici çıktı $\le \%30$)
- **Test B:** Bölüm izolasyonu (`tech-stack` çekildiğinde `architecture` sızmaz)
- **Test C:** Güncellik uyarısı (`--max-age` eski kayıtlarda `⚠️ UYARI` verir)
- **Test D:** Sınır dışı güvenlik (Path Traversal `../../etc/passwd` derhal engellenir)
- **Test E:** Geriye dönük uyumluluk (`--full` tam dosya bütünlüğünü korur)
- **Test F:** Kurulu projede (`.olaf/scripts/` altından) şablon değil gerçek proje hafızası okunur

---

## 🏛️ 13. PROAKTİF MİMARİ İNCELEME (`/arch-review`)

`@architect` ajanı projenizi pasif bekleme yerine **aktif olarak izler** — hata, yavaşlık ve daha uygun mimari alternatifleri tespit edip size sunar. Ancak **sormadan asla değişiklik yapmaz.**

### 🔎 Nasıl Tetiklenir?

| Yöntem | Açıklama |
| :--- | :--- |
| `/arch-review` | Kullanıcı doğrudan tetikler |
| `/olaf-train` sonrası | Eğitim tamamlanınca otomatik özet analiz |
| Büyük sprint başlangıcı | `@pm`, ≥3 görevli sprintlerde paralel analiz yaptırır |

### 📊 Bulgu Önceliklendirme Sistemi

| Seviye | Örnekler |
| :--- | :--- |
| 🔴 **Kritik** | N+1 sorgu, katman bağımlılık ihlali, hardcoded secret, async deadlock |
| 🟡 **Uyarı** | Eski kütüphane sürümü, test kapsamı %0, anemic domain model |
| 🟢 **Öneri** | Cache katmanı, CQRS fırsatı, pagination eksikliği, circuit breaker |

### 🔒 Sıfır İzinli Değişiklik Kapısı (Zero-Touch Consent Gate — Kesin Kural)

```
ANALIZ → ÖNERİ BÜLTENİ SUNULUR → KULLANICI SEÇİMİ
  ├─ [1] "Mevcut Yapıyı Koru" → project-brain'e kaydedilir, mevcut koda %100 sadık kalınır (aynı öneri tekrarlanmaz)
  ├─ [2] "Onayla ve Planla"   → @pm sprint'e TASK-XX ekler → Kontrollü refactoring başlar
  └─ [3] "Detay Açıkla"       → @architect teknik gerekçeleri izah eder, yine hiçbir şey değişmez
```

> **🛡️ KESİN GÜVENLİK GARANTİSİ:**  
> Kullanıcı açıkça **"Onayla"** veya **"[2]"** demedikçe, AI Olaf Team projenizin mimarisinde, paketlerinde veya kodlarında **kesinlikle hiçbir değişiklik yapamaz**. `@architect` teşhis koyar, dürüstçe önerir; karar daima kullanıcıya aittir.

### 📋 Örnek Öneri Bülteni Çıktısı

```
💡 [MİMARİ ÖNERİ] — OrderRepository N+1 Sorgu ve Bellek Tıkanması Riski
- 🔍 Mevcut Durum: Döngü içinde her sipariş için veritabanına tekil sorgu atılıyor.
- ⚠️ Tespit Edilen Risk: 1.000 siparişte 1.001 SQL sorgusu oluşur, API kilitlenir.
- 🚀 Önerilen Alternatif: Eager loading (Include) veya Split Query deseni.
- ⏳ Tahmini Efor / Etki: Küçük (1 dosya, 4 satır değişiklik, API sözleşmesi bozulmaz).

👉 Ne Yapmak İstersiniz?
- [1] Mevcut Yapıyı Koru (Öneriyi Reddet)
- [2] Öneriyi Onayla ve Planla
- [3] Detay Açıkla
```

Raporlar `.olaf/reports/` altında saklanır — ghost modda, asla commit edilmez. Kullanıcının ret tercihleri `.olaf/memory/project-brain.md` içinde `user-architectural-preferences` altına işlenir.

---

## 📊 14. SEKTÖR STANDARTLARINDA RAPORLAMA MOTORU (`/report` & `@reporter`)

AI Olaf Team, 16. uzmanı olan **`@reporter`** (Kıdemli Teknik Raporlama ve Bağımsız Denetim Uzmanı) ile projede icra edilen her teknik çalışmayı uluslararası mühendislik ve kalite çerçevelerine (ISO/IEC 25010, IEEE 829, DORA, OWASP, RFC 7807, ACID) göre raporlar.

```text
Kullanıcı / @pm Tetikler: /report [hedef]
                        │
                        ▼
[@reporter Bağımsız Denetçi]
  ├─ 1. Kapsam ve Kanıtları Toplar (.olaf/outputs/TASK-XX-output.md, Git Diff, Seçici Hafıza)
  ├─ 2. İlgili Sektör Standardını Uygular (ISO 25010, OWASP Top 10, IEEE 829, DORA)
  ├─ 3. Metrik ve Kabul Kriterlerini Doğrular (Sözleşme Bütünlüğü, SLA, Test Kapsamı)
  └─ 4. İki Kademeli Standart Rapor Üretir (.olaf/reports/report-<hedef>-<tarih>.md)
        ├─ 👔 Yönetsel Özet (C-Level / PO: Karar, Risk, Hız)
        └─ 🔬 Teknik Derinlemesine İnceleme (Mühendisler: RFC, Kod İzi, Güvenlik)
```

### 🎯 Desteklenen Sektör Standartları Matrisi

| Standart / Çerçeve | Uygulanan Ajan / Alan | Raporlanan Temel Metrikler ve Kriterler |
| :--- | :--- | :--- |
| **ISO/IEC 25010** | `@architect`, Genel Kalite | Modülerlik, sürdürülebilirlik, hata toleransı, kaynak kullanımı, taşınabilirlik. |
| **IEEE 829** | `@qa` Test Mühendisliği | Test vaka tasarımı, pass/fail oranları, boundary value analizi, mock doğrulaması. |
| **DORA Metrikleri** | `@devops` CI/CD | Dağıtım sıklığı (Deployment Frequency), MTTR, Change Failure Rate, Lead Time. |
| **OWASP Top 10 & ASVS** | `@security` Siber Güvenlik | A01 Yetki aşımı, A02 Kriptografik zaafiyetler, A03 Injection, secret sızıntıları. |
| **RFC 7807 & REST** | `@backend` Web API | Problem Details hata yanıt formatı, HTTP durum kodları, idempotent metodlar. |
| **ACID / CAP Teoremi** | `@db` Veritabanı | Transaction izolasyon seviyeleri, rollback garantisi, Foreign Key ve Indexleme. |

### 🛠️ Kullanım ve Komut Örnekleri

```bash
# Antigravity veya VS Code terminalinde/chatinde:
/report backend      # Backend ajanının son görevlerini, REST & RFC 7807 uyumunu raporlar
/report db           # Veritabanı şema değişiklikleri, migration rollback ve ACID denetimi
/report security     # OWASP Top 10 açıkları, secret taraması ve CVSS risk skorları
/report qa           # IEEE 829 test koşum sonuçları, edge-case kapsamı ve regresyon riski
/report devops       # CI/CD süreleri, multi-stage Docker optimizasyonu ve DORA metrikleri
/report sprint       # Aktif sprint tamamlama oranı, kulvar hızları ve kapsam sapması
/report TASK-03      # Belirli bir atomik görevin baştan sona teslimat ve uyumluluk raporu
```

### 🔒 Ghost Modu ve Rapor Arşivi

Tüm raporlar `.olaf/reports/` klasöründe zaman damgalı olarak üretilir (`report-backend-20261024-173000.md`). Bu klasör `.gitignore` ile yerel geliştirme alanında tutulur ve Git geçmişine sızdırılmaz.

---

## ⏱️ 15. TOKEN BÜTÇESİ, GÖREV PANOSU, ORTAK BİLGİ VE KULLANIM İSTATİSTİĞİ

Dört araç da `.olaf/scripts/` içindedir; Windows'ta aynı parametrelerle `.ps1` sürümü çalışır. Her mesajda yüklenen kurallara eklenen yük birkaç satırdır; ayrıntılar yalnızca gerektiğinde okunan `.olaf/rules/` dosyalarındadır.

### 💸 Token bütçesi ve otomatik devir (`olaf-budget`)
Sohbet uzadıkça her mesaj tüm geçmişi yeniden gönderir. Olaf, sohbetin bağlam boyutunu ölçer ve sınırda devri kendisi başlatır.

```ini
# .olaf/config
budget.limit=100000   # token; 0 kapatır
budget.warn=80        # sınırın yüzdesi
```

- **Claude Code (`olaf-init --ide claude`):** `.claude/settings.local.json` içine iki kanca kurulur. Kanca her mesajda oturum kaydından gerçek bağlamı okur; eşiğin altında hiçbir şey yazmaz (ek token yok). %80'de bir kez uyarır, sınır aşılınca ajana `.olaf/memory/handover.md` devrini yazdırır ve `/clear` ile yeni sohbet önerir. Yeni oturum açılınca devir kendiliğinden bağlama eklenir. Kendi `settings.local.json` dosyanız varsa yalnızca Olaf kancaları eklenir, izinleriniz korunur (bash tarafında `jq` gerekir).
- **Elle ölçüm:** `.olaf/scripts/olaf-budget.sh` son oturumun bağlamını ve bütçeyi gösterir.
- **Diğer IDE'ler:** Oturum kaydı okunamadığı için yaklaşık 40 mesaj ve IDE'nin bağlam uyarısı kuralı geçerlidir.

### 📋 Ortak görev panosu (`olaf-board`)
Ayrı bir dosya yoktur: `.olaf/memory/active-sprint.md` içindeki görev tablosu tek kaynaktır. Paralel çalışan ajanlar tabloyu elle değil bu komutla günceller; dosya kilidi sayesinde iki ajan aynı görevi alamaz.

```bash
.olaf/scripts/olaf-board.sh next --agent qa                  # başlayabileceğim görevler (bağımlılıkları bitmiş)
.olaf/scripts/olaf-board.sh claim TASK-07 --agent backend    # al (başkasındaysa çıkış kodu 3, bağımlılık bitmemişse 4)
.olaf/scripts/olaf-board.sh done TASK-07                     # bitir: "Kilidi açıldı: TASK-09 @qa" satırlarını yazar
.olaf/scripts/olaf-board.sh handoff TASK-08 --to frontend --note "API hazır, ekran kaldı"
.olaf/scripts/olaf-board.sh block TASK-09 --note "test ortamı yok"
.olaf/scripts/olaf-board.sh add TASK-10 --agent docs --desc "README" --deps "TASK-07,TASK-08"
.olaf/scripts/olaf-board.sh list [--agent qa] [--all]
```

### 🧠 Projeler arası ortak bilgi (`olaf-knowledge`)
Bir projede öğrenilen ve başka projelerde de geçerli olan dersler projenin dışında, `~/.olaf/knowledge/<konu>.md` dosyalarında tutulur (`OLAF_HOME` ile değiştirilebilir). Proje silinse de kalır. Ajanlar `/olaf-train`, `/pm` ve `/sync-skills` sırasında önce arar, sonra yeni dersleri ekler.

```bash
.olaf/scripts/olaf-knowledge.sh search flutter riverpod      # tek satırlık özetler (en çok 10)
.olaf/scripts/olaf-knowledge.sh get flutter riverpod-state   # yalnızca o bölüm
.olaf/scripts/olaf-knowledge.sh add flutter riverpod-state --text "- Notifier kullan" --tags mobile
.olaf/scripts/olaf-knowledge.sh promote backend conventions  # projedeki skills bölümünü ortak bilgiye taşı
.olaf/scripts/olaf-knowledge.sh list                         # konular; silmek için: rm <konu> <anahtar>
```

### 📊 Kullanım istatistiği (`olaf-stats`)
```bash
.olaf/scripts/olaf-stats.sh [--days 7]
```
- **Gerçek kullanım:** Claude Code oturum kayıtlarından (`~/.claude/projects/...`) ana sohbetin ve her `olaf-<ajan>` alt ajan çağrısının girdi, önbellekten okunan, çıktı ve toplam token sayısı. Bash sürümü `jq` ister; PowerShell sürümü istemez.
- **Görev panosu:** Her IDE'de çalışır. Sprint tablosu ve arşivdeki biten görevlerin ajanlara dağılımı ve ajan başına tahmini çağrı yükü.

---

## 🧪 16. AJAN ÇIKTI KALİTESİ TESTLERİ

Ajanların ürettiği işin kalitesini ölçer. Sohbette `/olaf-eval` yazın: dört sabit görev, projenin içinde ayrı bir örnek projede (`.olaf/evals/work/`) **o an kullandığınız yapay zekâ ile** (Claude Code, Antigravity, Cursor, Codex...) yapılır, sonuç otomatik puanlanır ve bir önceki çalıştırmayla karşılaştırılır. API anahtarı gerekmez.

| Görev | Kim | Ölçülen |
| :--- | :--- | :--- |
| Giriş ekranı ekle | `/pm` (ekip) | Ajanın görmediği API testleri, parola özeti, yazılan testler, form, README |
| Hata düzelt | `@backend` | Kök neden, regresyon testi eski kodu yakalıyor mu, değişiklik odaklı mı |
| Güvenlik incelemesi | `@security` | Söylenmeyen iki açık bulundu, kapatıldı ve raporlandı mı |
| API dokümanı | `@docs` | Tüm uçlar ve durum kodları doğru mu, kod değişmeden kaldı mı |

```text
/olaf-eval                     # tüm görevler; sonunda puan/token tablosu ve önceki çalıştırmayla fark
/olaf-eval fix-overdue-bug     # tek görev
```

Bir görevde 10 puandan fazla düşüş `KALİTE DÜŞTÜ` olarak, %30'dan fazla token artışı uyarı olarak gösterilir. Claude Code'da token kendiliğinden ölçülür; diğer araçlarda araç bir sayı gösteriyorsa kaydedilir. Olaf güncellemesinden veya model değişikliğinden sonra çalıştırmanız önerilir. Ayrıntı: [evals/README.md](evals/README.md)

---

<p align="center">
  <b>AI Olaf Team</b> ile projelerinizde hız, kalite ve kurumsal mimari disiplini her an yanınızda! 🎯
</p>

---

## 📐 17. SPEC İLE GELİŞTİRME (`/spec`)

Büyük bir işte kod yazılmadan önce ne yapılacağı yazılır ve onaylanır. Her iş `.olaf/specs/<ad>/` altında dört dosyadır; her bölümün kimliği vardır:

| Dosya | İçerik | Kimlik | Kim yazar |
| :--- | :--- | :--- | :--- |
| `requirements.md` | Gereksinimler ve kabul kriterleri (`<koşul> OLDUĞUNDA sistem <davranış> YAPMALI`) | `R-01`, kriter `R-01.1` | `@ba` |
| `design.md` | Veri, API, ekran, hata tasarımı | `D-veri`, `D-api` | `@architect` |
| `tasks.md` | Görevler: ajan, bağlı R/D, bağımlılık, doğrulama komutu | `T-01` | `@pm` |
| `decisions.md` | Tekrar sorulmaması gereken kararlar | `K-01` | karar veren ajan |

**Akış:** `/spec yeni etiketler "Görevlere etiket"` → gereksinimler → **onay** → tasarım → **onay** → görevler → **onay** (`/spec onayla hepsi` ile tek seferde) → ajanlar görevleri panodan alır → her görev kendi testiyle doğrulanır (`olaf-spec verify T-03`) → `@qa` her kabul kriterini `dogrulama.md`'ye işler → `olaf-spec close`.

**Kapı:** Görevler onaylanmadan ya da onaydan sonra bir bölüm sessizce değiştiyse `olaf-spec start` çıkış 5 verir; ajan koda geçmez. Değişiklik gerekirse `/spec değiştir R-02`: yalnızca R-02'ye bağlı görevler durur, siz yalnızca o bölümü yeniden onaylarsınız.

**Bağlam koptuğunda (düşük token):** Ajan spec'in tamamını okumaz, basamak basamak gider:

| Ne zaman | Ne okunur | Örnek boyut* |
| :--- | :--- | :--- |
| Oturum başı, `/clear`, otomatik özetleme (Claude Code kancası) | Tek satır: aşama ve sıradaki görev | ~55 token |
| "Nerede kalmıştık" (`olaf-spec status`) | Aynı satır | ~40 token |
| Göreve başlarken (`olaf-spec show --task T-03`) | Görev + bağlı R'lerin kriterleri + bağlı D'ler + ilgili kararlar | ~450-850 token |
| Bir ayrıntı unutulunca (`olaf-spec show R-01.2`) | Tek bölüm ya da tek kriter | ~60-200 token |
| Yalnızca spec yazılırken | Tam dosya | spec'in tamamı ~2.200 token |

\* todo-demo örnek projesinde 5 gereksinim, 4 tasarım bölümü ve 6 görevlik bir spec ile ölçüldü (~3,2 bayt = 1 token tahmini). `olaf-spec check`, `show --task` çıktısı ~800 tokeni aşan görev için "görevi böl" uyarısı verir.

```bash
.olaf/scripts/olaf-spec.sh status --all        # tüm spec'ler ve aşamaları
.olaf/scripts/olaf-spec.sh check               # izlenebilirlik, kırık referans, boyut, onay sonrası değişiklik
.olaf/scripts/olaf-spec.sh show --criteria     # yalnızca kabul kriterleri (@qa)
.olaf/scripts/olaf-spec.sh export              # docs/specs/<ad>/ altına kopyala (git'e girer)
```

Ayrıntı: [`workflows/spec.md`](workflows/spec.md). Spec'ler `.olaf/` içinde olduğu için commit edilmez; ekip görsün isterseniz `export` kullanın.
