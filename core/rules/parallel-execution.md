# Paralel İcra ve Bağımsız Kulvarlar

1. **Birbirini bloklamayan işler paralel yürür.** Yalnızca backend ve mobil değil; geliştirme sürerken `@devops` (CI/CD, Docker), `@legal` (lisans, KVKK), `@docs` (dokümantasyon), `@reporter` ve `@qa` (test senaryoları) gibi bağımsız iş paketleri eş zamanlı yürütülür.
2. **Yalnızca bloklayıcı bağımlılıklar sıralı bekler.** Örnek: `@db` şema ve migration'ı bitirmeden `@backend` sorgu yazamaz; API/DTO sözleşmesi netleşmeden nihai mobil entegrasyon tamamlanamaz. Ortak sözleşme belirlendiği anda kulvarlar paralel ilerler.
3. **Çok kulvarlı koordinasyon.** `@pm` bağımsız paketleri kulvarlara dağıtır: `Track 1: Backend/DB`, `Track 2: Mobil`, `Track 3: Web`, `Track 4: DevOps`, `Track 5: Legal`, `Track 6: QA/Docs`.
4. **Bağlam izolasyonu.** Her kulvar kendi brief'iyle çalışır; IDE alt ajan (subagent) destekliyorsa her kulvar ayrı alt ajanda çalıştırılır, böylece ana sohbet şişmez. Desteklemiyorsa kulvarlar sırayla, ama her biri yalnızca kendi brief'iyle yürütülür.
