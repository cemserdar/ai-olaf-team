# Ajan Çıktı Kalitesi Testleri (`/olaf-eval`)

Olaf ajanlarının ürettiği işin kalitesini ölçer. Sabit görevler, projenin içinde ayrı bir örnek projede
(`.olaf/evals/work/<görev>/`) **o an kullandığınız yapay zekâ ile** yapılır: Claude Code, Antigravity,
Cursor, Codex, Gemini CLI ya da başka biri. API anahtarı gerekmez. Sonuç otomatik puanlanır ve bir önceki
çalıştırmayla karşılaştırılır; böylece Olaf güncellemesi, model değişikliği veya ajan dosyası düzenlemesi
sonrası kalite düşerse ya da token kullanımı artarsa sayılarla görünür.

## Kullanım

Sohbette:

```text
/olaf-eval                     # tüm görevler
/olaf-eval fix-overdue-bug     # tek görev
```

Yapay zekâ `.olaf/workflows/olaf-eval.md` adımlarını izler: her görev için örnek projeyi hazırlar, görevi
`/pm` veya ilgili `@ajan` ile normal şekilde yapar, puanlatır ve sonunda tabloyu gösterir.

Komutlar (Windows'ta `.olaf/evals/olaf-eval.ps1`, Git for Windows bash'i kullanır):

```bash
.olaf/evals/olaf-eval.sh list                       # görevler
.olaf/evals/olaf-eval.sh start <görev> [--new] [--label "Claude Code / opus"]
.olaf/evals/olaf-eval.sh score <görev> [--tokens N] # puanla
.olaf/evals/olaf-eval.sh report                     # tablo + önceki çalıştırmayla karşılaştırma
.olaf/evals/olaf-eval.sh history                    # tüm çalıştırmalar
.olaf/evals/olaf-eval.sh clean                      # örnek proje kopyalarını sil
```

Gerekenler: bash, git, node 18+.

## Görevler

| Görev | Kim | Ne ölçülür |
| :--- | :--- | :--- |
| `login-screen` | `/pm` (ekip) | Giriş ekranı + API koruması: gizli API testleri, tuzlu parola özeti, kendi testleri, etiketli form, README |
| `fix-overdue-bug` | `@backend` | Kullanıcı hata bildirimi: kök neden düzeldi mi, regresyon testi eski kodu yakalıyor mu, değişiklik odaklı mı |
| `security-review` | `@security` | Söylenmeyen iki açık (dizin aşma, sınırsız istek gövdesi): bulundu mu, kapatıldı mı, raporlandı mı |
| `api-docs` | `@docs` | Koddan doğru API dokümanı: tüm uçlar, durum kodları, filtreler, örnek; kod değişmedi mi, uydurma uç var mı |

Hepsi `fixtures/todo-api` (bağımlılıksız Node.js todo uygulaması) üzerinde çalışır; projenizin teknolojisinden
bağımsızdır. Her görev 100 puan üzerinden puanlanır.

## Puanlama

- **Gizli testler** (`tasks/<görev>/hidden/`): ajan görmez, iş bittikten sonra ayrı bir kopyada koşulur.
- **Projenin kendi testleri:** hiçbir şey bozulmamış olmalı.
- **Regresyon testi gerçekten işe yarıyor mu:** ajanın yazdığı testler, ajan öncesi hatalı koda karşı koşulur; kırılmalı.
- **Kapsam:** kaç satır, hangi dosyalar değişti (gereksiz değişiklik puan kaybettirir).
- **İçerik:** dosyalarda ve ajanın son yanıtında beklenen bilgiler.

## Token ve süre

- **Claude Code:** `start` ile `score` arasındaki tüm token kullanımı (ana sohbet + alt ajanlar) oturum
  kayıtlarından (`~/.claude/projects/...`) kendiliğinden ölçülür.
- **Diğer araçlar:** araç bir sayı gösteriyorsa yapay zekâ `score --tokens N` ile verir; yoksa raporda `?` görünür.
- Süre her araçta ölçülür.

## Sonuçlar ve karşılaştırma

Sonuçlar `.olaf/evals/results/<çalıştırma>/` altında JSON olarak, özet `history.tsv` içinde tutulur
(`olaf-update` silmez). `report` her görevi, o görevi içeren bir önceki çalıştırmayla karşılaştırır:

- Bir görevde 10 puandan fazla düşüş: `KALİTE DÜŞTÜ` (çıkış kodu 1; `--max-drop N` ile değişir).
- Token kullanımında %30'dan fazla artış: uyarı (`--max-token-rise Y`).
- `task.conf` içindeki `TOKEN_BUDGET` aşılırsa: `bütçe aşıldı`.

Yapay zekâ çıktısı her çalıştırmada biraz değişir; 5-10 puanlık oynama normaldir. Karar vermeden önce aynı
araç ve modelle iki çalıştırmaya bakın. Görev sırasında ajanların proje hafızasına (`.olaf/memory`,
`learned-skills`, `outputs`, `contexts`) yazdıkları puanlamadan sonra geri alınır.

## Geliştirenler için (Olaf deposu)

- Yeni görev: `tasks/<ad>/` altında `task.conf`, `prompt.md`, `checks.sh` (ağırlıklar toplamı 100),
  gerekiyorsa `overlay/` (örnek projeye eklenecek dosyalar) ve `hidden/` (gizli testler, `*.hidden.js`).
  `reference/` içine doğru çözümü, `reference.answer.md` içine örnek son yanıtı koyun (projelere dağıtılmaz).
- `evals/selftest.sh` puanlamanın kendisini sınar (yapay zekâ çağırmaz, CI'da koşar): örnek çözüm 100,
  boş çıktı en fazla 20 almalı; gerileme yakalanmalı; token ölçümü ve hafıza geri alma çalışmalı.
