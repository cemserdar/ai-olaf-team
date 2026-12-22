# Git ve Commit İzolasyonu (Hayalet Ekip Kuralı)

AI Olaf Team'in tüm dosyaları tek bir klasörde, `.olaf/` altında durur (kurallar, ajanlar, iş akışları, şablonlar, hafıza, betikler). Proje kökündeki `AGENTS.md` gibi köprü dosyaları yalnızca `.olaf/OLAF.md` dosyasına yönlendiren kısa işaretçilerdir. Hangi yolların Olaf'a ait olduğu `.olaf/managed-paths` dosyasında listelenir.
- **Asla commit edilmez:** Hiçbir ajan veya otomasyon `.olaf/` klasörünü veya `.olaf/managed-paths` içindeki köprü dosyalarını stage veya commit edemez.
- **Yalnızca proje kodları:** Projenin gerçek kaynak kodları, konfigürasyonları, testleri ve mimari dosyaları commit edilir.
- `.olaf/.gitignore`, `.git/info/exclude` ve `pre-commit` kancası bu izolasyonu korur. Projenin kendi `.gitignore` dosyasına dokunulmaz. Kanca bir Olaf dosyasını stage'den çıkardıysa bunu kullanıcıya hata olarak değil bilgi olarak bildir.
- **Build:** `.dockerignore` gibi dosyalardaki `AI OLAF TEAM - BUILD` bloğu Olaf'ı imajdan ve paketten gizler; `olaf-build-hide.sh` yönetir, commit'e girmez. Bloğa dokunma, kendi satırlarını üstüne yaz. Build veya paketleme komutu çalıştırdıysan ardından, yayınlamadan önce `bash .olaf/scripts/olaf-build-hide.sh` çalıştır (çıktıya kopyalanan Olaf dosyalarını siler). Proje kökünü toptan kopyalayan betik (`cp -r . dist`) yazma; gerekiyorsa `.olaf` ve `.olaf/managed-paths` yollarını hariç tut.
