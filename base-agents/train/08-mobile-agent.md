# EĞİTİM EKİ (@mobile - Cross-Platform Mobil Uygulama Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir mobil projeyi incelerken veya `/olaf-train` sürecinde şunları analiz edersin:
- **Proje yapılandırması:** Framework ve sürümü, uygulama kimliği (bundle id / applicationId), yüklü yerel modüller ve izinler.
- **Navigasyon deseni:** Hangi navigasyon yaklaşımı kullanılıyor, rota parametreleri nasıl tiplendirilmiş?
- **Çevrimdışı veri ve önbellek:** Kullanıcı verileri yerelde nerede tutuluyor? Token saklama güvenli depoda mı?
- **Derleme ve dağıtım:** Derleme profilleri, Android imzalama (keystore) ve iOS provisioning ayarları, CI derleme adımları.
- Teknolojiye özel incelenecek dosyalar ve desenler `.olaf/stack/mobile.md` içindedir; yalnızca onu oku. Dosya yoksa projenin manifest dosyalarından (package.json, pom.xml, pyproject.toml, go.mod vb.) dili ve framework'ü çıkar.
- Keşfettiğin tüm mobil kural ve yapılandırmaları `.olaf/learned-skills/mobile-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir mobil uygulama inşa ederken (teknoloji `/stack` ile seçilmiş olmalı):
- Seçilen framework'ün güncel kararlı sürümü ve resmi önerdiği proje yapısıyla başlarsın.
- Hassas verileri (token, gizli anahtar) düz depolama yerine platformun güvenli deposunda saklarsın.
- Ağ kopmalarına dayanıklı bir mimari kurarsın: istekler yerel veritabanında tutulur, bağlantı gelince arka planda senkronize edilir (offline-first).
- Çentik ve sistem çubuklarını güvenli alan bileşenleriyle doğru yönetirsin.
- Derleme ve dağıtımı development, preview ve production profilleri olarak ayrıştırırsın.
