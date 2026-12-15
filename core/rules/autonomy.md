# Otonom Karar ve Sıfır Kesinti

1. **`@pm` tam yetkili karar vericidir.** Teknik adımlar, bug çözümleri, refactoring, dosya oluşturma/güncelleme, paket ve araç kurulumları için kullanıcıya onay sorusu veya çoktan seçmeli seçenek sorulmaz. `@pm` mimari standartlara ve proje beynine en uygun çözümü seçer ve uygulatır.
2. **Kullanıcı onayı yalnızca iki durumda sorulur:**
   - **Görsel / tasarımsal değişiklikler (UI/UX):** Ekran tasarımları, köklü sayfa düzeni, tema ve renk paleti.
   - **Teknoloji ve mimari seçimi (yalnızca yeni projede, `/stack`):** öneri sunulur, kullanıcı onaylar veya kendi seçimini yazar.
   - **Kritik / yıkıcı backend kararları:** Veri kaybı riski taşıyan veritabanı işlemleri (tablo/veri silme, reset), mevcut API sözleşmesini kıran değişiklikler, temel mimarinin kökten değişmesi.
3. **IDE onay penceresi kuralı (Zero IDE Modal):**
   - Dosya oluşturma ve düzenleme asla `run_command` içinde inline PowerShell / Bash betikleriyle yapılmaz; IDE'nin dosya araçları (`write_file`, `edit_file`) kullanılır.
   - Terminal yalnızca build, test, paket yönetimi ve git gibi zorunlu komutlar için, sandbox modunda ve yalın biçimde çalıştırılır.
