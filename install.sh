#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - TEK KOMUTLA KURULUM (Linux / macOS / Git Bash)
# ==============================================================================
# Proje klasörünüzde çalıştırın:
#   curl -fsSL https://raw.githubusercontent.com/cemserdar/ai-olaf-team/main/install.sh | bash
# Seçeneklerle (olaf-init seçenekleri aynen geçer):
#   curl -fsSL .../install.sh | bash -s -- --profile web --ide agents,claude
#   curl -fsSL .../install.sh | bash -s -- --model orchestrator=opus,default=sonnet
#
# Yaptıkları:
#   1. Merkezi repoyu ~/ai-olaf-team klasörüne klonlar (varsa günceller)
#   2. olaf-init, olaf-update, olaf-status, olaf-doctor, olaf-ui komutlarını kurar
#   3. Bir git projesinin içindeyseniz Olaf'ı o projeye kurar (zaten kuruluysa günceller)
#
# Ortam değişkenleri: AI_OLAF_TEAM_DIR (kurulum yeri), OLAF_REPO_URL, OLAF_BRANCH, OLAF_NO_PROMPT=1 (soru sorma)
# Yalnızca komutları kurmak için: ... | bash -s -- --no-init
# ==============================================================================
set -e

REPO_URL="${OLAF_REPO_URL:-https://github.com/cemserdar/ai-olaf-team.git}"
BRANCH="${OLAF_BRANCH:-main}"
DIR="${AI_OLAF_TEAM_DIR:-$HOME/ai-olaf-team}"
DO_INIT=true
INIT_ARGS=()
for a in "$@"; do
    case "$a" in
        --no-init) DO_INIT=false ;;
        *) INIT_ARGS+=("$a") ;;
    esac
done

say() { printf '\033[36m%s\033[0m\n' "$*"; }
die() { printf '\033[31m❌ %s\033[0m\n' "$*" >&2; exit 1; }

command -v git >/dev/null 2>&1 || die "git bulunamadı. Önce git kurun (macOS: xcode-select --install, Ubuntu: sudo apt install git)."

# 1. Merkezi repo
if [ -d "$DIR/.git" ]; then
    say "🔄 AI Olaf Team güncelleniyor: $DIR"
    if [ -n "$(git -C "$DIR" status --porcelain 2>/dev/null)" ]; then
        echo "⚠️  $DIR içinde commit edilmemiş değişiklik var; güncelleme atlandı, mevcut sürüm kullanılıyor."
    elif ! git -C "$DIR" pull --ff-only -q; then
        echo "⚠️  git pull başarısız; mevcut sürüm kullanılıyor."
    fi
elif [ -e "$DIR" ]; then
    die "$DIR var ama bir git deposu değil. Taşıyın ya da AI_OLAF_TEAM_DIR ile başka bir yer seçin."
else
    say "⬇️  AI Olaf Team indiriliyor: $DIR"
    git clone -q --branch "$BRANCH" "$REPO_URL" "$DIR"
fi
export AI_OLAF_TEAM_DIR="$DIR"
echo "✓ Sürüm: $(cat "$DIR/VERSION" 2>/dev/null || echo '?')"

# 2. Global komutlar (olaf-init, olaf-update, olaf-status, olaf-doctor, olaf-ui)
say "🔗 Komutlar kuruluyor..."
bash "$DIR/scripts/install-global-alias.sh" > /dev/null
echo "✓ olaf-init, olaf-update, olaf-status, olaf-doctor, olaf-ui → ~/.local/bin (yeni terminallerde hazır)"

# 3. Projeye kurulum (yalnızca bir git projesinin içindeyken)
PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if ! $DO_INIT; then
    echo "Projeye kurmak için proje klasöründe: olaf-init"
elif [ -z "$PROJECT_ROOT" ] || [ "$PROJECT_ROOT" = "$DIR" ] || [ "$PROJECT_ROOT" = "$HOME" ]; then
    echo ""
    echo "ℹ️  Bir git projesinin içinde değilsiniz; projeye kurulum atlandı."
    echo "   Proje klasörünüzde çalıştırın: olaf-init   (ör. olaf-init --profile web)"
else
    cd "$PROJECT_ROOT"
    if [ -d .olaf ]; then
        say "📦 Projedeki Olaf güncelleniyor: $PROJECT_ROOT"
    else
        say "📦 Olaf projeye kuruluyor: $PROJECT_ROOT"
    fi
    # İlk kurulumda, terminaldeyken model seçimini teklif et (curl | bash'te soru /dev/tty üzerinden sorulur)
    WANT_MODELS=false
    for a in ${INIT_ARGS[@]+"${INIT_ARGS[@]}"}; do
        case "$a" in --models) WANT_MODELS=true ;; --model|--model=*) WANT_MODELS=skip ;; esac
    done
    if [ "$WANT_MODELS" = false ] && [ "${OLAF_NO_PROMPT:-}" != 1 ] && [ ! -d .olaf ] && [ -t 1 ] && { : < /dev/tty; } 2>/dev/null; then
        printf '🧠 Orkestratör (@pm) ve diğer ajanlar için modeli şimdi seçmek ister misiniz? [e/H] '
        IFS= read -r ans < /dev/tty || ans=""
        case "$ans" in e|E|y|Y|evet|yes) INIT_ARGS+=("--models"); WANT_MODELS=true ;; esac
    fi
    if [ "$WANT_MODELS" = true ] && { : < /dev/tty; } 2>/dev/null; then
        bash "$DIR/scripts/olaf-init.sh" ${INIT_ARGS[@]+"${INIT_ARGS[@]}"} < /dev/tty
    else
        bash "$DIR/scripts/olaf-init.sh" ${INIT_ARGS[@]+"${INIT_ARGS[@]}"}
    fi
    echo "💡 Modelleri istediğiniz zaman değiştirmek için proje klasöründe: olaf-init --models"
fi
