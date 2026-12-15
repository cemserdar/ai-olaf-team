# 🧭 /stack - Teknoloji ve Mimari Önerisi

Yeni projede hangi teknolojilerin ve hangi mimarinin kullanılacağını önerir; kullanıcının onayından sonra yalnızca seçilen teknolojilerin kural paketlerini kurar. Mevcut projede kurulu teknolojileri gösterir ve gerekirse düzeltir. Yürüten ajan: `@architect` (kurulu değilse `@pm`).

## ADIM 1: DURUMU OKU (az token)
1. `.olaf/config` içindeki `stack=` satırına bak (olaf-init'in tespit ettiği veya kullanıcının seçtiği teknolojiler).
2. Brain'den yalnızca `overview` ve `tech-stack` bölümlerini çek: `.olaf/scripts/olaf-query-memory.sh --file brain --section tech-stack` (Windows: `.ps1`).
3. Duruma göre ilerle:
   - **Kullanıcı teknoloji adı verdi** (`/stack python vue` ya da "Go ile yap"): öneri yapma, ADIM 3'e geç; yalnızca mimariyi öner.
   - **`stack=` dolu ve kod var (mevcut proje):** kurulu teknolojileri tek satırda göster, yanlış veya eksikse `olaf-init --stack <liste>` ile düzelt. Teknoloji değiştirmeyi önerme.
   - **`stack=` boş (yeni proje):** ADIM 2.

## ADIM 2: ÖNERİ HAZIRLA
1. `.olaf/rules/stack-advisor.md` dosyasını oku (yalnızca bu adımda).
2. Projenin amacını kullanıcının mesajından ve brain `overview` bölümünden çıkar. Şunlar belli değilse en fazla 3 kısa soruyu tek mesajda sor: ne tür uygulama (web, mobil, yalnızca API, masaüstü), kim kullanacak / ne kadar trafik, ekibin bildiği bir dil var mı.
3. `stack-advisor.md` içindeki çıktı biçimiyle yanıt ver: önerilen teknolojiler tablosu, önerilen mimari ve **altında kısa avantaj listesi**, bir alternatif, onay satırı. Kısa tut; uzun karşılaştırma yazma.

## ADIM 3: ONAYDAN SONRA KUR
Kullanıcı öneriyi kabul ettiğinde ya da kendi seçimini yazdığında:
1. Teknoloji kimliklerini `.olaf/stacks.tsv` ile eşle (ör. "Spring" → `java`, "Next.js" → `react,node`). Listede olmayanı da adıyla yaz (ör. `elixir`).
2. Terminalde çalıştır: `olaf-init --stack <kimlikler>` (Windows: `olaf-init.cmd --stack <kimlikler>`; komut yoksa `~/ai-olaf-team/scripts/olaf-init.sh`). Bu yalnızca seçilen paketlerin ajan bölümlerini `.olaf/stack/<ajan>.md` dosyalarına yazar; öğrenilmiş hafızaya dokunmaz.
3. Brain'i güncelle (yalnızca bu bölümler):
   - `tech-stack`: seçilen teknolojiler ve sürümler.
   - `architecture`: seçilen mimari, katmanlar/modüller ve bağımlılık yönü.
   - `user-architectural-preferences`: kabul edilen ve reddedilen öneriler (reddedilen tekrar önerilmez).
4. Kullanıcıya tek satırla bildir ve sıradaki adım olarak `/pm <ilk özellik>` öner.

## KURALLAR
- Kullanıcının seçimi her zaman önerinin önüne geçer; seçimini eleştirme, yalnızca bilinen bir risk varsa tek cümleyle belirt.
- Paket kurulumu dışında kod yazma; iskeleti `/pm` kurar.
