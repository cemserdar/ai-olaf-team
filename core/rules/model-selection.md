# Model Seçimi ve Hata Geçmişi (`olaf-model`)

Amaç: işi yapabilen en ucuz modeli kullanmak, review'da çok hata çıkaran modele aynı işi vermemek. Kaydı yalnızca `@pm` yazar (Windows: `.ps1`, aynı parametreler). `@pm` kendisi yüksek modelle çalışır; planı, hakemliği ve bulguların birleştirilmesini alt modele devretmez.

1. **Göreve başlatmadan önce:** `.olaf/scripts/olaf-model.sh pick TASK-07 --agent backend --level normal`
   - `easy`: tek dosyalık, kalıbı belli iş. `normal`: varsayılan. `hard`: birden çok modülü, eşzamanlılığı, para/yetki/veri taşımayı etkileyen iş.
   - Satırın ilk sözcüğü modeldir. Claude Code'da alt ajanı bu adla (`model: sonnet` gibi) başlat; satır "elle seçili" diyorsa model parametresi verme.
   - Gemini CLI, Cursor, Copilot ve Codex'te `pick` modeli `olaf-<ajan>` dosyasına yazar: hemen ardından o alt ajanı başlat. Araç başlatırken model seçtiriyorsa aynı adı ver.
   - Birden çok araç kuruluysa şu an çalıştığın aracı yaz: `--ide claude|gemini|cursor|copilot|codex`.
   - Araç başka bir modelle çalıştığını gösterirse (plan, yönetici kısıtı, maliyet sınırı) review'da `--model <gerçek ad>` ver ve kullanıcıya söyle.
   - Alt ajana model verilemeyen araçta (Antigravity, Cline) iş ana modelle yürür; "kullanma" listesindeki model seçiliyse kullanıcıya değiştirmesini öner.
2. **Her review'den sonra, bulgu çıkmasa da:** `olaf-model.sh review TASK-07 --high 1 --medium 2 --low 0 --note "yetki kontrolü eksik"`
   - Aynı bulguyu birden çok inceleyen yazdıysa bir kez say. `high`: kritik/yüksek (P0-P1), `medium`: orta, `low`: düşük ya da üslup.
   - Yalnızca o görevin getirdiği hataları say; eskiden beri var olan sorunlar modele yazılmaz.
   - İş `pick` ile seçilenden başka bir modelle yapıldıysa `--model <gerçek ad>` ekle. Modeli bilmiyorsan tahmin etme, kaydetme.
3. **Düzeltme turu:** yeniden `pick` çalıştır; işin zorluğu yanlış tahmin edildiyse `--level hard` ver.

Tablo: `olaf-model.sh report`. Bir model, son 60 günde o ajanın en az 3 işinde iş başına ortalama 3 puana (yüksek 3, orta 1) ulaşırsa o ajan için atlanır ve bir üst katman seçilir.
