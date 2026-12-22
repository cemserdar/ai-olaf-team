# 👔 /pm - Proje Yöneticisi ve Takım Orkestrasyonu İş Akışı

Bu iş akışı, kullanıcının talebini alıp projede kurulu AI Olaf Team ajanlarını organize eden `@pm` (Proje Yöneticisi) orkestrasyon motorudur.

---

## 🎯 İŞ AKIŞI HEDEFİ
Kullanıcıdan gelen yeni özellik, hata düzeltme, mimari değişiklik veya optimizasyon talebini analiz etmek, görevleri parçalara ayırmak, doğru uzman ajanları doğru sırayla göreve çağırmak ve iş bitiminde hafızanın güncellenmesini garanti altına almak.

---

## 📋 ADIM ADIM İCRA PROTOKOLÜ

### ADIM 1: ÖN KOŞUL KONTROLÜ (HAFIZA VE EĞİTİM KONTROLÜ)
1. `.olaf/memory/TRAINING_REQUIRED.flag` dosyasının varlığını kontrol et:
   - **Eğer bayrak varsa:** "⚠️ Proje henüz eğitilmedi. Önce `/olaf-train` iş akışını başlatıyorum..." diyerek `/olaf-train` akışını tetikle veya kullanıcıya bildir.
   - **Eğer bayrak yoksa:** Bir sonraki adıma geç.
2. **Seçici Hafıza Sorgusu (Selective Retrieval):** Proje mimarisi ve teknoloji yığını gerektiğinde tüm dosyayı yüklemek yerine `.olaf/scripts/olaf-query-memory.ps1` (veya `.sh`) ile sorgula:
   ```bash
   .olaf/scripts/olaf-query-memory.sh --file brain --section tech-stack --max-age 7
   ```
   Eğer genel planlama gerekiyorsa tam dosya (`--full`) okunabilir.
3. **Teknoloji seçimi:** `.olaf/config` içinde `stack=` boşsa ve projede kod yoksa (yeni proje), görevlere bölmeden önce `/stack` iş akışını uygula: teknoloji ve mimari önerisini kullanıcıya sun, onayını al, paketleri kur. Kullanıcı teknolojiyi zaten yazdıysa ("React ve Go ile") öneri yapma, `/stack <teknolojiler>` ile doğrudan kur.
4. **Kalite testi:** `/pm` bir `/olaf-eval` görevi içinde çağrıldıysa 1. ve 3. maddeleri atla; proje kökü yerine görevin örnek proje klasöründe (`.olaf/evals/work/<görev>/`) çalış. Kullanıcı ajanların kalitesini ölçmek isterse veya Olaf yeni güncellendiyse `/olaf-eval` öner.

### ADIM 2: KULLANICI TALEBİNİN ANALİZİ VE SPRINT PLANI
0. **Spec:** `.olaf/specs/.active` varsa görevleri kendin bölme: `olaf-spec status` ile aşamaya bak; görevler onaylıysa `olaf-spec board` ile panoya al ve ADIM 3'e geç, değilse `/spec` akışından devam et. Spec yoksa ve iş büyükse (3'ten fazla görev ya da birden fazla ajan) kullanıcıya bir cümleyle `/spec` öner; istemezse aşağıdan devam et. Küçük düzeltmede önerme.
1. Kullanıcının talebini analiz et:
   - Yeni bir özellik mi (Feature)?
   - Bir hata düzeltmesi mi (Bugfix)?
   - Performans / Refactor talebi mi?
   - Yeni bir servis / altyapı kurulumu mu?
2. `.olaf/memory/active-sprint.md` dosyasını aç ve sprint tablosunu güncelle:
   - Sprint Hedefini belirle.
   - Görevleri alt iş paketlerine (`TASK-01`, `TASK-02`...) böl.
   - **Bağımlılık Analizi Yap:** Birbirini bloklamayan görevleri belirle ve **paralel kulvarlara (Kulvar A: Backend, Kulvar B: Mobil vb.)** ayır.
   - Yalnızca teknik olarak birbirine bağımlı olan görevlere sıralı önkoşul (blocking dependency) tanımla.
   - Satırları `.olaf/scripts/olaf-board.sh add` ile ekleyebilirsin; bağımlılık sütunu panonun kilit açma mantığını besler (`.olaf/rules/parallel-execution.md`).
   - Yeni teknoloji veya bilinen zorluk varsa önce ortak bilgiye bak: `.olaf/scripts/olaf-knowledge.sh search <teknoloji>`.
3. **Temiz Context Brief Hazırla (`/context-handover`):**
   - Her görev için `.olaf/templates/task-context-brief-template.md` şablonunu kullanarak `.olaf/contexts/TASK-XX-brief.md` dosyasını üret.
   - Dosya kapsamını (`READ ONLY` ve `WRITE ALLOWED`) netleştir; kapsam dışını yasakla.
   - Ajanları çağırırken geçmiş sohbeti değil, yalnızca bu brief dosyasını aktar. Brief hazır olmadan ajan çağrılamaz.

### ADIM 3: AJANLARIN İCRASI (ÇOK KULVARLI PARALEL İCRA MATRİSİ)
`@pm` olarak kurulu ekibi bağımsızlık durumuna göre paralel kulvarlarda koordine et. Kurulu ajanlar ve etkin modelleri `.olaf/agents.tsv` dosyasındadır (katman ya da kullanıcının seçtiği model adı): listede olmayan bir ajanın işini en yakın kurulu ajana ver ve kullanıcıya `olaf-init --add <ajan>` öner. Alt ajan başlatabiliyorsan (ör. Claude Code veya Gemini CLI `olaf-<ajan>` alt ajanları) her görevden önce `.olaf/scripts/olaf-model.sh pick TASK-XX --agent <ajan> --level easy|normal|hard` çalıştır ve alt ajanı çıkan modelle başlat (`.olaf/rules/model-selection.md`). Kullanıcı model değiştirmek isterse `olaf-init --models` öner.

#### 1. Faz: Hazırlık, Sözleşme & Tasarım (Paralel Analiz)
Birbirini bloklamayan tasarım ve analiz işleri eş zamanlı başlar:
- `@ba`: Gereksinimleri, kullanıcı hikayelerini ve kabul kriterlerini netleştirir.
- `@architect`: Sistem katmanlarını, entity ilişkilerini ve API/DTO kontratlarını çıkarır.
- `@uiux`: Ekran tasarımlarını, wireframe ve renk paletini hazırlar.

#### 2. Faz: Eş Zamanlı Geliştirme & Altyapı (Kurulu Ajanların Paralel Kulvarları)
*API/DTO sözleşmesi ve temel mimari netleştiği andan itibaren tüm bağımsız kulvarlar aynı anda çalışır:*
- **Kulvar 1 (Veritabanı & Backend):** 
  - `@db`: Entity ve Migration'ları hazırlar.
  - `@backend`: Servis, Repository ve Endpoint kodlarını yazar.
  - `@realtime`: Canlı kanal (WebSocket/SSE), kuyruk ve arka plan işçisi altyapısını projenin teknolojisiyle kurar.
- **Kulvar 2 (Mobil Geliştirme):** 
  - `@mobile`: Mobil ekranları, yerel state'i (offline-first) ve API istemci katmanını geliştirir.
- **Kulvar 3 (Web Frontend):** 
  - `@frontend`: Web ekranlarını, bileşen kütüphanesini ve state yönetimini geliştirir.
- **Kulvar 4 (DevOps & CI/CD - Bağımsız):** 
  - `@devops`: Geliştirmenin bitmesini beklemez; Dockerfile, docker-compose, GitHub Actions pipeline ve ortam konfigürasyonlarını **paralel** inşa eder.
- **Kulvar 5 (Yasal & Lisans - Bağımsız):** 
  - `@legal`: Kodun tamamlanmasını beklemez; projeye dahil edilen NuGet/NPM paketlerinin lisanslarını ve KVKK/GDPR uyumunu **paralel** denetler.
- **Kulvar 6 (QA & Test Hazırlığı - Bağımsız):** 
  - `@qa`: Kodun yazılmasını beklemez; kabul kriterlerine göre birim/entegrasyon test şablonlarını, fixture'ları ve test senaryolarını **paralel** hazırlar.
- **Kulvar 7 (Dokümantasyon - Bağımsız):** 
  - `@docs`: API sözleşmesi netleştiği andan itibaren OpenAPI/Swagger, mimari diyagramlar ve README dokümanlarını **paralel** yazar.

> **GENEL PARALEL İCRA KURALI:** Tüm kurulu ajanlar için geçerlidir. Birbirini teknik olarak zorunlu kılmayan (bloklamayan) hiçbir iş paketi sıralı bekletilmez; bağımsız kulvarlarda aynı anda yürütülür.

#### 3. Faz: Doğrulama, Kalite, Git Entegrasyonu ve Kapanış
Kulvarlardaki işler tamamlandığında entegrasyon ve denetim adımları devreye girer:
- **`@devops` (Tek Yetkili Git & Release Gatekeeper):** 
  - Paralel kulvarların task branch'lerini Merge Queue sırasına alır.
  - Ara commit'leri `main` geçmişini kirletmeyecek şekilde **Squash Merge** ile tekil commit'e dönüştürür.
  - Conflict çıktığında çözümü koordine eder, CI/CD test kapısını çalıştırır ve `main`'e resmi entegrasyonu SADECE `@devops` yapar. Worktree temizliğini tamamlar.
- **`@security`:** Yetki, auth, SQLi/XSS ve gizli anahtar taramasını paralel yürütür.
- **`@qa`:** Hazırladığı test senaryolarını canlı kod üzerinde koşturur ve raporlar.
- **`@refactor`:** Kod kokularını, DRY/SOLID ihlallerini ve bellek optimizasyonunu inceler.
- **`@pm` (hata kaydı):** İncelenen her görev için, bulgu çıkmasa da `olaf-model.sh review TASK-XX --high N --medium N --low N` çalıştırır; çok hata çıkaran model sonraki görevlerde o ajana verilmez.
- **`@pm`:** Tüm kulvarlar tamamlandığında sprinti kapatır ve kullanıcı özetini sunar.

> **ÖNEMLİ KURAL:** Bir ajanı devreye alırken yalnızca çekirdek DNA (`.olaf/base-agents/<NN>-<agent>-agent.md`), ajanın kendi `.olaf/learned-skills/<agent>-skills.md` dosyası ve görev brief'i yüklenir. `train/` ve `ref/` ekleri yalnızca ilgili mod çalışırken okunur. Aynı sohbette yeni bir ajana geçerken bir önceki ajanın dosyalarını tekrar okuma; gerekirse onun çıktı manifestosuna bak (`.olaf/rules/context-budget.md`).

### ADIM 4: SÜREKLİ ÖĞRENME VE HAFIZA GÜNCELLEME KONTROLÜ
İş tamamlandığında `@pm` şu kontrolleri zorunlu kılar:
1. Görevde aktif rol alan her ajan, `.olaf/outputs/TASK-XX-output.md` çıktı manifestosunu eksiksiz doldurdu mu ve yalnızca izin verilen dosya kapsamı içinde kaldı mı?
2. Görevde aktif rol alan her ajan, `.olaf/learned-skills/<agent>-skills.md` dosyasına yeni eklenen modelleri, kuralları veya dikkat edilmesi gereken noktaları yazdı mı?
3. `.olaf/memory/project-brain.md` dosyasındaki teknoloji, entity veya endpoint listesi güncellendi mi?
4. `.olaf/memory/active-sprint.md` içindeki görevlerin durumu "Tamamlandı" olarak işaretlendi mi? (`olaf-board.sh done TASK-XX`; spec görevlerinde `olaf-spec verify/done T-XX` panoyu da günceller)
5. Başka projelerde de işe yarayacak bir ders çıktıysa `olaf-knowledge.sh add` veya `promote` ile ortak bilgiye yazıldı mı?
6. Sprint kapanıyorsa `/olaf-compact` çalıştırıldı mı? (Biten görevler arşive taşınır, hafıza dosyaları bütçeye iner.)
7. Sohbet uzadıysa `/context-handover` ile oturum devri yazılıp kullanıcıya yeni sohbet önerildi mi?

### ADIM 5: KULLANICIYA YÖNETİCİ ÖZETİ RAPORU SUNMA
Kullanıcıya son derece profesyonel, maddeler halinde Türkçe bir teslimat özeti sun:
- Yapılan değişikliklerin özeti
- Değiştirilen / oluşturulan dosyaların listesi
- Çalıştırılan testlerin sonuçları
- Varsa kullanıcının dikkat etmesi gereken ortam değişkenleri veya çalıştırma adımları.
