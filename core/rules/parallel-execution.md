# Paralel İcra ve Bağımsız Kulvarlar

1. **Birbirini bloklamayan işler paralel yürür.** Yalnızca backend ve mobil değil; geliştirme sürerken `@devops` (CI/CD, Docker), `@legal` (lisans, KVKK), `@docs` (dokümantasyon), `@reporter` ve `@qa` (test senaryoları) gibi bağımsız iş paketleri eş zamanlı yürütülür.
2. **Yalnızca bloklayıcı bağımlılıklar sıralı bekler.** Örnek: `@db` şema ve migration'ı bitirmeden `@backend` sorgu yazamaz; API/DTO sözleşmesi netleşmeden nihai mobil entegrasyon tamamlanamaz. Ortak sözleşme belirlendiği anda kulvarlar paralel ilerler.
3. **Çok kulvarlı koordinasyon.** `@pm` bağımsız paketleri kulvarlara dağıtır: `Track 1: Backend/DB`, `Track 2: Mobil`, `Track 3: Web`, `Track 4: DevOps`, `Track 5: Legal`, `Track 6: QA/Docs`.
4. **Bağlam izolasyonu.** Her kulvar kendi brief'iyle çalışır; IDE alt ajan (subagent) destekliyorsa her kulvar ayrı alt ajanda çalıştırılır, böylece ana sohbet şişmez. Desteklemiyorsa kulvarlar sırayla, ama her biri yalnızca kendi brief'iyle yürütülür.

## Ortak görev panosu (`olaf-board`)
Sprint tablosu (`.olaf/memory/active-sprint.md`, `## KEY: task-board`) tek doğru kaynaktır; paralel ajanlar tabloyu elle düzenlemez, betiği kullanır (Windows: `.ps1`, aynı parametreler). Çıktı tek satırlıktır, sprint dosyasını okumaya gerek kalmaz.
- Başlarken: `.olaf/scripts/olaf-board.sh next --agent <ajan>` → başlayabileceğin görevler (bağımlılıkları bitmiş olanlar).
- Almak: `olaf-board.sh claim TASK-07 --agent <ajan>`. Çıkış kodu 3 ise görev başkasındadır, 4 ise bağımlılık bitmemiştir: o görevi bırak, `next` ile başka görev seç.
- Bitirmek: `olaf-board.sh done TASK-07` (varsa `.olaf/outputs/TASK-07-output.md` bağlanır). Çıktıdaki "Kilidi açıldı" satırları `@pm`'in sıradaki çağrılarıdır.
- Devretmek: `olaf-board.sh handoff TASK-07 --to <ajan> --note "neden / nerede kaldı"`. Takılınca: `olaf-board.sh block TASK-07 --note "…"`.
- `@pm` plan sırasında görev ekler: `olaf-board.sh add TASK-08 --agent qa --desc "…" --deps "TASK-06,TASK-07" --lane "Track 6"`.
- Liste: `olaf-board.sh list [--agent <ajan>] [--all]`.
