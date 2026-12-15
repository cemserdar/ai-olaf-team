# Hafıza Hijyeni ve Boyut Bütçesi

Hafıza dosyaları her okunduğunda token harcar; büyüdükçe her ajan çağrısı pahalanır.

## Boyut bütçesi
| Dosya | Üst sınır |
| :--- | :--- |
| `.olaf/memory/project-brain.md` | 6 KB |
| `.olaf/memory/active-sprint.md` | 4 KB |
| `.olaf/learned-skills/<ajan>-skills.md` | 4 KB (her biri) |
| `.olaf/memory/handover.md` | 300 kelime |

Sınır aşıldığında `/olaf-compact` çalıştırılır. Boyutları görmek için: `.olaf/scripts/olaf-token-report.sh` (Windows: `.ps1`).

## Yazma kuralları
1. **Ekleme değil güncelleme.** Var olan bir kuralı değiştiriyorsan eski satırı düzelt; altına yeni bir satır ekleme.
2. **Kısa ve kesin.** "Servisler Scoped kaydedilir" yeterli; açıklama, örnek kod ve tarihçe yazma.
3. **Bölüm başlıklarını koru.** `## KEY: <anahtar>` satırlarını silme veya yeniden adlandırma; seçici sorgu bunlara bağlıdır. Güncellediğin bölümün altındaki `<!-- updated: YYYY-MM-DD -->` tarihini yenile.
4. **Biten görevler arşive.** Sprint tablosunda "Tamamlandı" olan satırlar `.olaf/memory/archive/sprint-YYYY-MM.md` dosyasına taşınır; aktif dosyada yalnızca açık görevler kalır.
5. **Yer tutucu bırakma.** Eğitim sonrası `{{...}}` yer tutucuları ve "Örn:" satırları silinir; bilinmeyen alan `-` olarak kalır.

## Projeler arası ortak bilgi (`olaf-knowledge`)
Proje kapansa da kalması gereken, başka projelerde de geçerli dersler kullanıcının ana klasöründe tutulur (`~/.olaf/knowledge/<konu>.md`), projenin `.olaf/` klasöründe değil. Betik: `.olaf/scripts/olaf-knowledge.sh` (Windows: `.ps1`).
- **Okuma (ucuz):** Yeni bir teknoloji, kütüphane veya hata türüyle karşılaşınca önce `olaf-knowledge.sh search <kelimeler>` çalıştır; sonuç tek satırlık özettir. Yalnızca işine yarayan bölümü `olaf-knowledge.sh get <konu> <anahtar>` ile oku. Dosyaları doğrudan açma.
- **Yazma:** Yalnızca projeye özel olmayan, tekrar kullanılabilir dersleri yaz (sürüm tuzakları, kütüphane kalıpları, çözülmüş zor hatalar). Proje adı, gizli bilgi, müşteri verisi yazma.
  - `olaf-knowledge.sh add <konu> <anahtar> --text "- kısa kural" [--tags a,b]` (aynı anahtar güncellenir, kopya oluşmaz)
  - `olaf-knowledge.sh promote <ajan> <bölüm>`: projedeki skills bölümünü ortak bilgiye kopyalar.
- Konu adı teknolojidir (`flutter`, `dotnet`, `postgres`); anahtar kısa ve kebab-case'dir.
