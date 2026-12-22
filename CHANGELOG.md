# Değişiklik Günlüğü

AI Olaf Team'deki tüm önemli değişiklikler bu dosyada tutulur.
Biçim [Keep a Changelog](https://keepachangelog.com/tr-TR/1.1.0/) düzenine, sürüm numaraları [Anlamsal Sürümleme](https://semver.org/lang/tr/) kurallarına uyar.

Sürüm yayınlama: `VERSION` dosyasını artırın ve aynı numarayla aşağıya bir bölüm ekleyin. Değişiklik `main` dalına girince GitHub Actions `vX.Y.Z` etiketini ve bu bölümün metniyle GitHub Release'i kendiliğinden oluşturur (`.github/workflows/release.yml`). CI, `VERSION` ile en üstteki bölüm uyuşmazsa hata verir.

## [Yayınlanmadı]

## [2.10.0] - 2026-12-22

### Eklendi
- **Hata geçmişine göre model seçimi (`olaf-model`, sh ve ps1):** `review`, bulguları işi yapan modele göre `.olaf/memory/model-log.tsv` dosyasına yazar. `pick`, göreve modeli ajanın katmanına, işin zorluğuna (`easy`, `normal`, `hard`) ve bu geçmişe göre seçer. `report`, model ve ajan başına hata tablosunu gösterir.
- Son 60 günde bir ajanın en az 3 işinde iş başına ortalama 3 puana (yüksek 3, orta 1) ulaşan model o ajana verilmez; bir üst katman seçilir. `olaf-init` ve `olaf-update` alt ajan dosyalarını da buna göre yazar.
- **Cursor, Copilot ve Codex alt ajanları:** `--ide cursor` (`.cursor/agents/`), `--ide copilot` (`.github/agents/`) ve `--ide codex` (`.codex/agents/`) her ajanı kendi modeliyle kurar. `pick` seçtiği modeli alt ajan dosyasına yazar, böylece otomatik geçiş bu araçlarda da çalışır.
- `.olaf/config`: `tier.<araç>.<katman>=<model>` ile katmanın o araçtaki modeli değiştirilebilir.
- `auto` model değeri: `olaf-init --model default=auto`. Ayar yoksa da aynı davranış geçerlidir. Elle seçilen modeller değiştirilmez.
- `core/rules/model-selection.md`; `/pm`, `/orchestrate-parallel` ve `/review-all` bu kuralı uygular.

### Değişti
- `--ide copilot` ve `--ide all` artık yeni alt ajan dosyalarını da yazar.
- Claude Code'da `/pm` ve `/orchestrate-parallel`, ayar yapılmasa da yüksek modelle (opus) çalışır. Eski davranış (oturumun modeli) için: `olaf-init --model orchestrator=inherit`.
- `auto` artık Gemini CLI'nin `auto` takma adı değil, Olaf'ın otomatik seçimi anlamına gelir.

## [2.9.0] - 2026-12-22

### Eklendi
- **Build gizleme:** Olaf dosyaları Docker imajına ve npm gibi paketlere girmez. `olaf-init`, `.dockerignore` ve benzeri yoksayma dosyalarına Olaf'ın yollarını yazar; Dockerfile var ama `.dockerignore` yoksa oluşturur. Bu satırlar git'te görünmez: `git status`, `git diff` ve commit'ler temiz kalır, repodaki dosya değişmez.
- `scripts/olaf-build-hide.sh` (`--check`, `--remove`); pre-commit, post-checkout ve post-merge kancaları güncel tutar. Kapatmak için `.olaf/config`: `build.hide=off`.
- `olaf-doctor`: build çıktısına girebilecek Olaf dosyalarını bulur, `--fix` ile onarır; klasörü toptan kopyalayan betikleri satır numarasıyla gösterir.
- `.git` klasörü imaja girse bile Olaf'ın kancaları ve ayarları girmez. `cp -r . dist` gibi betiklerin çıktı klasörüne taşıdığı Olaf dosyaları kendiliğinden silinir.
- `scripts/olaf-build-test.sh`: gerçek Docker imajı ve npm paketiyle test.

Mevcut projeler `olaf-update` ile alır.

## [2.7.0] - 2026-12-17

### Eklendi
- **`/spec` ile geliştirme:** Her iş `.olaf/specs/<ad>/` altında `requirements.md`, `design.md`, `tasks.md` ve `decisions.md` olarak yazılır. Gereksinim, tasarım ve görevler sırayla onaylanır (`/spec onayla`, `/spec onayla hepsi`); görevler onaylanmadan kod yazılmaz.
- **`olaf-spec` betiği (sh ve ps1):** `new`, `status`, `show`, `check`, `approve`, `gate`, `start`, `verify`, `done`, `amend`, `board`, `close`, `archive`, `export`.
  - Bölüm kimlikleri (`R-01`, `R-01.1`, `D-api`, `T-03`, `K-01`). `show --task T-03` yalnızca görevi, bağlı gereksinimlerin kriterlerini, bağlı tasarım bölümlerini ve ilgili kararları basar; okunmayanları tek satırda listeler.
  - Onay parmak izi: onaydan sonra değişen, eklenen ya da silinen her bölüm `check` ve `status` satırında görünür ve kapıyı kapatır. Görev ilerlemesi (Durum, Sonuç) onayı bozmaz.
  - `amend R-02`: yalnızca bağlı görevler "Gözden geçir" olur, diğerleri sürer; yalnızca değişen bölüm yeniden onaylanır.
  - `verify T-03` görevin doğrulama komutunu çalıştırır; başarısızsa görev bitmez ve yalnızca son 15 satır gösterilir. `close`, her kabul kriteri `dogrulama.md`'de ✓ olmadan spec'i kapatmaz.
  - `check`: izlenebilirlik (her R'yi bir görev karşılar, her görev bir R'ye bağlı), kırık referans, şablon metni, boyut sınırları ve `show --task` maliyeti (~800 token üstü uyarı).
  - `board` görevleri `active-sprint.md` panosuna ekler; `start`/`verify`/`done` panoyu da günceller.
- Şablonlar: `templates/spec-requirements|design|tasks|decisions-template.md`.
- `scripts/olaf-spec-test.sh` (bash ve pwsh çıktıları ve ürettikleri dosyalar bayt bayt karşılaştırılır) ve Windows PowerShell 5.1 için `.github/ci/smoke-spec.ps1`.

### Değişti
- Claude Code oturum başlangıç kancası otomatik özetlemeden (compact) sonra da çalışır ve aktif spec varsa tek satırlık işaret basar. Mevcut kurulumlar `olaf-update` ile alır.
- `OLAF.md` 6. kural: aktif spec varken onaysız kod yazılmaz; bağlam koptuğunda tahmin edilmez, `olaf-spec status` ile devam edilir (mesaj başına ~45 token).
- `/pm` aktif spec varsa görevleri `tasks.md`'den alır; büyük işte `/spec` önerir. Görev brief'ine `Spec:` satırı, oturum devrine aktif spec satırı eklendi. `/olaf-compact` kapatılmış spec'leri arşivler. `olaf-status` aktif spec'i gösterir.


## [2.6.0] - 2026-12-16

Gerçek bir projede (Godot 4.7 oyunu, Claude Code ve kendi ajan çerçevesi kurulu) yapılan denemede çıkan sorunlar.

### Eklendi
- **Oyun motoru paketleri:** `godot`, `unity`, `unreal` (`stacks/`). `project.godot`, `ProjectSettings/ProjectVersion.txt` ve `*.uproject` ile otomatik bulunur; paketler oyun projesinde ajan rollerini de söyler (@backend = oyun mantığı, @frontend = sahne ve arayüz).
- **`game` profili** (10 ajan; @db, @realtime, @mobile, @security, @legal, @reporter yok). Oyun motoru bulunan projede önerilir.
- `olaf-doctor`: projede kendi `CLAUDE.md` dosyası varken Olaf'ın Claude Code'a görünmediğini bulur; `--fix` `CLAUDE.local.md` işaretçisini yazar.

### Düzeltildi
- **Projede `CLAUDE.md` varken Olaf Claude Code'da görünmüyordu:** Claude Code o durumda `AGENTS.md`'yi okumaz. `--ide claude` seçilmediyse işaretçi git'e girmeyen `CLAUDE.local.md` dosyasına da yazılır; izlenen `CLAUDE.md` değişmez.
- Kaynak dosya sayımı GDScript (`.gd`) dosyalarını saymıyor, başka yapay zekâ araçlarının klasörlerini (`.claude/`, `.cursor/`, `.agents/`, `.gemini/`) sayıyordu.
- Godot/Unity C# projelerindeki `.csproj`/`.sln` dosyası .NET (ASP.NET) backend kurallarını yüklüyordu.
- Kurulum sonu "sıradaki adım" mesajı yalnızca Antigravity ve VS Code'u anıyordu.

### Değişti
- `OLAF.md` 5. kural: projenin kendi talimatları (CLAUDE.md, README, katkı kuralları, mevcut ajan çerçeveleri) Olaf'tan önce gelir.
- `/olaf-train`: önce projenin kendi belgelerini okur ve kopyalamak yerine özetleyip yolunu yazar; projeye uymayan brain bölümlerini ve ajanları "Yok / kullanılmaz" diye geçer.

## [2.5.0] - 2026-12-15

### Eklendi
- **`/olaf-eval` ajan çıktı kalitesi testi:** Dört sabit görev (giriş ekranı `/pm`, hata düzeltme `@backend`, güvenlik incelemesi `@security`, API dokümanı `@docs`) projenin içinde ayrı bir örnek projede (`.olaf/evals/work/`) o an kullanılan yapay zekâ ile yapılır. API anahtarı gerekmez; Claude Code, Antigravity, Cursor, Codex ve diğerlerinde çalışır.
  - Puanlama otomatik: ajanın görmediği gizli testler, projenin kendi testleri, regresyon testinin eski hatalı kodu yakalaması, değişiklik kapsamı, dosya ve yanıt içeriği. Her görev 100 puan.
  - Token: Claude Code'da oturum kayıtlarından kendiliğinden (ana sohbet + alt ajanlar), diğer araçlarda `--tokens N`. Süre her araçta.
  - `report` önceki çalıştırmayla karşılaştırır: bir görevde 10 puandan fazla düşüş `KALİTE DÜŞTÜ` (çıkış kodu 1), %30'dan fazla token artışı uyarı. Geçmiş: `.olaf/evals/results/history.tsv`.
  - Görev sırasında proje hafızasına yazılanlar puanlamadan sonra geri alınır.
- `evals/selftest.sh`: puanlamanın kendi testi (yapay zekâ çağırmaz), CI'da koşar.

### Değişti
- `olaf-init` `.olaf/evals/` klasörünü kurar (örnek çözümler dağıtılmaz, sonuçlar güncellemede korunur).
- `/pm`, bir `/olaf-eval` görevi içinde çağrıldığında eğitim ve teknoloji kontrolünü atlar.

## [2.4.0] - 2026-12-15

### Eklendi
- **`olaf-doctor` (bash + PowerShell):** Kurulumu baştan sona denetler ve `--fix` ile onarır.
  - Ortam: merkezi repo, `AI_OLAF_TEAM_DIR`, git, jq, `~/.local/bin` komutlarının silinmiş/taşınmış repoyu gösterip göstermediği.
  - Proje: `.olaf/config` satırları (bilinmeyen ide, profil, ajan, model anahtarı; `stack.mode`, `budget.*` değerleri; tekrarlanan anahtar), eksik ve elle değişmiş Olaf dosyaları, hafıza dosyaları, IDE köprüleri, `.claude/settings.local.json` (geçerli JSON mu, bütçe kancası var mı), `.git/info/exclude`, pre-commit kancası, git'e girmiş `.olaf` dosyaları, yarım kalmış pano kilidi ve geçici dosyalar.
  - Onarım: config önce `.olaf/custom/backup/<tarih>-doctor/` altına yedeklenip düzeltilir; kayıp config kurulu ajanlardan ve köprülerden yeniden kurulur; eksik dosyalar kayıtlı seçimlerle `olaf-init` çalıştırılarak geri getirilir; komutlar yeniden kurulur. Hafıza ve `.olaf/custom` silinmez, kullanıcının kendi JSON dosyasına dokunulmaz.
  - Çıkış kodu: 0 = hata yok, 1 = hata var (betiklerde ve CI'da kullanılabilir).
- **`CHANGELOG.md`** ve otomatik sürüm yayını: `main`'e giren her yeni `VERSION` için `vX.Y.Z` etiketi ve GitHub Release. İlk çalıştırmada geçmiş sürümler (2.0.0–2.3.0) de etiketlenir.
- `scripts/olaf-doctor-test.sh`: kurulumu bilerek bozup doktorun bulduğunu ve onardığını doğrulayan testler (bash ve PowerShell raporları satır satır karşılaştırılır).

### Değişti
- `olaf-doctor` global komut olarak kurulur ve `.olaf/scripts/` içine kopyalanır.

## [2.3.0] - 2026-12-15

### Eklendi
- Teknoloji paketleri (`stacks/`): dotnet, java, node, python, go, php, ruby, rust, react, angular, vue, svelte, flutter, react-native, android, ios. Her ajan yalnızca kendi bölümünü okur.
- Projedeki teknolojileri otomatik bulma (`--stack auto`, varsayılan) ve elle seçim (`--stack python,vue`, `--stack none`).
- `/stack` iş akışı: yeni projede teknoloji ve mimari önerisi, önerinin altında kısa avantaj listesi. `/pm` teknoloji seçilmemişse önce bunu çalıştırır.

### Değişti
- 16 ajanın DNA'sı teknolojiden bağımsız hâle getirildi (.NET/React'e özel kurallar genel kurallara çevrildi).

### Düzeltildi
- pre-commit kancası yalnızca Olaf dosyaları stage'liyken boş commit oluşturuyordu; artık commit iptal edilir.
- post-commit kancası `/` veya `&` içeren commit mesajlarında beyni güncellemiyordu.
- `olaf-stats` etiketi ve sprint şablonundaki örnek satır düzeltildi.

## [2.2.0] - 2026-12-15

### Eklendi
- Token bütçesi ve otomatik devir (`olaf-budget`): Claude Code kancalarıyla gerçek bağlam boyutunu izler, eşikte uyarır, sınırda devir notu yazdırır. Ayarlar: `budget.limit`, `budget.warn`.
- Ortak görev panosu (`olaf-board`): `active-sprint.md` içindeki tablo üzerinden görev alma, bitirme, devretme ve bloke etme.
- Projeler arası ortak bilgi (`olaf-knowledge`, `~/.olaf/knowledge/`).
- `olaf-stats`: Claude Code oturum kayıtlarından ajan başına token kullanımı.

## [2.1.0] - 2026-12-15

### Eklendi
- Orkestratör (@pm) ve diğer ajanlar için ayrı model seçimi; istenirse ajan başına model. Katman (small/medium/large/inherit) veya gerçek model adı yazılabilir.
- `olaf-init --models` etkileşimli seçici ve `--model orchestrator=...,default=...,<ajan>=...`.

## [2.0.0] - 2026-12-15

### Eklendi
- Tek komutla kurulum: `install.sh` (curl | bash) ve `install.ps1` (irm | iex).
- Kurulum profilleri (`full`, `web`, `mobile`, `backend`, `minimal`) ve `--agents`, `--add`, `--remove`.
- Ajan kataloğu (`core/agents.tsv`) ve ajan başına model katmanı.
- Sürüm takibi (`VERSION`, `.olaf/version`, `.olaf/manifest.sha256`), `olaf-update` (`--pull`) ve `olaf-status`.
- Claude Code (`.claude/agents`, `.claude/skills`), Agent Skills (`.agents/skills`) ve Gemini CLI alt ajan formatları.
- GitHub Actions CI: sözdizimi, ShellCheck, Linux ve Windows (PowerShell 5.1 dahil) testleri.
- MIT lisansı.

### Değişti
- Tüm kurulum tek `.olaf/` klasöründe; proje kökünde varsayılan olarak yalnızca kısa bir `AGENTS.md` yönlendirmesi kalır. Diğer köprüler `--ide` ile isteğe bağlıdır.
- Token yükü azaltıldı: kısa yönlendirici, bölünmüş ajan dosyaları, hafıza bütçesi (mesaj başına sabit yük ~6.200 → ~800 token).

### Kaldırıldı
- Yinelenen `scripts/install-windows.bat`.

## Sürüm numarası öncesi (2026-10-30)

İlk sürümler (etiketlenmedi): 16 uzman ajan, `olaf-init`, hafıza sistemi, git izolasyonu, worktree ile paralel çalışma, Windows/macOS/Linux desteği.

[Yayınlanmadı]: https://github.com/cemserdar/ai-olaf-team/compare/v2.4.0...HEAD
[2.4.0]: https://github.com/cemserdar/ai-olaf-team/compare/v2.3.0...v2.4.0
[2.3.0]: https://github.com/cemserdar/ai-olaf-team/compare/v2.2.0...v2.3.0
[2.2.0]: https://github.com/cemserdar/ai-olaf-team/compare/v2.1.0...v2.2.0
[2.1.0]: https://github.com/cemserdar/ai-olaf-team/compare/v2.0.0...v2.1.0
[2.0.0]: https://github.com/cemserdar/ai-olaf-team/releases/tag/v2.0.0
