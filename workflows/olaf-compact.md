# 🗜️ /olaf-compact - Hafızayı Sıkıştır ve Bütçeye İndir

Bu iş akışı `.olaf/` hafıza dosyalarını boyut bütçesine (`.olaf/rules/memory-hygiene.md`) geri indirir. Bilgi kaybetmeden tekrarı, eskimiş bilgiyi ve biten görevleri ayıklar; böylece her ajan çağrısı daha az token harcar.

---

## Ne zaman çalıştırılır?
- `olaf-token-report` bir dosya için ⚠️ gösterdiğinde.
- Her sprint kapanışında (`@pm` kapanış adımının parçası olarak).
- Kullanıcı "hafızayı temizle", "sıkıştır" veya "/olaf-compact" dediğinde.

## Adımlar
1. **Ölç:** `.olaf/scripts/olaf-token-report.sh` (Windows: `.ps1`) çalıştır; bütçeyi aşan dosyaları listele.
2. **Sprint arşivi:** `.olaf/memory/active-sprint.md` içindeki "Tamamlandı" satırlarını `.olaf/memory/archive/sprint-YYYY-MM.md` dosyasının sonuna taşı. Aktif dosyada yalnızca açık görevler kalsın.
3. **Skills sıkıştırma:** Bütçeyi aşan her `.olaf/learned-skills/<ajan>-skills.md` için, dosyayı bir kez oku ve yeniden yaz:
   - Aynı kuralın tekrarlarını tek satıra indir; çelişen satırlarda en yeni olanı tut.
   - Örnek kod, uzun açıklama ve tarihçe cümlelerini çıkar; yalnızca kural kalsın.
   - `## KEY:` başlıklarını ve `<!-- updated: -->` satırlarını koru, tarihi bugüne güncelle.
   - Çıkarılan ama ileride lazım olabilecek ayrıntıyı `.olaf/memory/archive/<ajan>-notes.md` dosyasına taşı.
4. **Brain sıkıştırma:** `project-brain.md` için aynı kuralları uygula. Kod tabanından her zaman yeniden okunabilecek bilgileri (uzun klasör ağacı, tüm endpoint listesi) kısa özet ve dosya yoluna indir.
5. **Spec arşivi:** `.olaf/scripts/olaf-spec.sh archive` kapatılmış (`doğrulandı`) spec'leri `.olaf/specs/archive/` altına taşır. Açık spec'lere dokunma.
6. **Devir temizliği:** `.olaf/memory/handover.md` okunmuş (`<!-- okundu: -->`) ve 7 günden eskiyse sil.
7. **Doğrula:** Raporu tekrar çalıştır; hâlâ aşım varsa kullanıcıya hangi dosyanın neden büyük kaldığını tek cümleyle bildir.

## Kurallar
- Arşiv dosyaları (`.olaf/memory/archive/`) hiçbir ajan tarafından rutin olarak okunmaz; yalnızca kullanıcı veya `@reporter` geçmiş istediğinde okunur.
- Sıkıştırma bilgi silmez, taşır. Emin olmadığın satırı arşive taşı, silme.
