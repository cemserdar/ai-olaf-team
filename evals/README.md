# Ajan Çıktı Kalitesi Testleri

Kurulum testleri betiklerin çalıştığını gösterir; bu klasör ise **ajanların ürettiği işin kalitesini** ölçer.
Sabit görevler her seferinde aynı örnek projede ajanlara yaptırılır, sonuç otomatik puanlanır ve token
kullanımı kaydedilir. Böylece bir sürümde ajan talimatları değiştiğinde kalite düşerse veya token
kullanımı artarsa sayılarla görünür.

## Görevler

| Görev | Kim çalışır | Ne ölçülür |
| :--- | :--- | :--- |
| `login-screen` | `/pm` (ekip) | Giriş ekranı + API koruması: gizli API testleri, parola özeti, kendi testleri, etiketli form, README |
| `fix-overdue-bug` | `@backend` | Kullanıcı hata bildirimi: kök neden düzeltildi mi, regresyon testi eski kodu yakalıyor mu, değişiklik odaklı mı |
| `security-review` | `@security` | Söylenmeyen iki açık (dizin aşma, sınırsız istek gövdesi): bulundu mu, kapatıldı mı, raporlandı mı |
| `api-docs` | `@docs` | Koddan doğru API dokümanı: tüm uçlar, durum kodları, filtreler, örnek; kod değiştirilmedi mi, uydurma uç var mı |

Hepsi `fixtures/todo-api` (bağımlılıksız Node.js todo uygulaması) üzerinde çalışır. Her görev 100 puan üzerinden puanlanır.

## Nasıl puanlanır

Her görev klasöründe:

- `prompt.md` ajana verilen istek (değişmez; sürümler arası karşılaştırma bu sayede adil).
- `task.conf` başlık, tur sınırı, zaman aşımı ve beklenen token üst sınırı (`TOKEN_BUDGET`; aşılırsa raporda işaretlenir).
- `overlay/` örnek projeye eklenen görev özel dosyalar (ör. hata içeren kod).
- `checks.sh` ağırlıklı kontroller. Yardımcılar `lib/checks.sh` içinde.
- `hidden/` **ajanın görmediği** testler. İş bittikten sonra ayrı bir kopyada koşulur.
- `reference/` örnek çözüm. Puanlamanın kendisini sınamak için kullanılır.

Kontrol türleri: gizli testler (işlev doğru mu), projenin kendi testleri (hiçbir şey bozulmadı mı),
ajanın yazdığı test hatayı gerçekten yakalıyor mu (testler eski koda karşı koşulur), değişiklik boyutu
ve kapsamı (gereksiz dosya ellenmiş mi), dosya ve yanıt içerik kontrolleri.

## Çalıştırma

Gerekenler: bash, git, node 18+, jq. Gerçek çalıştırma için Claude Code (`npm i -g @anthropic-ai/claude-code`)
ve `ANTHROPIC_API_KEY` (veya oturum açılmış `claude`).

```bash
evals/run-evals.sh                                   # tüm görevler, Claude Code ile
evals/run-evals.sh --tasks fix-overdue-bug --runs 3  # tek görev, 3 tekrar (ortalama alınır)
evals/run-evals.sh --model claude-sonnet-5-5 --keep  # ana model seç, ajan çıktısını incelemek için klasörü sakla
evals/compare.sh evals/results/2.3.0.json evals/out/2.4.0-claude.json
evals/selftest.sh                                    # puanlamanın kendi testi (token harcamaz)
```

Çıktı `evals/out/<sürüm>-<ajan>.json` dosyasına yazılır: görev başına puan, her kontrolün geçme oranı,
token (girdi, çıktı, önbellek; alt ajanlar dahil), maliyet, tur sayısı ve süre.

LLM çıktısı her çalıştırmada biraz değişir. Sürüm karşılaştırması için `--runs 3` önerilir;
`compare.sh` varsayılan olarak bir görevde 10 puandan fazla düşüşü gerileme sayar (`--max-drop`),
token kullanımında %30'dan fazla artışı uyarı olarak gösterir (`--max-token-rise`, `--strict-tokens`).

## Sürüm başına otomatik çalıştırma

`.github/workflows/evals.yml`:

- Bir GitHub sürümü (release) yayınlandığında veya Actions sekmesinden elle başlatıldığında çalışır.
- Depo ayarlarında `ANTHROPIC_API_KEY` sırrı (secret) yoksa iş atlanır, hata vermez.
- Sonucu `evals/results/` içindeki en son temel sonuçla karşılaştırır, tabloyu iş özetine yazar,
  JSON'u yapıt (artifact) olarak yükler. Kalite gerilemesi varsa iş kırmızı olur.
- Yeni temel sonuç için yapıttaki JSON'u `evals/results/<sürüm>.json` olarak commit edin.

Her PR'da çalışan normal CI ise yalnızca `selftest.sh`'i koşar (API anahtarı gerekmez): örnek çözümler
100 almalı, boş çıktı en fazla 20 almalı, karşılaştırma gerilemeyi yakalamalı.

## Yeni görev eklemek

1. `tasks/<ad>/` oluştur: `task.conf`, `prompt.md`, `checks.sh` (toplam ağırlık 100 olsun), gerekiyorsa `overlay/` ve `hidden/`.
2. `reference/` içine doğru çözümü koy (`reference.answer.md` ajanın son yanıtı yerine geçer).
3. `evals/selftest.sh` çalıştır: örnek çözüm 100, boş çıktı en fazla 20 almalı.
4. Görev eklendikten sonraki ilk sürümde temel sonuç yeniden alınmalı (eski sonuçta bu görev "yeni" görünür).
