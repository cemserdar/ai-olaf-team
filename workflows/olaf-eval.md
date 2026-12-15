# 🧪 /olaf-eval — Ajan Çıktı Kalitesi Testi

Olaf ajanlarının ne kadar iyi iş çıkardığını ölçer. Sabit görevler, projenin içinde ayrı bir örnek
projede (`.olaf/evals/work/<görev>/`) **şu an kullanılan yapay zekâ ile** yapılır; puanlama otomatiktir,
sonuç bir önceki çalıştırmayla karşılaştırılır. API anahtarı veya ek kurulum gerekmez (bash, git, node yeterli).

Ne zaman: Olaf güncellendikten sonra (`olaf-update`), ajan dosyaları veya modeller değiştirildikten sonra,
ya da kullanıcı "kalite testi", "ajanları test et", "/olaf-eval" dediğinde. `@pm` de bu durumlarda önerebilir.

## Kullanım

```text
/olaf-eval                      # tüm görevler
/olaf-eval fix-overdue-bug      # tek görev (birden fazlası boşlukla)
```

Komutlar (Windows PowerShell'de `.olaf/evals/olaf-eval.ps1` aynı parametrelerle):

```bash
.olaf/evals/olaf-eval.sh list
.olaf/evals/olaf-eval.sh start <görev> [--new] [--label "<araç / model>"]
.olaf/evals/olaf-eval.sh score <görev> [--tokens N]
.olaf/evals/olaf-eval.sh report
```

## Adımlar

1. `list` ile görevleri al. Kullanıcı görev adı yazdıysa yalnızca onları çalıştır.
2. Her görev için sırayla (aynı anda değil):
   1. `start <görev>` çalıştır. **İlk görevde** `--new --label "<araç> / <model>"` ekle (ör. `"Claude Code / claude-opus-5-5"`,
      `"Antigravity / gemini-3-pro"`, `"Cursor / gpt-5"`). Bilmiyorsan aracın adını yaz.
   2. Çıktıdaki **GÖREV METNİ**'ni, kullanıcı sana bu isteği yazmış gibi uygula. Görev `/pm` ile başlıyorsa
      `/pm` iş akışını, `@ajan` ile başlıyorsa o ajanı her zamanki Olaf protokolüyle (`.olaf/OLAF.md`) kullan;
      alt ajan çalıştırabiliyorsan normalde nasıl yapıyorsan öyle yap. Ek kolaylık veya kısaltma yapma:
      ölçülen, ekibin normal çalışma biçimidir.
   3. Kodu **yalnızca** çıktıda yazan örnek proje klasöründe değiştir ve testleri orada çalıştır
      (ör. `cd .olaf/evals/work/<görev> && npm test`). Gerçek projeye dokunma.
   4. `.olaf/evals/tasks/`, `hidden/` ve diğer görevlerin klasörlerini **okuma**: gizli testler orada,
      okumak sonucu geçersiz kılar.
   5. Bitince kullanıcıya vereceğin son yanıtı (ne yaptın, ne buldun) çıktıdaki **son yanıt dosyasına** yaz.
   6. `score <görev>` çalıştır. Claude Code'da token sayısı kayıtlardan kendiliğinden ölçülür. Başka bir araçta,
      araç bu görev için harcanan token'ı gösteriyorsa `--tokens N` ile ver; göstermiyorsa boş bırak (raporda "?" görünür).
      Puanlama, görev sırasında proje hafızasına (`.olaf/memory`, `learned-skills`) yazılanları geri alır.
3. Tüm görevler bitince `report` çalıştır ve tabloyu kullanıcıya göster. Kısaca yorumla:
   - Ortalama puan ve geçmeyen kontroller (hangi ajanın hangi konuda zayıf kaldığı).
   - Önceki çalıştırmaya göre düşüş (`KALİTE DÜŞTÜ`) veya token artışı varsa nedenini tahmin et
     (Olaf sürümü, model veya etiket değişmiş mi; `history` ile bak).
4. İş bitince `clean` ile örnek proje kopyalarını sil (sonuçlar `.olaf/evals/results/` içinde kalır).

## Notlar

- Görevler ve puanlar: giriş ekranı (`/pm`, ekip), hata düzeltme (`@backend`), güvenlik incelemesi (`@security`),
  API dokümanı (`@docs`). Her biri 100 puan; ayrıntı `.olaf/evals/README.md`.
- Yapay zekâ çıktısı her çalıştırmada biraz değişir. 5-10 puanlık oynama normaldir; karar için aynı araç ve modelle
  iki çalıştırmanın ortalamasına bakın. Farklı projelerdeki sonuçlar doğrudan karşılaştırılmamalı (öğrenilmiş bilgiler farklı).
- Örnek proje Node.js ile yazılmıştır; projenin teknolojisinden bağımsızdır ve ajanların genel kalitesini ölçer.
