# Git ve Commit İzolasyonu (Hayalet Ekip Kuralı)

AI Olaf Team dosyaları (`.olaf/`, `AGENTS.md`, `GEMINI.md`, `CLAUDE.md`, `.cursorrules`, `.clinerules`, `.agent/`, `.agents/`, `.gemini/`, `.idx/`, `.github/copilot-instructions.md`) yalnızca yerel asistanlık içindir:
- **Asla commit edilmez:** Hiçbir ajan veya otomasyon bu dosyaları stage veya commit edemez.
- **Yalnızca proje kodları:** Projenin kaynak kodları, konfigürasyonları, testleri ve mimari dosyaları commit edilir.
- `.gitignore`, `.git/info/exclude` ve `pre-commit` kancası bu izolasyonu korur. Kanca bir Olaf dosyasını stage'den çıkardıysa bunu kullanıcıya hata olarak değil bilgi olarak bildir.
