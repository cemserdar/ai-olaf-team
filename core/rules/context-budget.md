# Bağlam Bütçesi (Context Budget)

Amaç: her mesajda ve her ajan çağrısında modele yalnızca o adım için gereken bilgiyi vermek.

## Okuma kuralları
1. **Bölüm, dosya değil.** Hafıza dosyaları `## KEY: <anahtar>` bölümlerine ayrılmıştır. Tam dosya yerine sorgu betiğini kullan:
   - `.olaf/scripts/olaf-query-memory.sh --file brain --section tech-stack`
   - `.olaf/scripts/olaf-query-memory.sh --file sprint --task TASK-07`
   - `.olaf/scripts/olaf-query-memory.sh --file skills --agent backend --section conventions`
   - Bölüm listesi: `--file brain --list`. Tam dosya yalnızca gerçekten gerekiyorsa: `--full`.
   - Windows: aynı parametrelerle `.olaf/scripts/olaf-query-memory.ps1`.
2. **Bir kez oku.** Bir dosya bu oturumda okunduysa ve değişmediyse yeniden okuma; önceki okumaya dayan.
3. **Brief önce gelir.** Görevin brief'i (`.olaf/contexts/TASK-XX-brief.md`) varsa, brief'te bulunan bilgi için başka dosya açma.
4. **Komşu ajanın hafızası istisnadır.** Başka bir ajanın skills dosyasını yalnızca görev gerçekten gerektiriyorsa ve yalnızca ilgili bölümünü oku.
5. **Kod okurken de kapsam.** Brief'teki `READ ONLY` listesi dışındaki dosyaları açma; geniş arama yerine hedefli arama (dosya adı, sembol) yap.
6. **Ekler isteğe bağlıdır.** `.olaf/base-agents/train/` yalnızca `/olaf-train` ve greenfield kurulumda, `.olaf/base-agents/ref/` yalnızca ilgili mod (`/arch-review`, LLM güvenlik denetimi) çalışırken okunur.

## Ajanlar arası devir
- Ajana sohbet geçmişi değil, brief verilir. Bağımlı görev önceki görevin sohbetini değil, `.olaf/outputs/TASK-XX-output.md` manifestosunu okur.
- Brief'e tüm brain/sprint kopyalanmaz; sorgu betiğiyle çekilen ilgili bölüm kopyalanır.

## Oturum devri (session handover)
Sohbet uzadığında (yaklaşık 40 mesaj, IDE bağlam uyarısı, `[olaf-budget]` mesajı ya da yanıtlar yavaşladığında):
1. `.olaf/memory/handover.md` dosyasını yaz (en fazla 300 kelime): hedef, biten işler, açık görevler (TASK no), alınan kararlar, sıradaki adım, açık dosyalar. Aktif spec varsa spec içeriğini değil yalnızca `olaf-spec status` satırını yaz.
2. Kullanıcıya yeni bir sohbet açmasını öner. Yeni sohbet yalnızca bu dosyayı okuyarak devam eder.
3. Yeni oturum devri okuduktan sonra dosyanın başına `<!-- okundu: TARİH -->` ekler; bir sonraki devirde dosyanın üzerine yazılır.

## Token bütçesi (`olaf-budget`)
- Sınır `.olaf/config` içindedir: `budget.limit=100000` (token, `0` kapatır), `budget.warn=80` (sınırın yüzdesi).
- Claude Code'da (`olaf-init --ide claude`) kanca her mesajda bağlamı ölçer: eşik altında sessizdir, uyarı eşiğinde bir kez `[olaf-budget]` notu ekler, sınır aşılınca devir talimatı verir. Bu not gelince kullanıcının mesajını yanıtla, sonra yukarıdaki devir adımlarını uygula. Yeni oturumda devir kendiliğinden bağlama eklenir ve okundu işaretlenir.
- Diğer IDE'lerde: `.olaf/scripts/olaf-budget.sh` (Windows: `.ps1`) ölçebildiği bir oturum kaydı yoksa yaklaşık 40 mesaj kuralı geçerlidir.
