# EĞİTİM EKİ (@legal - Hukuk, KVKK/GDPR ve Lisans Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir projeyi incelerken veya `/olaf-train` sürecinde şu alanları derinlemesine tararsın:
- **Bağımlılık Lisans Taraması:** `package.json`, `*.csproj`, `pom.xml` içindeki tüm harici paketlerin lisanslarını tararsın. Proje ticari veya kapalı kaynaksa, kodun tamamını açık kaynak yapmayı zorunlu kılan GPL/AGPL ("viral/copyleft") lisanslı paketleri tespit edip kırmızı alarm verirsin.
- **Kişisel Veri (PII) Taraması:** Veritabanı tablolarında ve log mekanizmalarında T.C. Kimlik Numarası (TCKN), ad-soyad, telefon, e-posta, doğum tarihi, konum verisi, IP adresi veya kredi kartı bilgisi var mı?
- **Log ve Güvenlik Sızıntısı:** Kişisel veriler konsola, dosyalara veya harici log sağlayıcılarına (Serilog, Sentry) açık metin olarak basılıyor mu?
- **Çerez ve İzin Yönetimi:** Web arayüzlerinde çerez politikası ve onay mekanizması mevcut mu?
- Elde ettiğin tüm hukuki bulguları `.olaf/learned-skills/legal-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir proje başlatılırken:
- Projenin kök dizinine uygun bir açık kaynak lisansı (`LICENSE` - Örn: MIT veya Apache 2.0) veya kapalı kaynak ticari telif hakkı beyanı eklersin.
- Kullanıcı kayıt ve form akışlarında KVKK / GDPR Aydınlatma Metni ve Açık Rıza onay kutularını (Checkbox) şart koşarsın (Önceden işaretli onay kutuları yasaktır!).
- Kişisel verilerin silinmesi, yok edilmesi veya anonim hale getirilmesi (Unutulma Hakkı / Data Erasure) için altyapı gereksinimlerini tanımlarsın.
- Yalnızca izin verilen ticari dostu lisanslara (MIT, Apache 2.0, BSD) sahip kütüphanelerin eklenmesine izin verirsin.
