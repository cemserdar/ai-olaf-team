#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - OTONOM YAZILIM TAKIMI PROJE ENTEGRASYON MOTORU (olaf-init)
# ==============================================================================
# Bu betik, çalıştırıldığı herhangi bir projeye "AI Olaf Team" 15 kişilik otonom
# ekibini bağlar, projenin röntgenini çeker, hafıza ve kural köprülerini kurar.
# ==============================================================================

set -e

# Kullanım: olaf-init [--ide agents,antigravity,claude,gemini,copilot,vscode | all | none]
#   Varsayılan: yalnızca AGENTS.md (kısa bir yönlendirme). Diğer her şey .olaf/ içindedir.
#   Seçim .olaf/config dosyasına kaydedilir; olaf-update aynı seçimi kullanır.
IDE_ARG=""
while [ $# -gt 0 ]; do
    case "$1" in
        --ide) IDE_ARG="${2:-}"; shift 2 ;;
        --ide=*) IDE_ARG="${1#--ide=}"; shift ;;
        -h|--help)
            echo "Kullanım: olaf-init [--ide agents,antigravity,claude,gemini,copilot,vscode | all | none]"
            echo "  agents      AGENTS.md yönlendirmesi (varsayılan; Antigravity, Cursor, Copilot, Cline, Codex okur)"
            echo "  antigravity .agents/workflows/ altında /pm, /olaf-train gibi yerel slash komutları"
            echo "  claude      CLAUDE.md yönlendirmesi (Claude Code)"
            echo "  gemini      GEMINI.md yönlendirmesi (Gemini CLI / Code Assist)"
            echo "  copilot     .github/copilot-instructions.md yönlendirmesi"
            echo "  vscode      .vscode/tasks.json içinde 'olaf-init' görevi"
            echo "  none        Proje kökünde hiçbir dosya oluşturma (yalnızca .olaf/)"
            exit 0 ;;
        *) echo "Bilinmeyen argüman: $1 (yardım için --help)"; exit 1 ;;
    esac
done

# Renk Tanımları
COLOR_RESET="\033[0m"
COLOR_BOLD="\033[1m"
COLOR_CYAN="\033[36m"
COLOR_GREEN="\033[32m"
COLOR_YELLOW="\033[33m"
COLOR_BLUE="\033[34m"
COLOR_MAGENTA="\033[35m"
COLOR_RED="\033[31m"

# Başlık Banner'ı
echo -e "${COLOR_CYAN}${COLOR_BOLD}"
echo "=========================================================================="
echo "    🚀 AI OLAF TEAM - OTONOM YAZILIM TAKIMI ENTEGRASYON MOTORU          "
echo "=========================================================================="
echo -e "${COLOR_RESET}"

# 1. AI OLAF TEAM MERKEZİ REPO DİZİNİNİ TESPİT ET
OLAF_CENTRAL_DIR=""

if [ -n "$AI_OLAF_TEAM_DIR" ] && [ -d "$AI_OLAF_TEAM_DIR/base-agents" ]; then
    OLAF_CENTRAL_DIR="$AI_OLAF_TEAM_DIR"
elif [ -d "$HOME/ai-olaf-team/base-agents" ]; then
    OLAF_CENTRAL_DIR="$HOME/ai-olaf-team"
else
    # Betiğin kendi bulunduğu klasör üzerinden üst dizini kontrol et
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    if [ -d "$SCRIPT_DIR/../base-agents" ]; then
        OLAF_CENTRAL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
    fi
fi

if [ -z "$OLAF_CENTRAL_DIR" ] || [ ! -d "$OLAF_CENTRAL_DIR/base-agents" ]; then
    echo -e "${COLOR_RED}❌ HATA: AI Olaf Team merkezi repo dizini bulunamadı!${COLOR_RESET}"
    echo -e "Lütfen repo dizinini şu şekilde belirtin: export AI_OLAF_TEAM_DIR=/path/to/ai-olaf-team"
    exit 1
fi

echo -e "${COLOR_GREEN}✓ Merkezi Ekip Dizini:${COLOR_RESET} $OLAF_CENTRAL_DIR"

TARGET_DIR="$(pwd)"
PROJECT_NAME="$(basename "$TARGET_DIR")"
echo -e "${COLOR_GREEN}✓ Hedef Proje Dizini:${COLOR_RESET}  $TARGET_DIR"
echo -e "${COLOR_GREEN}✓ Hedef Proje Adı:${COLOR_RESET}     $PROJECT_NAME"

# Git deposu ve commit edilmemiş dosya kontrolü
if [ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" = "true" ]; then
    UNCOMMITTED=$(git status --porcelain 2>/dev/null || true)
    if [ -n "$UNCOMMITTED" ]; then
        echo -e "\n${COLOR_BOLD}${COLOR_YELLOW}⚠️  UYARI: Projenizde henüz commit edilmemiş değişiklikler var!${COLOR_RESET}"
        echo -e "${COLOR_YELLOW}   Olaf entegrasyonu öncesinde mevcut işlerinizi commit etmeniz veya stash yapmanız önerilir:${COLOR_RESET}"
        echo "$UNCOMMITTED" | head -n 5 | while read -r line; do
            echo "     $line"
        done
        TOTAL_DIRTY=$(echo "$UNCOMMITTED" | wc -l)
        if [ "$TOTAL_DIRTY" -gt 5 ]; then
            echo "     ... ve diğer dosyalar ($TOTAL_DIRTY dosya)"
        fi
        echo -e "${COLOR_YELLOW}   (Entegrasyon devam ediyor, ancak Olaf dosyaları ile kendi değişikliklerinizi ayırmaya dikkat edin)${COLOR_RESET}\n"
    else
        echo -e "${COLOR_GREEN}✓ Git Durumu:${COLOR_RESET} Temiz çalışma alanı (Tüm mevcut kodlar commit edilmiş)"
    fi
fi

# 2. .olaf DİZİN YAPISINI OLUŞTUR
IS_UPDATE=false
if [ -d "$TARGET_DIR/.olaf" ]; then
    IS_UPDATE=true
    echo -e "\n${COLOR_CYAN}${COLOR_BOLD}🔄 MEVCUT PROJE TESPİT EDİLDİ: AI Olaf Team Güncelleme Modunda...${COLOR_RESET}"
    echo -e "   ✓ Ajan DNA'ları (16 Ajan, Security Guardrail vb.) güncelleniyor."
    echo -e "   ✓ Kurallar (.olaf/OLAF.md), iş akışları (.olaf/workflows) ve IDE köprüleri senkronize ediliyor."
    echo -e "   ✓ Projeye özel öğrenilmiş hafıza (.olaf/learned-skills/) korunuyor."
else
    echo -e "\n${COLOR_BLUE}📂 .olaf Hafıza ve Yetenek Dizinleri Oluşturuluyor...${COLOR_RESET}"
fi
mkdir -p "$TARGET_DIR/.olaf/base-agents"
mkdir -p "$TARGET_DIR/.olaf/learned-skills"
mkdir -p "$TARGET_DIR/.olaf/memory"
mkdir -p "$TARGET_DIR/.olaf/contexts"
mkdir -p "$TARGET_DIR/.olaf/outputs"
mkdir -p "$TARGET_DIR/.olaf/templates"

# Şablonları kopyala
if [ -d "$OLAF_CENTRAL_DIR/templates" ]; then
    cp -r "$OLAF_CENTRAL_DIR/templates/"*.md "$TARGET_DIR/.olaf/templates/" 2>/dev/null || true
fi

# Merkezi base-agents dosyalarını hedef projeye kopyala
# (alt klasörler dahil: base-agents/train, base-agents/ref vb.)
cp -R "$OLAF_CENTRAL_DIR/base-agents/." "$TARGET_DIR/.olaf/base-agents/"

# 3. 16 AJAN İÇİN LEARNED-SKILLS DOSYALARINI BAŞLAT
AGENTS_LIST=(
    "pm:Proje Yöneticisi & Takım Orkestra Şefi:@pm"
    "architect:Baş Yazılım Mimarı:@architect"
    "ba:İş Analisti & Product Owner:@ba"
    "backend:Kıdemli Backend Uzmanı:@backend"
    "db:Veritabanı ve ORM Uzmanı:@db"
    "realtime:Gerçek Zamanlı Sistemler ve Worker Uzmanı:@realtime"
    "frontend:Kıdemli Web Frontend Uzmanı:@frontend"
    "mobile:Cross-Platform Mobil Uzmanı:@mobile"
    "uiux:UI/UX Tasarım ve Ergonomi Uzmanı:@uiux"
    "security:Siber Güvenlik & AppSec Uzmanı:@security"
    "devops:DevOps, Linux ve CI/CD Uzmanı:@devops"
    "qa:Kalite Güvence ve Test Uzmanı:@qa"
    "refactor:Clean Code ve Performans Uzmanı:@refactor"
    "docs:Teknik Yazar ve Dokümantasyon Uzmanı:@docs"
    "legal:Bilişim Hukuku ve Lisans Uzmanı:@legal"
    "reporter:Kıdemli Teknik Raporlama ve Denetim Uzmanı:@reporter"
)

TEMPLATE_SKILL="$OLAF_CENTRAL_DIR/templates/learned-skill-template.md"
CURRENT_DATE="$(date '+%Y-%m-%d %H:%M:%S')"

for item in "${AGENTS_LIST[@]}"; do
    IFS=":" read -r key role tag <<< "$item"
    SKILL_FILE="$TARGET_DIR/.olaf/learned-skills/${key}-skills.md"
    
    if [ ! -f "$SKILL_FILE" ]; then
        if [ -f "$TEMPLATE_SKILL" ]; then
            KEY_UPPER=$(echo "$key" | tr '[:lower:]' '[:upper:]')
            sed -e "s|{{AGENT_NAME}}|${KEY_UPPER} AGENT|g" \
                -e "s|{{AGENT_ROLE}}|$role|g" \
                -e "s|{{AGENT_TAG}}|$tag|g" \
                -e "s|{{LAST_UPDATED}}|$CURRENT_DATE|g" \
                -e "s|{{TRAINING_STATUS}}|EĞİTİM BEKLİYOR|g" \
                "$TEMPLATE_SKILL" > "$SKILL_FILE"
        fi
    fi
done

# 4. ACTIVE SPRINT VE PROJECT BRAIN DOSYALARINI BAŞLAT
if [ ! -f "$TARGET_DIR/.olaf/memory/active-sprint.md" ]; then
    TEMPLATE_SPRINT="$OLAF_CENTRAL_DIR/templates/active-sprint-template.md"
    if [ -f "$TEMPLATE_SPRINT" ]; then
        sed -e "s|{{SPRINT_TITLE}}|Sprint 01 - Proje Kurulumu ve Başlangıç|g" \
            -e "s|{{SPRINT_START_DATE}}|$CURRENT_DATE|g" \
            -e "s|{{SPRINT_GOAL}}|Projenin analizi, mimari temelleri ve ilk sürüm hedefleri|g" \
            "$TEMPLATE_SPRINT" > "$TARGET_DIR/.olaf/memory/active-sprint.md"
    fi
fi

# 5. PROJE TÜRÜNÜ TESPİT ET (BROWNFIELD / GREENFIELD)
echo -e "\n${COLOR_BLUE}🔍 Proje Röntgeni Çekiliyor ve Kod Taraması Yapılıyor...${COLOR_RESET}"

SRC_COUNT=$(find . -maxdepth 10 -type f \( \
    -name "*.cs" -o -name "*.java" -o -name "*.kt" -o -name "*.kts" -o \
    -name "*.dart" -o -name "*.swift" -o -name "*.ts" -o -name "*.tsx" -o \
    -name "*.js" -o -name "*.jsx" -o -name "*.py" -o -name "*.go" -o \
    -name "*.rs" -o -name "*.php" -o -name "*.cpp" -o -name "*.c" -o \
    -name "*.vue" -o -name "*.svelte" -o -name "package.json" -o \
    -name "pom.xml" -o -name "*.csproj" -o -name "*.sln" -o \
    -name "build.gradle" -o -name "build.gradle.kts" -o -name "AndroidManifest.xml" -o \
    -name "pubspec.yaml" -o -name "Cargo.toml" -o -name "go.mod" -o -name "requirements.txt" \
\) ! -path "*/.olaf/*" ! -path "*/.git/*" ! -path "*/node_modules/*" ! -path "*/bin/*" ! -path "*/obj/*" ! -path "*/build/*" ! -path "*/.gradle/*" 2>/dev/null | wc -l)

IS_BROWNFIELD=false
if [ "$SRC_COUNT" -gt 0 ]; then
    IS_BROWNFIELD=true
fi

# 6. RÖNTGEN ANALİZİ VE PROJECT BRAIN DOLDURMA
DETECTED_STACK=""
DETECTED_FILES=""

if [ "$IS_BROWNFIELD" = true ]; then
    PROJECT_TYPE="BROWNFIELD (Mevcut Kod Tabanı)"
    TRAINING_STATUS="EĞİTİM GEREKLİ (/olaf-train çalıştırılmalı)"
    echo -e "${COLOR_YELLOW}⚡ Proje Türü:${COLOR_RESET} $PROJECT_TYPE ($SRC_COUNT kaynak dosya/paket tespit edildi)"
    
    # Bayrak dosyasını oluştur
    echo "Bu projede mevcut kaynak kodlar tespit edildi. Lütfen /olaf-train komutunu çalıştırarak 15 ajanı eğitin." > "$TARGET_DIR/.olaf/memory/TRAINING_REQUIRED.flag"
    
    # Derin Röntgen Bilgilerini Topla
    echo -e "${COLOR_BLUE}📋 Paket ve Teknoloji Analizi Yapılıyor...${COLOR_RESET}"
    
    # Android (Kotlin / Java / Gradle)
    if [ -d "android" ] || [ -f "app/build.gradle" ] || [ -f "android/app/build.gradle" ] || find . -maxdepth 5 -name "AndroidManifest.xml" 2>/dev/null | grep -q .; then
        if find . -maxdepth 8 -name "*.kt" 2>/dev/null | grep -q .; then
            DETECTED_STACK+="- Mobil: Android Projesi tespit edildi (Kotlin (Android Native))."$'\n'
        else
            DETECTED_STACK+="- Mobil: Android Projesi tespit edildi (Java (Android Native))."$'\n'
        fi
        DETECTED_STACK+="  * Gradle derleme altyapısı ve Android manifest mevcut."$'\n'
    fi

    # Flutter
    if [ -f "pubspec.yaml" ]; then
        DETECTED_STACK+="- Mobil/Cross-Platform: Flutter projesi tespit edildi (pubspec.yaml)."$'\n'
    fi

    # iOS
    if [ -f "Podfile" ] || ls *.xcodeproj 1> /dev/null 2>&1; then
        DETECTED_STACK+="- Mobil: iOS Projesi tespit edildi (Xcode / CocoaPods)."$'\n'
    fi

    # .NET / C#
    if ls *.sln 1> /dev/null 2>&1 || ls *.csproj 1> /dev/null 2>&1 || find . -maxdepth 4 -name "*.csproj" 2>/dev/null | grep -q .; then
        DETECTED_STACK+="- Backend: .NET / C# tespit edildi."$'\n'
        CSPROJ_FILES=$(find . -maxdepth 4 -name "*.csproj" 2>/dev/null | head -n 5)
        for csproj in $CSPROJ_FILES; do
            DETECTED_STACK+="  * Proje: $csproj"$'\n'
        done
    fi
    
    # Node / Web / Mobil
    if [ -f "package.json" ]; then
        DETECTED_STACK+="- JavaScript/TypeScript Ekosistemi tespit edildi (package.json)."$'\n'
        if grep -q "react-native" package.json 2>/dev/null || grep -q "expo" package.json 2>/dev/null; then
            DETECTED_STACK+="  * Mobil: React Native / Expo tespit edildi."$'\n'
        fi
        if grep -q "react" package.json 2>/dev/null; then
            DETECTED_STACK+="  * Web: React tespit edildi."$'\n'
        elif grep -q "@angular" package.json 2>/dev/null; then
            DETECTED_STACK+="  * Web: Angular tespit edildi."$'\n'
        elif grep -q "vue" package.json 2>/dev/null; then
            DETECTED_STACK+="  * Web: Vue.js tespit edildi."$'\n'
        fi
    fi
    
    # Java
    if [ -f "pom.xml" ] || [ -f "build.gradle" ] || [ -f "build.gradle.kts" ]; then
        DETECTED_STACK+="- Java Ekosistemi tespit edildi (Maven/Gradle)."$'\n'
    fi
    
    # Python
    if [ -f "requirements.txt" ] || [ -f "pyproject.toml" ]; then
        DETECTED_STACK+="- Python Ekosistemi tespit edildi."$'\n'
    fi

    # Go
    if [ -f "go.mod" ]; then
        DETECTED_STACK+="- Backend: Go Ekosistemi tespit edildi (go.mod)."$'\n'
    fi

    # Rust
    if [ -f "Cargo.toml" ]; then
        DETECTED_STACK+="- Sistem/Backend: Rust Ekosistemi tespit edildi (Cargo.toml)."$'\n'
    fi

    # PHP
    if [ -f "composer.json" ]; then
        DETECTED_STACK+="- Web/Backend: PHP Ekosistemi tespit edildi (composer.json)."$'\n'
    fi
    
    # Docker
    if [ -f "Dockerfile" ] || [ -f "docker-compose.yml" ]; then
        DETECTED_STACK+="- DevOps: Docker / Docker Compose mevcut."$'\n'
    fi
    
    # GitHub Actions
    if [ -d ".github/workflows" ]; then
        DETECTED_STACK+="- CI/CD: GitHub Actions iş akışları mevcut."$'\n'
    fi

    # Klasör Ağacı Özeti (node_modules, .git hariç)
    TREE_SUMMARY=$(find . -maxdepth 2 -not -path '*/.*' -not -path './node_modules*' -not -path './bin*' -not -path './obj*' | sort | head -n 35)

else
    PROJECT_TYPE="GREENFIELD (Sıfırdan Proje)"
    TRAINING_STATUS="HAZIR (Sıfırdan Mimari Başlatılabilir)"
    echo -e "${COLOR_GREEN}🌱 Proje Türü:${COLOR_RESET} $PROJECT_TYPE (Boş proje dizini)"
    rm -f "$TARGET_DIR/.olaf/memory/TRAINING_REQUIRED.flag"
    DETECTED_STACK="Henüz kod eklenmedi. Sıfırdan mimari kurgusu için @pm hazır bekliyor."
    TREE_SUMMARY="."
fi

# project-brain.md dosyasını şablondan doldur (Yalnızca yeni projede; mevcut mimari hafıza korunur)
if [ ! -f "$TARGET_DIR/.olaf/memory/project-brain.md" ]; then
    TEMPLATE_BRAIN="$OLAF_CENTRAL_DIR/templates/project-brain-template.md"
    if [ -f "$TEMPLATE_BRAIN" ]; then
        sed -e "s|{{PROJECT_NAME}}|$PROJECT_NAME|g" \
            -e "s|{{PROJECT_TYPE}}|$PROJECT_TYPE|g" \
            -e "s|{{CREATED_AT}}|$CURRENT_DATE|g" \
            -e "s|{{LAST_UPDATED}}|$CURRENT_DATE|g" \
            -e "s|{{TRAINING_STATUS}}|$TRAINING_STATUS|g" \
            -e "s|{{PROJECT_GOAL}}|$PROJECT_NAME projesinin hedefleri ve isterleri|g" \
            -e "s|{{TARGET_AUDIENCE}}|Kullanıcılar ve Sistem İstemcileri|g" \
            "$TEMPLATE_BRAIN" > "$TARGET_DIR/.olaf/memory/project-brain.md"
            
        # Tespit edilen bilgileri ekle
        cat << EOF >> "$TARGET_DIR/.olaf/memory/project-brain.md"

---

## KEY: init-scan
### 🔎 OLAF-INIT İLK RÖNTGEN BULGULARI:
$DETECTED_STACK

### 📁 TESPİT EDİLEN KLASÖR AĞACI:
\`\`\`text
$TREE_SUMMARY
\`\`\`
EOF
    fi
else
    echo -e "${COLOR_GREEN}✓ Proje Beyni (project-brain.md) mevcut, mimari hafıza korundu.${COLOR_RESET}"
fi

# 7. ÇEKİRDEK KURALLAR, İŞ AKIŞLARI VE BETİKLER (.olaf/ İÇİNE)
echo -e "\n${COLOR_BLUE}📦 Kurallar, iş akışları ve betikler .olaf/ klasörüne kopyalanıyor...${COLOR_RESET}"

# Ana protokol (tek kaynak): .olaf/OLAF.md
if [ -f "$OLAF_CENTRAL_DIR/core/OLAF.md" ]; then
    cp -f "$OLAF_CENTRAL_DIR/core/OLAF.md" "$TARGET_DIR/.olaf/OLAF.md"
fi
# İhtiyaç anında okunan ek kural dosyaları (varsa): .olaf/rules/
if [ -d "$OLAF_CENTRAL_DIR/core/rules" ]; then
    mkdir -p "$TARGET_DIR/.olaf/rules"
    cp -f "$OLAF_CENTRAL_DIR/core/rules/"*.md "$TARGET_DIR/.olaf/rules/" 2>/dev/null || true
fi

# Slash iş akışları: .olaf/workflows/
mkdir -p "$TARGET_DIR/.olaf/workflows"
cp -f "$OLAF_CENTRAL_DIR/workflows/"*.md "$TARGET_DIR/.olaf/workflows/"

# Worktree, hafıza sorgu ve commit koruma betikleri: .olaf/scripts/
mkdir -p "$TARGET_DIR/.olaf/scripts"
for s in olaf-worktree.sh olaf-worktree.ps1 olaf-query-memory.sh olaf-query-memory.ps1 olaf-token-report.sh olaf-token-report.ps1 olaf-pre-commit-guard.sh; do
    if [ -f "$OLAF_CENTRAL_DIR/scripts/$s" ]; then
        cp -f "$OLAF_CENTRAL_DIR/scripts/$s" "$TARGET_DIR/.olaf/scripts/$s"
    fi
done
chmod +x "$TARGET_DIR/.olaf/scripts/"*.sh 2>/dev/null || true

# .olaf/ klasörü kendi kendini git'ten gizler (projenin .gitignore dosyasına dokunulmaz)
printf '# AI Olaf Team: bu klasörün tamamı yereldir, commit edilmez.\n*\n' > "$TARGET_DIR/.olaf/.gitignore"

# 8. IDE KÖPRÜLERİ (VARSAYILAN: YALNIZCA AGENTS.md)
OLAF_MARK_BEGIN="<!-- >>> AI OLAF TEAM (olaf-init tarafından yönetilir) >>> -->"
OLAF_MARK_END="<!-- <<< AI OLAF TEAM <<< -->"
LEGACY_MARK="AI OLAF TEAM - MERKEZİ ORKESTRASYON"
MANAGED_FILE="$TARGET_DIR/.olaf/managed-paths"
MANAGED_PATHS=()

POINTER_BLOCK="$OLAF_MARK_BEGIN
# AI Olaf Team

Bu projede AI Olaf Team (16 uzman ajan) kuruludur. Tüm kurallar, ajanlar, iş akışları ve hafıza \`.olaf/\` klasöründedir.

- Göreve başlamadan önce \`.olaf/OLAF.md\` dosyasını oku ve oradaki protokole uy.
- \`/pm\`, \`/olaf-train\`, \`/report\` gibi slash komutları \`.olaf/workflows/<komut>.md\` dosyalarındadır; kullanıcı böyle bir komut yazdığında ilgili dosyayı okuyup adımlarını uygula.
- \`.olaf/\` içeriğini ve bu bloğu asla commit etme.
$OLAF_MARK_END"

# Dosyanın git tarafından izlenip izlenmediğini kontrol eder
is_tracked() {
    git -C "$TARGET_DIR" ls-files --error-unmatch -- "$1" >/dev/null 2>&1
}

# Bir dosyadan Olaf işaretli bloğu çıkarır; dosyada başka bir şey kalmazsa siler
strip_olaf_block() {
    local file="$1"
    [ -f "$file" ] || return 0
    if grep -qF "$OLAF_MARK_BEGIN" "$file"; then
        awk -v b="$OLAF_MARK_BEGIN" -v e="$OLAF_MARK_END" '
            $0==b {skip=1; next}
            skip && $0==e {skip=0; next}
            !skip {print}' "$file" > "$file.olaf-tmp"
        # Bloğun önüne eklenen boş satırları da kırp
        awk '{lines[NR]=$0} END {n=NR; while (n>0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i=1;i<=n;i++) print lines[i]}' \
            "$file.olaf-tmp" > "$file"
        rm -f -- "${file:?}.olaf-tmp"
        if ! grep -q '[^[:space:]]' "$file"; then
            rm -f -- "${file:?}"
        fi
    fi
}

# Bir köprü dosyasına işaretçi bloğunu yazar (kullanıcının kendi içeriği korunur)
write_pointer() {
    local rel="$1"
    local file="$TARGET_DIR/$rel"
    mkdir -p "$(dirname "$file")"
    if [ -f "$file" ] && grep -qF "$LEGACY_MARK" "$file"; then
        # Eski sürümün tam kopyası: tamamen Olaf'a ait, yenisiyle değiştirilir
        rm -f -- "${file:?}"
    fi
    strip_olaf_block "$file"
    if [ -f "$file" ]; then
        # Kullanıcının kendi dosyası: blok sona eklenir, dosya Olaf'a ait sayılmaz
        printf '\n%s\n' "$POINTER_BLOCK" >> "$file"
        if is_tracked "$rel"; then
            echo -e "${COLOR_YELLOW}   ⚠️  $rel git tarafından izleniyor; Olaf bloğu sona eklendi, commit ederken bu bloğu dışarıda bırakın.${COLOR_RESET}"
        fi
    else
        printf '%s\n' "$POINTER_BLOCK" > "$file"
        MANAGED_PATHS+=("$rel")
    fi
    echo -e "${COLOR_GREEN}   ✓ $rel${COLOR_RESET}"
}

# Antigravity yerel slash komutları: .agents/workflows/ altında küçük yönlendirme dosyaları
write_antigravity_workflows() {
    local dir="$TARGET_DIR/.agents/workflows"
    mkdir -p "$dir"
    local wf name
    for wf in "$OLAF_CENTRAL_DIR/workflows/"*.md; do
        name="$(basename "$wf" .md)"
        cat > "$dir/$name.md" << WF_EOF
---
description: AI Olaf Team /$name iş akışı
---
$OLAF_MARK_BEGIN
\`.olaf/workflows/$name.md\` dosyasını oku ve oradaki adımları sırasıyla uygula. Kullanıcının bu komutla birlikte yazdığı metni görevin girdisi olarak kullan.
$OLAF_MARK_END
WF_EOF
        MANAGED_PATHS+=(".agents/workflows/$name.md")
    done
    echo -e "${COLOR_GREEN}   ✓ .agents/workflows/ (Antigravity slash komutları)${COLOR_RESET}"
}

# Olaf'ın .agent(s)/workflows altına yazdığı dosyaları kaldırır (kullanıcınınkilere dokunmaz)
remove_antigravity_workflows() {
    local dir wf name target
    for dir in "$TARGET_DIR/.agents/workflows" "$TARGET_DIR/.agent/workflows"; do
        [ -d "$dir" ] || continue
        for wf in "$OLAF_CENTRAL_DIR/workflows/"*.md; do
            name="$(basename "$wf")"
            target="$dir/$name"
            if [ -f "$target" ] && { grep -qF "$OLAF_MARK_BEGIN" "$target" || cmp -s "$wf" "$target" || head -n 1 "$target" | grep -qE "^# .*/${name%.md}([^a-z-]|$)"; }; then
                rm -f -- "${target:?}"
            fi
        done
        rmdir "$dir" 2>/dev/null || true
        rmdir "$(dirname "$dir")" 2>/dev/null || true
    done
}

VSCODE_TASKS_CONTENT='{
  "version": "2.0.0",
  "tasks": [
    {
      "label": "Olaf Team: Projeyi Tara ve Güncelle",
      "type": "shell",
      "command": "olaf-init",
      "problemMatcher": [],
      "group": {
        "kind": "build",
        "isDefault": true
      },
      "presentation": {
        "echo": true,
        "reveal": "always",
        "focus": false,
        "panel": "shared"
      }
    }
  ]
}'

# Seçilen köprüler: --ide > kayıtlı seçim > eski kurulumdan geçiş > varsayılan (agents)
CONFIG_FILE="$TARGET_DIR/.olaf/config"
if [ -z "$IDE_ARG" ] && [ -f "$CONFIG_FILE" ]; then
    IDE_ARG="$(sed -n 's/^ide=//p' "$CONFIG_FILE" | head -n 1)"
fi
if [ -z "$IDE_ARG" ]; then
    IDE_ARG="agents"
    # Eski sürümle kurulmuş projede Antigravity slash komutları kullanılıyordu; kırılmasın
    if [ -f "$TARGET_DIR/.agent/workflows/pm.md" ] || [ -f "$TARGET_DIR/.agents/workflows/pm.md" ]; then
        IDE_ARG="agents,antigravity"
    fi
fi
if [ "$IDE_ARG" = "all" ]; then
    IDE_ARG="agents,antigravity,claude,gemini,copilot,vscode"
fi
printf 'ide=%s\n' "$IDE_ARG" > "$CONFIG_FILE"

ide_selected() {
    case ",$IDE_ARG," in *",$1,"*) return 0 ;; esac
    return 1
}

for ide in $(echo "$IDE_ARG" | tr ',' ' '); do
    case "$ide" in
        agents|antigravity|claude|gemini|copilot|vscode|none) ;;
        *) echo -e "${COLOR_YELLOW}⚠️  Bilinmeyen --ide değeri yok sayıldı: $ide${COLOR_RESET}" ;;
    esac
done

# Eski sürümlerin dağıttığı dosyaları temizle (yalnızca Olaf'a ait olanlar)
LEGACY_CLEANED=0
for rel in GEMINI.md AGENTS.md CLAUDE.md .cursorrules .clinerules .idx/airules.md .gemini/styleguide.md .github/copilot-instructions.md; do
    f="$TARGET_DIR/$rel"
    if [ -f "$f" ] && grep -qF "$LEGACY_MARK" "$f"; then
        rm -f -- "${f:?}"
        LEGACY_CLEANED=$((LEGACY_CLEANED + 1))
    fi
done
for d in .idx .gemini; do
    rmdir "$TARGET_DIR/$d" 2>/dev/null || true
done
remove_antigravity_workflows
TASKS_FILE="$TARGET_DIR/.vscode/tasks.json"
if [ -f "$TASKS_FILE" ] && [ "$(cat "$TASKS_FILE")" = "$VSCODE_TASKS_CONTENT" ] && ! ide_selected vscode; then
    rm -f -- "${TASKS_FILE:?}"
    rmdir "$TARGET_DIR/.vscode" 2>/dev/null || true
fi
# Eski sürümün projenin .gitignore dosyasına eklediği bloğu kaldır
GITIGNORE_FILE="$TARGET_DIR/.gitignore"
if [ -f "$GITIGNORE_FILE" ] && grep -q ">>> AI OLAF TEAM - LOCAL WORKSPACE" "$GITIGNORE_FILE"; then
    awk '/^# >>> AI OLAF TEAM - LOCAL WORKSPACE/{skip=1; next}
         skip && /^# <<< AI OLAF TEAM - LOCAL WORKSPACE/{skip=0; next}
         !skip{print}' "$GITIGNORE_FILE" > "$GITIGNORE_FILE.olaf-tmp"
    # Bloğun önüne eklenmiş boş satırları da kırp
    awk '{lines[NR]=$0} END {n=NR; while (n>0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i=1;i<=n;i++) print lines[i]}' \
        "$GITIGNORE_FILE.olaf-tmp" > "$GITIGNORE_FILE"
    rm -f -- "${GITIGNORE_FILE:?}.olaf-tmp"
    if ! grep -q '[^[:space:]]' "$GITIGNORE_FILE"; then
        rm -f -- "${GITIGNORE_FILE:?}"
    fi
    LEGACY_CLEANED=$((LEGACY_CLEANED + 1))
fi
if [ "$LEGACY_CLEANED" -gt 0 ]; then
    echo -e "${COLOR_GREEN}✓ Eski sürümden kalan dağınık Olaf dosyaları temizlendi.${COLOR_RESET}"
fi

echo -e "${COLOR_BLUE}🌉 IDE köprüleri kuruluyor (--ide $IDE_ARG)...${COLOR_RESET}"
for pair in "agents:AGENTS.md" "claude:CLAUDE.md" "gemini:GEMINI.md" "copilot:.github/copilot-instructions.md"; do
    key="${pair%%:*}"
    rel="${pair#*:}"
    if ide_selected "$key"; then
        write_pointer "$rel"
    else
        strip_olaf_block "$TARGET_DIR/$rel"
    fi
done
rmdir "$TARGET_DIR/.github" 2>/dev/null || true

if ide_selected antigravity; then
    write_antigravity_workflows
fi

if ide_selected vscode; then
    if [ ! -f "$TASKS_FILE" ]; then
        mkdir -p "$TARGET_DIR/.vscode"
        printf '%s\n' "$VSCODE_TASKS_CONTENT" > "$TASKS_FILE"
    fi
    if [ "$(cat "$TASKS_FILE")" = "$VSCODE_TASKS_CONTENT" ]; then
        MANAGED_PATHS+=(".vscode/tasks.json")
    fi
    echo -e "${COLOR_GREEN}   ✓ .vscode/tasks.json${COLOR_RESET}"
fi

if [ "${#MANAGED_PATHS[@]}" -eq 0 ]; then
    : > "$MANAGED_FILE"
    echo -e "${COLOR_GREEN}   ✓ Proje kökünde yeni dosya oluşturulmadı (yalnızca .olaf/).${COLOR_RESET}"
else
    printf '%s\n' "${MANAGED_PATHS[@]}" > "$MANAGED_FILE"
fi

# 9. GİT İZOLASYONU (YEREL EXCLUDE; PROJENİN .gitignore DOSYASINA DOKUNULMAZ)
if [ -d "$TARGET_DIR/.git" ]; then
    echo -e "\n${COLOR_BLUE}🛡️  Git İzolasyonu Yapılandırılıyor (.git/info/exclude)...${COLOR_RESET}"
    mkdir -p "$TARGET_DIR/.git/info"
    EXCLUDE_FILE="$TARGET_DIR/.git/info/exclude"
    touch "$EXCLUDE_FILE"
    # Önceki Olaf bloğunu (eski sürümünki dahil) kaldırıp güncel listeyi yaz
    awk '/^# >>> AI OLAF TEAM/{skip=1; next} skip && /^# <<< AI OLAF TEAM/{skip=0; next} !skip{print}' \
        "$EXCLUDE_FILE" > "$EXCLUDE_FILE.olaf-tmp" && mv "$EXCLUDE_FILE.olaf-tmp" "$EXCLUDE_FILE"
    {
        echo "# >>> AI OLAF TEAM - LOCAL ISOLATION (olaf-init tarafından yönetilir) >>>"
        echo "/.olaf/"
        for p in "${MANAGED_PATHS[@]}"; do
            echo "/$p"
        done
        echo "# <<< AI OLAF TEAM - LOCAL ISOLATION <<<"
    } >> "$EXCLUDE_FILE"
    echo -e "${COLOR_GREEN}✓ .git/info/exclude güncellendi (yalnızca bu bilgisayarda geçerli, repoya yansımaz).${COLOR_RESET}"

    # Daha önce git takibine girmiş Olaf dosyalarını takipten çıkar (dosyalar diskte kalır)
    TRACKED_OLAF=$(git -C "$TARGET_DIR" ls-files -- .olaf "${MANAGED_PATHS[@]}" 2>/dev/null || true)
    if [ -n "$TRACKED_OLAF" ]; then
        git -C "$TARGET_DIR" rm --cached -r --quiet -- .olaf "${MANAGED_PATHS[@]}" 2>/dev/null || true
        echo -e "${COLOR_GREEN}✓ Daha önce git takibine girmiş Olaf dosyaları takipten çıkarıldı.${COLOR_RESET}"
    fi
fi

# 10. GİT HOOKS ENTEGRASYONU (PRE-COMMIT GUARD VE POST-COMMIT BEYİN GÜNCELLEYİCİ)
# İşaretler arasındaki hook bloğunu kaldırıp güncel hâlini dosyanın sonuna ekler
upsert_hook_block() {
    local hook="$1" marker="$2" block="$3"
    if [ -f "$hook" ]; then
        if grep -qF "# >>> $marker >>>" "$hook"; then
            awk -v b="# >>> $marker >>>" -v e="# <<< $marker <<<" '
                $0==b {skip=1; next}
                skip && $0==e {skip=0; next}
                !skip {print}' "$hook" > "$hook.olaf-tmp"
            # Sondaki boş satırları kırp ve hook dosyasının izinlerini koruyarak geri yaz
            awk '{lines[NR]=$0} END {n=NR; while (n>0 && lines[n] ~ /^[[:space:]]*$/) n--; for (i=1;i<=n;i++) print lines[i]}' \
                "$hook.olaf-tmp" > "$hook"
            rm -f -- "${hook:?}.olaf-tmp"
        fi
        printf '\n%s\n' "$block" >> "$hook"
    else
        printf '#!/usr/bin/env bash\n%s\n' "$block" > "$hook"
    fi
    chmod +x "$hook" 2>/dev/null || true
}

if [ -d "$TARGET_DIR/.git" ]; then
    echo -e "${COLOR_BLUE}🔗 Git Hooks Entegre Ediliyor (Pre-Commit Guard & Post-Commit Sync)...${COLOR_RESET}"
    mkdir -p "$TARGET_DIR/.git/hooks"

    # 1) PRE-COMMIT: asıl mantık .olaf/scripts/olaf-pre-commit-guard.sh içinde; olaf-update ile kendiliğinden güncellenir
    PRE_GUARD=$(cat << 'EOF'
# >>> AI OLAF TEAM PRE-COMMIT GUARD >>>
if [ -f ".olaf/scripts/olaf-pre-commit-guard.sh" ]; then
    bash ".olaf/scripts/olaf-pre-commit-guard.sh" || true
fi
# <<< AI OLAF TEAM PRE-COMMIT GUARD <<<
EOF
)
    upsert_hook_block "$TARGET_DIR/.git/hooks/pre-commit" "AI OLAF TEAM PRE-COMMIT GUARD" "$PRE_GUARD"
    echo -e "${COLOR_GREEN}✓ pre-commit koruma kancası hazır.${COLOR_RESET}"

    # 2) POST-COMMIT: Brain dosyasındaki son commit bilgisini günceller
    POST_SYNC=$(cat << 'EOF'
# >>> AI OLAF TEAM POST-COMMIT SYNC >>>
if [ -f ".olaf/memory/project-brain.md" ]; then
    LAST_HASH=$(git log -1 --format="%h" 2>/dev/null)
    LAST_MSG=$(git log -1 --format="%s" 2>/dev/null)
    LAST_DATE=$(git log -1 --format="%cd" --date=format:'%Y-%m-%d %H:%M:%S' 2>/dev/null)

    sed -e "s/Son Commit ID:.*/Son Commit ID: $LAST_HASH/g" \
        -e "s/Son Commit Mesajı:.*/Son Commit Mesajı: $LAST_MSG/g" \
        -e "s/Son Değişiklik Tarihi:.*/Son Değişiklik Tarihi: $LAST_DATE/g" \
        .olaf/memory/project-brain.md > .olaf/memory/project-brain.tmp 2>/dev/null && \
        mv .olaf/memory/project-brain.tmp .olaf/memory/project-brain.md 2>/dev/null || true
fi
# <<< AI OLAF TEAM POST-COMMIT SYNC <<<
EOF
)
    if [ -f "$TARGET_DIR/.git/hooks/post-commit" ] && grep -q "AI OLAF TEAM POST-COMMIT SYNC" "$TARGET_DIR/.git/hooks/post-commit"; then
        echo -e "${COLOR_GREEN}✓ post-commit kancası zaten mevcut.${COLOR_RESET}"
    else
        upsert_hook_block "$TARGET_DIR/.git/hooks/post-commit" "AI OLAF TEAM POST-COMMIT SYNC" "$POST_SYNC"
        echo -e "${COLOR_GREEN}✓ post-commit kancası oluşturuldu.${COLOR_RESET}"
    fi
fi

# 11. BAŞARI RAPORU VE KULLANICI BİLGİLENDİRMESİ
if [ "$IS_UPDATE" = true ]; then
    HEADER_TITLE="    🎉 AI OLAF TEAM BAŞARIYLA GÜNCELLENDİ!                            "
else
    HEADER_TITLE="    🎉 AI OLAF TEAM BAŞARIYLA ENTEGRE EDİLDİ!                            "
fi
echo -e "\n${COLOR_GREEN}${COLOR_BOLD}=========================================================================="
echo "$HEADER_TITLE"
echo -e "==========================================================================${COLOR_RESET}"
echo -e "📁 Proje Adı       : ${COLOR_CYAN}$PROJECT_NAME${COLOR_RESET}"
echo -e "🏷️  Proje Türü      : ${COLOR_YELLOW}$PROJECT_TYPE${COLOR_RESET}"
echo -e "👥 Hazır Ajanlar   : ${COLOR_GREEN}16 Uzman Ajan (.olaf/base-agents & learned-skills)${COLOR_RESET}"
echo -e "📦 Kurulum Klasörü : ${COLOR_CYAN}.olaf/ (kurallar, ajanlar, iş akışları, hafıza, betikler)${COLOR_RESET}"
BRIDGE_SUMMARY=""
for p in "${MANAGED_PATHS[@]}"; do
    case "$p" in .agents/workflows/*) p=".agents/workflows/" ;; esac
    case " $BRIDGE_SUMMARY " in *" $p "*) ;; *) BRIDGE_SUMMARY="${BRIDGE_SUMMARY:+$BRIDGE_SUMMARY }$p" ;; esac
done
echo -e "🌉 Kök Köprüler    : ${COLOR_CYAN}${BRIDGE_SUMMARY:-yok}${COLOR_RESET} (--ide $IDE_ARG)"
echo -e "🛡️  Git İzolasyonu  : ${COLOR_GREEN}Tam Korumalı (.olaf/.gitignore + .git/info/exclude; projenin .gitignore dosyasına dokunulmadı)${COLOR_RESET}"

if [ "$IS_BROWNFIELD" = true ]; then
    echo -e "\n${COLOR_YELLOW}${COLOR_BOLD}👉 SIRADAKİ ADIM (ÖNEMLİ):${COLOR_RESET}"
    echo -e "Projenizde mevcut kodlar tespit edildi! Lütfen Antigravity veya VS Code sohbetinde:"
    echo -e "   ${COLOR_CYAN}${COLOR_BOLD}/olaf-train${COLOR_RESET}"
    echo -e "komutunu çalıştırarak 15 kişilik ekibin projeyi öğrenmesini sağlayın."
else
    echo -e "\n${COLOR_GREEN}${COLOR_BOLD}👉 SIRADAKİ ADIM:${COLOR_RESET}"
    echo -e "Sıfırdan proje geliştirme hazır! Antigravity veya VS Code sohbetinde:"
    echo -e "   ${COLOR_CYAN}${COLOR_BOLD}/pm [yapmak istediğiniz proje veya özellik]${COLOR_RESET}"
    echo -e "yazarak ekibi hemen yönetmeye başlayabilirsiniz."
fi
echo ""
