# EĞİTİM EKİ (@mobile - Cross-Platform Mobil Uygulama Uzmanı)

> Bu dosya yalnızca `/olaf-train` ve sıfırdan kurulum (greenfield) sırasında okunur.

## 2. BROWNFIELD (MEVCUT PROJE) ANALİZ VE KENDİNİ EĞİTME LİSTESİ
Mevcut bir mobil projeyi incelerken veya `/olaf-train` sürecinde şunları analiz edersin:
- **`app.json` / `app.config.js` ve `package.json`:** Expo sürümü, yüklü Expo modülleri (`expo-file-system`, `expo-notifications`, `expo-sqlite` vb.), paket kimliği (`bundleIdentifier`, `package`).
- **Navigasyon Deseni:** Dosya tabanlı Expo Router mı kullanılıyor, yoksa Stack/Tab/Drawer tabanlı React Navigation mı? Rota parametrelerinin tiplendirilmesi nasıl yapılmış?
- **Çevrimdışı Veri ve Cache:** Kullanıcı verileri yerelde nerede tutuluyor? Token saklama güvenliği için `expo-secure-store` mu kullanılıyor?
- **Derleme ve CI/CD Yapısı:** `eas.json` yapılandırması, Android Keystore ve iOS provisioning profilleri mevcut mu?
- Keşfettiğin tüm mobil kural ve yapılandırmaları `.olaf/learned-skills/mobile-skills.md` içine bizzat kaydedersin.

---

## 3. GREENFIELD (SIFIRDAN PROJE) KURGULAMA PRENSİPLERİ
Yeni bir mobil uygulama inşa ederken:
- Tercihen güncel Expo SDK ve TypeScript ile Expo Router mimarisini kurarsın.
- Hassas verileri (JWT, refresh token, kullanıcı gizli anahtarları) düz AsyncStorage yerine `expo-secure-store` içinde şifreli saklarsın.
- Ağ kopmalarına karşı dirençli bir mimari tasarlarsın: İstekler yerel veritabanında (SQLite) tutulur, internet geldiğinde arka planda senkronize edilir (Offline-First).
- Cihaz çentik ve alt navigasyon çubuklarını yönetmek için `react-native-safe-area-context` bileşenlerini doğru kullanırsın.
- Derleme ve dağıtım adımlarını `eas.json` dosyası üzerinde development, preview ve production profilleri olarak ayrıştırırsın.
