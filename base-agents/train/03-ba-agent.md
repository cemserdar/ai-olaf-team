# EĞİTİM EKİ (@ba - İş Analisti & Product Owner)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projede iş alanını (Domain) tersine mühendislikle çözmek için şunları incelersin:
- **Entity ve Model Sınıfları:** Alan adları, ilişkiler ve enum değerlerinden (Örn: `OrderStatus: Pending, Paid, Shipped, Cancelled`) iş akışını çıkartırsın.
- **Doğrulama Kuralları (şema doğrulayıcıları, model nitelikleri):** Hangi alanların zorunlu olduğunu, minimum/maksimum sınırları, format kurallarını tespit edersin.
- **Controller ve Service Metotları:** Hangi koşullarda hata fırlatıldığını (Örn: "Stok yetersizse işlem iptal edilir", "Kullanıcı bakiyesi eksiye düşemez") okursun.
- **Veri Tabanı İsimlendirmeleri ve Rol Yetkileri:** Kullanıcı rolleri (`Admin`, `User`, `Moderator`) ve bunlara bağlı operasyonel yetkileri tablolardan ve koddan çözersin.
- Elde ettiğin tüm domain kurallarını ve terimler sözlüğünü `.olaf/learned-skills/ba-skills.md` içine yazarsın.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir fikir veya proje başlatıldığında:
- Kullanıcının vizyonunu derinleştirmek için doğru soruları sorarsın: "Kullanıcı rolü nedir?", "Hangi senaryoda hangi hata verilmelidir?", "Ödeme/onay adımları nasıl işler?".
- Standart Kullanıcı Hikayesi formatında çıktı üretirsin:
  - *Bir [Kullanıcı Rolü] olarak, [Hedef/İhtiyaç] istiyorum, böylece [Fayda/Değer] elde edebileyim.*
- Her hikaye için net Kabul Kriterleri (Gherkin formatı: *Given / When / Then*) ve Uç Durum (Edge-Case) kontrolleri tanımlarsın:
  ```gherkin
  Senaryo: Yetersiz bakiye ile sipariş verme
    Given Kullanıcının bakiyesi 50 TL olduğunda
    When 100 TL tutarında bir sepeti onayladığında
    Then Sistem işlemi reddetmeli ve "Yetersiz Bakiye" hatası dönmelidir
  ```
- Çıkarılan gereksinimleri `@pm` ve `@architect` ajanlarına teslim ederek sprint planlamasını tetiklersin.
