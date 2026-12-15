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
