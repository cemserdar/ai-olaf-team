# 📐 /spec - Spec ile Geliştirme (Gereksinim → Tasarım → Görev → Kod → Doğrulama)

Bu iş akışı bir işi koda geçmeden önce yazılı ve onaylı bir spesifikasyona bağlar. Spec diskte durur, sohbette durmaz: bağlam koptuğunda ajan tahmin etmez, spec'e bakar; ama hiçbir zaman spec'in tamamını değil yalnızca kendi görevini ve görevin bağlı olduğu bölümleri okur.

Betik: `.olaf/scripts/olaf-spec.sh` (Windows: `.ps1`). Aşağıda kısaca `olaf-spec` yazılır.

---

## Kullanıcı komutları
| Sohbette | Yap |
| :--- | :--- |
| `/spec yeni <ad> "<amaç>"` (ya da `/spec <iş tarifi>`) | `olaf-spec new <ad> --goal "<amaç>"`, sonra 1. adım |
| `/spec` | `olaf-spec status`, satırdaki sıradaki adımdan devam et |
| `/spec onayla` · `/spec onayla hepsi` | `olaf-spec approve` · `olaf-spec approve all` |
| `/spec değiştir R-02` | `olaf-spec amend R-02`, sonra "Değişiklik" adımı |
| `/spec durum` | `olaf-spec status --all` |
| `/spec bitir` | 6. adım |
| `/spec <ad>` (var olan) | `olaf-spec use <ad>` |
| `/spec --mini <iş>` | Küçük iş: 1-3 R, tek D, 1-3 T; üç dosya aynı turda yazılır ve tek onayla (`approve all`) geçilir |

Ad küçük harf, rakam ve `-` (ör. `sifre-sifirlama`). Spec'ler `.olaf/specs/<ad>/` altındadır ve commit edilmez; kullanıcı isterse `olaf-spec export` `docs/specs/<ad>/` altına kopyalar.

## Kimlikler ve biçim (şablonlar `.olaf/templates/spec-*.md`)
- Gereksinim: `### R-01: başlık` + kabul kriterleri `- R-01.1: <koşul> OLDUĞUNDA sistem <davranış> YAPMALI`. En fazla 150 kelime.
- Tasarım: `### D-<ad>: başlık` (D-veri, D-api, D-ekran, D-hata …), `Karşılar: R-…` satırı. En fazla 400 kelime.
- Görev: `### T-01: başlık` + alanlar `Durum, Ajan, Bağlı (en az bir R), Bağımlılık, Dosyalar, Doğrulama (komut ya da manuel), Bitti`. En fazla 120 kelime. `Durum` ve `Sonuç` satırlarını yalnızca betik yazar.
- Karar: `decisions.md` içinde tek satır `- K-01: karar (R-02, YYYY-AA-GG)`. Kullanıcının verdiği ve tekrar sorulmaması gereken her karar buraya yazılır.

## Adımlar
1. **Gereksinimler (`@ba`):** Kullanıcının isteğini `requirements.md` dosyasına yaz. Belirsiz nokta varsa tahmin etme; en fazla 3 soruyu tek mesajda sor, cevapları K satırı olarak yaz. `olaf-spec check` temiz olunca kullanıcıya **yalnızca R başlıklarını ve kriterlerini** göster (`olaf-spec show --criteria`) ve onay iste. Onay: `olaf-spec approve`.
2. **Tasarım (`@architect`, ekran varsa `@uiux`):** `olaf-spec show --criteria` ile gereksinimleri oku (dosyanın tamamını değil), `design.md` yaz. Proje bağlamı için brain'in yalnızca ilgili bölümünü çek. Kullanıcıya D başlıklarını ve her birinin tek cümlelik özetini göster, onay: `olaf-spec approve`.
3. **Görevler (`@pm`):** `tasks.md` yaz: her görev tek ajana, en az bir R'ye bağlı, mümkünse çalıştırılabilir bir Doğrulama komutu (`npm test -- tags`, `pytest tests/test_tags.py`). `olaf-spec check` izlenebilirliği denetler (her R'yi bir görev karşılar). Kullanıcıya görev listesini tek satırlarla göster, onay: `olaf-spec approve`. Kullanıcı "hepsini onayla" derse `olaf-spec approve all`.
4. **Uygulama:** `olaf-spec board` görevleri `active-sprint.md` panosuna ekler (`<AD>-T-01`). Her görev için:
   - `olaf-spec start T-01` (kapı: görevler onaylı değilse ya da onaydan sonra değişiklik varsa çıkış 5; **koda geçme**).
   - Ajanın bağlamı: `olaf-spec show --task T-01`. Görev brief'ine spec metni kopyalanmaz, yalnızca `Spec: <ad>/T-01` yazılır.
   - Bitince `olaf-spec verify T-01` (Doğrulama komutunu çalıştırır; başarısızsa görev bitmez, yalnızca son 15 satır gösterilir) ya da manuel görevlerde `olaf-spec done T-01 --note "nasıl doğrulandı"`.
5. **Değişiklik (amend):** Uygulama sırasında bir gereksinim ya da tasarım değişirse: `olaf-spec amend R-02` → bağlı görevler "Gözden geçir" olur, diğerleri devam eder. Bölümü düzenle, kullanıcıya **yalnızca o bölümü** göster (`olaf-spec show R-02`), onay: `olaf-spec approve`. Onaydan sonra sessizce değiştirilen her bölüm `check` ve `status` satırında görünür ve kapıyı kapatır.
6. **Doğrulama ve kapanış (`@qa`):** Tüm görevler bitince `olaf-spec show --criteria` ile kriterleri oku, her biri için `.olaf/specs/<ad>/dogrulama.md` dosyasına bir satır yaz: `- R-01.1: ✓ <test adı ya da kanıt>` (karşılanmıyorsa ✗ ve neden). Sonra `olaf-spec close`. Arşiv `/olaf-compact` ile.

## Token merdiveni (okuma kuralı)
Spec'i her zaman en alttan oku, yalnızca alttaki yetmezse bir üste çık:
| Basamak | Komut | Ne zaman |
| :--- | :--- | :--- |
| 0 | (Claude Code kancası tek satır basar) | Oturum başı, `/clear`, otomatik özetleme sonrası |
| 1 | `olaf-spec status` | "Nerede kalmıştık", oturum başı (diğer IDE'ler) |
| 2 | `olaf-spec show --task T-03` | Göreve başlarken, bağlam koptuğunda |
| 3 | `olaf-spec show R-02` / `D-api` / `R-02.1` / `K-01` | Bir ayrıntı unutulduğunda, kod spec ile çeliştiğinde |
| 4 | `olaf-spec show --full <dosya>` | Yalnızca o dosyayı yazarken ya da düzenlerken |

- Spec metnini sohbete ya da başka dosyalara kopyalama; ajanlar birbirine kimlik verir ("R-02.1'e bak").
- `show --task` çıktısının sonundaki "okunmadı" listesi neyin dışarıda kaldığını söyler; gerekmedikçe okuma.
- Kod spec ile çelişiyorsa kodu spec'e uydurmadan önce ilgili R'yi oku; spec yanlışsa `amend` öner, sessizce değiştirme.

## Ne zaman /spec?
- `@pm` yeni bir özellikte 3'ten fazla görev ya da birden fazla ajan görüyorsa kullanıcıya `/spec` önerir; kullanıcı istemezse `/pm` akışıyla devam eder.
- Küçük hata düzeltmesi, tek dosyalık değişiklik ve deneme işleri spec'siz yapılır.
