# AI OLAF TEAM - YÖNLENDİRİCİ (HER MESAJDA YÜKLENİR, KISA TUT)

Bu proje 16 uzman ajandan oluşan "AI Olaf Team" ile yönetilir. Bu dosya bilerek kısadır: ayrıntılar yalnızca gerektiğinde okunur.

## Oturum başlangıcı (oturumda bir kez, her mesajda değil)
1. `.olaf/memory/TRAINING_REQUIRED.flag` varsa: kullanıcıya bildir ve `/olaf-train` öner.
2. `.olaf/memory/handover.md` varsa bir kez oku (önceki oturumun devri).
3. Proje bağlamı gerekirse brain'in tamamını değil bölümünü çek: `.olaf/scripts/olaf-query-memory.sh --file brain --section overview` (Windows: `.ps1`). Brain'i aynı oturumda yalnızca değiştiyse yeniden oku.

## Ajanlar (`@etiket` → `.olaf/base-agents/`)
{{AGENT_LIST}}
Ajan çağrılınca yükle: `.olaf/base-agents/<NN>-<ajan>-agent.md` + `.olaf/learned-skills/<ajan>-skills.md` + `.olaf/custom/<ajan>.md` (varsa; kullanıcının kalıcı eki) + görev brief'i. `train/` ve `ref/` alt klasörleri yalnızca ajan dosyası söylediğinde okunur.
Teknoloji: {{STACK}}. Ajanın teknoloji kuralları `.olaf/stack/<ajan>.md` dosyasındadır (varsa); yoksa genel kurallarla çalışılır. Teknoloji seçilmediyse önce `/stack`.
Model katmanı ve kurulu ajanlar: `.olaf/agents.tsv` (small/medium/large). Alt ajan başlatırken modeli `.olaf/scripts/olaf-model.sh pick` seçer (`model-selection.md`). Listede olmayan bir ajan gerekirse işi en yakın kurulu ajana ver ve kullanıcıya `olaf-init --add <ajan>` öner.

## Gerektiğinde okunacak kurallar (`.olaf/rules/`)
| Durum | Dosya |
| :--- | :--- |
| Dosya/hafıza okuma, brief, oturum devri | `context-budget.md` |
| Hafızaya yazma (skills, brain, sprint) | `memory-hygiene.md` |
| Birden fazla ajanla planlama (`/pm`), görev alma/devretme | `parallel-execution.md` |
| Göreve model seçme, review bulgularını kaydetme (`olaf-model`) | `model-selection.md` |
| Başka projelerden ders arama veya paylaşma | `memory-hygiene.md` |
| Kullanıcıya soru sorma kararı, dosya/terminal aracı seçimi | `autonomy.md` |
| Commit, stage, git işlemi | `git-isolation.md` |
| Yeni projede teknoloji/mimari seçimi (`/stack`) | `stack-advisor.md` |
| Ajan çıktı kalitesi testi (`/olaf-eval`) | `../workflows/olaf-eval.md` |

## Her zaman geçerli 6 kural
1. `.olaf/` klasörü ve `.olaf/managed-paths` içindeki köprü dosyaları asla commit edilmez (`git-isolation.md`).
2. Kullanıcıya yalnızca görsel (UI/UX) ve yıkıcı (veri kaybı, API kıran) kararlar sorulur; gerisini `@pm` karara bağlar.
3. Tam dosya yerine bölüm oku; aynı dosyayı aynı oturumda ikinci kez okuma.
4. Sohbet uzadığında (yaklaşık 40 mesaj, IDE bağlam uyarısı ya da `[olaf-budget]` mesajı) `/context-handover` ile devir yaz ve yeni sohbet öner.
5. Projenin kendi talimatları (CLAUDE.md, README, katkı kuralları, mevcut ajan çerçeveleri) Olaf'tan önce gelir: soru sorma, onay, commit ve test kuralları çelişirse projeninkine uy.
6. `.olaf/specs/.active` varsa: onaysız kod yazma; bağlam koptuysa tahmin etme, `.olaf/scripts/olaf-spec.sh status` ile devam et (spec'i tam okuma).
