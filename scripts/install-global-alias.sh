#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - GLOBAL ALIAS VE ÇALIŞTIRMA KURULUM BETİĞİ
# ==============================================================================
# Bu betik, 'olaf-init', 'olaf-update', 'olaf-status', 'olaf-doctor' ve 'olaf-ui' komutlarını sistem genelinde (~/.local/bin, ~/.bashrc ve
# ~/.zshrc) tanımlayarak herhangi bir klasörden tek kelimeyle çağrılmasını sağlar.
# ==============================================================================

set -e

COLOR_RESET="\033[0m"
COLOR_BOLD="\033[1m"
COLOR_CYAN="\033[36m"
COLOR_GREEN="\033[32m"
COLOR_YELLOW="\033[33m"
COLOR_BLUE="\033[34m"

echo -e "${COLOR_CYAN}${COLOR_BOLD}"
echo "=========================================================================="
echo "    🔗 AI OLAF TEAM - GLOBAL KOMUT KURULUM SİHİRBAZI                     "
echo "=========================================================================="
echo -e "${COLOR_RESET}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo -e "${COLOR_GREEN}✓ AI Olaf Team Repo Yolu:${COLOR_RESET} $REPO_DIR"

# 1. ~/.local/bin İÇİNE ÇALIŞTIRILABİLİR WRAPPER'LAR OLUŞTUR (olaf-init, olaf-update, olaf-status, olaf-doctor, olaf-ui)
mkdir -p "$HOME/.local/bin"
for pair in "olaf-init:olaf-init.sh" "olaf-update:olaf-update.sh" "olaf-status:olaf-status.sh" "olaf-doctor:olaf-doctor.sh" "olaf-ui:olaf-ui.sh"; do
    cmd="${pair%%:*}"
    target="${pair#*:}"
    WRAPPER_PATH="$HOME/.local/bin/$cmd"
    # Eski kurulumda olaf-update, olaf-init'e sembolik bağdı; üzerine yazmadan önce kaldır
    rm -f -- "$WRAPPER_PATH"
    cat << EOF > "$WRAPPER_PATH"
#!/usr/bin/env bash
export AI_OLAF_TEAM_DIR="$REPO_DIR"
exec bash "$REPO_DIR/scripts/$target" "\$@"
EOF
    chmod +x "$WRAPPER_PATH"
    echo -e "${COLOR_GREEN}✓ Çalıştırıcı oluşturuldu:${COLOR_RESET} $WRAPPER_PATH"
done

# 2. SHELL PROFİLLERİNE (BASH & ZSH) ALIAS VE ORTAM DEĞİŞKENİ EKLE
CONFIG_SNIPPET=$(cat << EOF

# >>> AI OLAF TEAM GLOBAL INTEGRATION >>>
export AI_OLAF_TEAM_DIR="$REPO_DIR"
export PATH="\$HOME/.local/bin:\$PATH"
alias olaf-init="bash \$AI_OLAF_TEAM_DIR/scripts/olaf-init.sh"
alias olaf-update="bash \$AI_OLAF_TEAM_DIR/scripts/olaf-update.sh"
alias olaf-status="bash \$AI_OLAF_TEAM_DIR/scripts/olaf-status.sh"
alias olaf-doctor="bash \$AI_OLAF_TEAM_DIR/scripts/olaf-doctor.sh"
alias olaf-ui="bash \$AI_OLAF_TEAM_DIR/scripts/olaf-ui.sh"
# <<< AI OLAF TEAM GLOBAL INTEGRATION <<<
EOF
)

# Profil dosyasındaki eski Olaf bloğunu kaldırıp güncelini ekler
upsert_profile() {
    local rc="$1"
    if grep -q "AI OLAF TEAM GLOBAL INTEGRATION" "$rc"; then
        awk '/^# >>> AI OLAF TEAM GLOBAL INTEGRATION >>>/{skip=1; next}
             skip && /^# <<< AI OLAF TEAM GLOBAL INTEGRATION <<</{skip=0; next}
             !skip{print}' "$rc" > "$rc.olaf-tmp"
        # Sondaki boş satırları kırp (her çalıştırmada boş satır birikmesin)
        awk '{lines[NR]=$0} END {n=NR; while (n>0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i=1;i<=n;i++) print lines[i]}' \
            "$rc.olaf-tmp" > "$rc"
        rm -f "$rc.olaf-tmp"
        echo "$CONFIG_SNIPPET" >> "$rc"
        echo -e "${COLOR_GREEN}✓ $rc içindeki Olaf tanımları güncellendi (olaf-init, olaf-update, olaf-status, olaf-doctor, olaf-ui).${COLOR_RESET}"
    else
        echo "$CONFIG_SNIPPET" >> "$rc"
        echo -e "${COLOR_GREEN}✓ $rc dosyasına olaf-init, olaf-update, olaf-status, olaf-doctor, olaf-ui ve PATH eklendi.${COLOR_RESET}"
    fi
}

# Profil dosyalarının varlığını garantiye al (macOS / Linux uyumluluğu)
if [ ! -f "$HOME/.bashrc" ] && [ ! -f "$HOME/.zshrc" ]; then
    if [ "$(uname -s)" = "Darwin" ] || [ "$SHELL" = "*/zsh" ]; then
        touch "$HOME/.zshrc"
    else
        touch "$HOME/.bashrc"
    fi
fi

[ -f "$HOME/.bashrc" ] && upsert_profile "$HOME/.bashrc"
[ -f "$HOME/.zshrc" ] && upsert_profile "$HOME/.zshrc"
# macOS için ~/.zprofile (login shell desteği)
if [ "$(uname -s)" = "Darwin" ] && [ -f "$HOME/.zprofile" ]; then
    upsert_profile "$HOME/.zprofile"
fi

# 3. GİT GLOBAL YOKSAYMA (GLOBAL GITIGNORE) KORUMASI
if command -v git >/dev/null 2>&1; then
    GLOBAL_EXCLUDES=$(git config --global --get core.excludesfile 2>/dev/null || true)
    if [ -z "$GLOBAL_EXCLUDES" ]; then
        GLOBAL_EXCLUDES="$HOME/.gitignore_global"
        git config --global core.excludesfile "$GLOBAL_EXCLUDES"
    fi
    GLOBAL_EXCLUDES="${GLOBAL_EXCLUDES/#\~/$HOME}"
    mkdir -p "$(dirname "$GLOBAL_EXCLUDES")"
    touch "$GLOBAL_EXCLUDES"

    # Eski sürümün geniş listesini (AGENTS.md, GEMINI.md, .agents/ ...) kaldır: bu satırlar
    # kullanıcının diğer projelerindeki kendi AGENTS.md dosyalarını da gizliyordu.
    if grep -q "AI OLAF TEAM - GLOBAL GIT IGNORE" "$GLOBAL_EXCLUDES"; then
        awk '/^# >>> AI OLAF TEAM - GLOBAL GIT IGNORE/{skip=1; next}
             skip && /^# <<< AI OLAF TEAM - GLOBAL GIT IGNORE/{skip=0; next}
             !skip{print}' "$GLOBAL_EXCLUDES" > "$GLOBAL_EXCLUDES.olaf-tmp" && mv "$GLOBAL_EXCLUDES.olaf-tmp" "$GLOBAL_EXCLUDES"
    fi
    {
        echo "# >>> AI OLAF TEAM - GLOBAL GIT IGNORE (DO NOT COMMIT) >>>"
        echo ".olaf/"
        echo "# <<< AI OLAF TEAM - GLOBAL GIT IGNORE <<<"
    } >> "$GLOBAL_EXCLUDES"
    echo -e "${COLOR_GREEN}✓ Git Global Ignore Yapılandırıldı:${COLOR_RESET} $GLOBAL_EXCLUDES (Tüm projelerde .olaf/ otomatik hariç tutulur)"
fi

echo -e "\n${COLOR_GREEN}${COLOR_BOLD}🎉 TEBRİKLER! Kurulum başarıyla tamamlandı.${COLOR_RESET}"
echo -e "\nDeğişikliklerin mevcut terminalinizde hemen geçerli olması için lütfen şu komutu çalıştırın:"
if [ -n "$ZSH_VERSION" ] || [ "$SHELL" = "*/zsh" ]; then
    echo -e "   ${COLOR_CYAN}${COLOR_BOLD}source ~/.zshrc${COLOR_RESET}"
else
    echo -e "   ${COLOR_CYAN}${COLOR_BOLD}source ~/.bashrc${COLOR_RESET}"
fi
echo -e "\nArtık dilediğiniz herhangi bir proje klasörüne gidip:"
echo -e "   - Sıfırdan kurulum için: ${COLOR_GREEN}${COLOR_BOLD}olaf-init${COLOR_RESET}"
echo -e "   - Mevcut projeyi güncellemek için: ${COLOR_GREEN}${COLOR_BOLD}olaf-update${COLOR_RESET} (merkezi repoyu da çekmek için: olaf-update --pull)"
echo -e "   - Kurulum durumunu görmek için: ${COLOR_GREEN}${COLOR_BOLD}olaf-status${COLOR_RESET}"
echo -e "   - Bozuk kurulumu bulup onarmak için: ${COLOR_GREEN}${COLOR_BOLD}olaf-doctor --fix${COLOR_RESET}"
echo -e "yazarak otonom ekibin en güncel yeteneklerini projenize dahil edebilirsiniz!"
echo -e "${COLOR_GREEN}🛡️  Tüm projelerinizde Olaf ekip dosyaları otomatik olarak Git commit'lerinden korunur.${COLOR_RESET}\n"
