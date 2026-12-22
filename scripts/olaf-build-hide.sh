#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - BUILD GİZLEME (olaf-init tarafından .olaf/scripts/ içine kopyalanır)
# ==============================================================================
# Klasörü toptan kopyalayan build'lerin (Docker'da "COPY . .", npm paketi vb.) Olaf
# dosyalarını almasını önler: build aracının okuduğu yoksayma dosyasına bir Olaf bloğu
# ekler. Bu blok git'te görünmez:
#   - Dosya projede zaten varsa yerel bir git filtresi bloğu diff, status ve commit'ten
#     ayıklar; repodaki dosya bayt bayt aynı kalır.
#   - Dockerfile var ama .dockerignore yoksa dosya oluşturulur ve .git/info/exclude ile
#     gizlenir. İçine kendi satırınızı yazarsanız normal bir proje dosyası olur.
# olaf-init, pre-commit, post-checkout ve post-merge kancaları çağırır.
#
# Kullanım (proje kökünde):
#   olaf-build-hide.sh [--quiet]   Gizle / güncelle
#   olaf-build-hide.sh --check     Yalnızca denetle: her sorun için "eksik <dosya>" veya "npm" basar
#   olaf-build-hide.sh --remove    Eklenen her şeyi geri al
# Kapatmak için .olaf/config içine: build.hide=off
# ==============================================================================

MODE=apply
QUIET=false
for a in "$@"; do
    case "$a" in
        --quiet) QUIET=true ;;
        --check) MODE=check ;;
        --remove) MODE=remove ;;
        *) echo "Bilinmeyen argüman: $a"; exit 1 ;;
    esac
done
say() { $QUIET || [ "$MODE" = check ] || echo "$1"; }

[ -d .olaf ] || { say "Bu klasörde .olaf/ yok; proje kökünde çalıştırın."; exit 0; }
if grep -q '^build\.hide=off' .olaf/config 2>/dev/null; then
    [ "$MODE" = check ] && exit 0
    MODE=remove
fi

BEGIN="# >>> AI OLAF TEAM - BUILD (yerel, olaf-init yonetir) >>>"
BEGIN_NONL="# >>> AI OLAF TEAM - BUILD+ (yerel, olaf-init yonetir) >>>"   # özgün dosyanın sonunda satır sonu yoktu
END="# <<< AI OLAF TEAM - BUILD <<<"
PATHS_FILE=.olaf/build-paths      # Olaf'ın kendi oluşturduğu yoksayma dosyaları
GIT_CONF=olaf-build.gitconfig     # .git/ içinde; .git/config bunu include.path ile okur

# Olaf bloğunu çıkarır, kalan her baytı korur (sondaki eksik satır sonu dahil). Girdinin sonuna
# "x" satırı eklenmiş gelir. Sonu olmayan blokta yalnızca başlık satırı düşer: kullanıcının satırları kaybolmaz.
# Bu program git filtresi olarak da kullanılır; tek tırnak ve satır sonu içermemeli.
STRIP='{a[NR]=$0}END{for(i=1;i<=NR;i++){l=a[i];e="\n";if(i==NR){l=substr(l,1,length(l)-1);if(l=="")break;e=""}if(l~/^# >>> AI OLAF TEAM - BUILD/){f=0;for(j=i+1;j<=NR;j++){if(a[j]~/^# >>> AI OLAF TEAM - BUILD/)break;if(a[j]~/^# <<< AI OLAF TEAM - BUILD/){f=j;break}}if(f){if(l~/BUILD[+]/){o=substr(o,1,length(o)-1);t=1}i=f}continue}if(l~/^# <<< AI OLAF TEAM - BUILD/)continue;if(t){o=o "\n";t=0}o=o l e}printf "%s",o}'
strip_block() { (cat; echo x) | LC_ALL=C awk "$STRIP"; }

IN_GIT=false
if [ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" = true ]; then
    if [ ! -d .git ]; then
        # Alt klasör veya bağlı worktree: git ayarları projeye özel yazılamaz, dosyaya dokunma
        [ "$MODE" = check ] || say "   Build gizleme atlandı: burası git deposunun ana kökü değil."
        exit 0
    fi
    IN_GIT=true
fi
is_tracked() { $IN_GIT && git ls-files --error-unmatch -- "$1" >/dev/null 2>&1; }

TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT

find_project() {   # find_project <find ifadesi...>
    find . -maxdepth 5 \( -name node_modules -o -name .git -o -name .olaf -o -name vendor -o -name .claude -o -name .agents \) -prune -o -type f "$@" -print 2>/dev/null | sed 's|^\./||' | LC_ALL=C sort
}
HAS_DOCKERFILE=false
[ -n "$(find_project \( -name 'Dockerfile' -o -name 'Dockerfile.*' -o -name '*.Dockerfile' -o -name 'Containerfile' -o -name 'Containerfile.*' \) ! -name '*.dockerignore')" ] && HAS_DOCKERFILE=true

# --- Hedefler: kökteki yoksayma dosyaları ve Dockerfile'a özel <ad>.dockerignore dosyaları
targets() {
    local f
    # .npmignore ve .gcloudignore yoksa OLUŞTURULMAZ: varlıkları .gitignore kurallarını devre dışı bırakır
    for f in .containerignore .npmignore .vscodeignore .gcloudignore .vercelignore .ebignore .cfignore .funcignore; do
        [ -f "$f" ] && echo "$f"
    done
    find_project -name '?*.dockerignore'
    # İzlenen .dockerignore silinmişse kullanıcının kararıdır, geri getirme
    if [ -f .dockerignore ] || { $HAS_DOCKERFILE && ! is_tracked .dockerignore; }; then echo .dockerignore; fi
}

# --- Gizlenecek yollar. Dosyalarının tamamı Olaf'a ait klasörler klasör olarak yazılır (imajda boş klasör kalmasın)
hidden_paths() {
    local p d rest top
    echo .olaf
    if [ -f .olaf/managed-paths ]; then
        tr -d '\r' < .olaf/managed-paths | grep . | LC_ALL=C sort > "$TMP/managed"
        while IFS= read -r p; do
            top="$p"; d=""; rest="$p"
            while [ "$rest" != "${rest#*/}" ]; do
                d="${d:+$d/}${rest%%/*}"; rest="${rest#*/}"
                if [ -d "$d" ] && [ -z "$(find "$d" -type f | LC_ALL=C sort | LC_ALL=C comm -23 - "$TMP/managed")" ]; then top="$d"; break; fi
            done
            echo "$top"
        done < "$TMP/managed"
    fi
    # Kullanıcının kişisel (git'te olmayan) dosyalarına eklenmiş Olaf satırları
    for p in CLAUDE.local.md .claude/settings.local.json; do
        if [ -f "$p" ] && grep -q 'AI OLAF TEAM\|olaf-budget' "$p" && ! is_tracked "$p"; then echo "$p"; fi
    done
}
hidden_paths | LC_ALL=C sort -u > "$TMP/paths"

# desired <dosya> : dosyanın olması gereken hâlini basar
desired() {
    local f="$1" begin="$BEGIN" slash="/"
    if [ -f "$f" ]; then strip_block < "$f" > "$TMP/base"; else : > "$TMP/base"; fi
    cat "$TMP/base"
    [ "$MODE" = remove ] && return 0
    [ "$f" = .vscodeignore ] && slash=""     # vsce baştaki / işaretini tanımaz
    if [ -s "$TMP/base" ] && [ -n "$(tail -c 1 "$TMP/base")" ]; then echo; begin="$BEGIN_NONL"; fi
    echo "$begin"
    sed "s|^|$slash|" "$TMP/paths"
    # Yoksayma dosyasının kendisi de Olaf'ın adını taşır. .git imaja giriyorsa izlenen dosyayı
    # gizleme: imajdaki "git describe --dirty" sonucu değişirdi.
    if ! is_tracked "$f" || grep -qE '^(\*\*/|/)?\.git/?[[:space:]]*$' "$TMP/base"; then echo "$slash$f"; fi
    echo "$END"
}
# Zorla stage edilmiş ama hiç commit edilmemiş Olaf dosyası da Olaf'ındır (kanca onu geri çıkarır)
only_olaf() { [ -f "$1" ] && ! { $IN_GIT && git cat-file -e "HEAD:$1" 2>/dev/null; } && [ -z "$(strip_block < "$1" | tr -d '[:space:]')" ]; }

npm_exposed() {
    [ -f package.json ] && [ ! -f .npmignore ] && [ "$(wc -l < "$TMP/paths")" -gt 1 ] &&
        ! grep -qE '"private"[[:space:]]*:[[:space:]]*true|"files"[[:space:]]*:' package.json &&
        grep -qE '"version"[[:space:]]*:' package.json
}

targets | grep -v '[[:space:]"\\]' > "$TMP/targets"

if [ "$MODE" = check ]; then
    while IFS= read -r f; do
        desired "$f" > "$TMP/new"
        cmp -s "$TMP/new" "$f" || echo "eksik $f"
    done < "$TMP/targets"
    npm_exposed && echo "npm"
    exit 0
fi

# write_if_changed <kaynak> <hedef> : izinleri koruyarak yazar
write_if_changed() { cmp -s "$1" "$2" || cat "$1" > "$2"; }
# set_block <dosya> <satırlar dosyası> : .git/info altındaki Olaf build bloğunu yeniler (satır yoksa kaldırır)
set_block() {
    [ -f "$1" ] || [ -s "$2" ] || return 0
    mkdir -p "$(dirname "$1")"; [ -f "$1" ] || : > "$1"
    strip_block < "$1" > "$TMP/info"
    if [ -s "$2" ]; then
        [ -n "$(tail -c 1 "$TMP/info")" ] && echo >> "$TMP/info"
        { echo "$BEGIN"; cat "$2"; echo "$END"; } >> "$TMP/info"
    fi
    write_if_changed "$TMP/info" "$1"
}

# --- 1) Git tarafı dosyalara blok yazılmadan önce hazır olmalı (blok bir an bile diff'te görünmesin)
if $IN_GIT && [ "$MODE" = apply ] && [ -s "$TMP/targets" ]; then
    {
        echo '# AI Olaf Team: yoksayma dosyalarindaki yerel Olaf blogunu commit ve diff disinda tutar'
        echo '[filter "olaf-build"]'
        printf '\tclean = "%s"\n' "$(printf '%s' "(cat; echo x) | LC_ALL=C awk '$STRIP'" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"
    } > "$TMP/conf"
    write_if_changed "$TMP/conf" ".git/$GIT_CONF"
    git config --local --get-all include.path 2>/dev/null | grep -qxF "$GIT_CONF" || git config --local --add include.path "$GIT_CONF"
    sed -e 's|^|/|' -e 's|$| filter=olaf-build|' "$TMP/targets" > "$TMP/attr"
    set_block .git/info/attributes "$TMP/attr"
fi

# --- 2) Yoksayma dosyaları
: > "$TMP/created"
COUNT=0
while IFS= read -r f; do
    # Dockerfile kaldırılmışsa Olaf'ın oluşturduğu .dockerignore da gereksizdir
    if only_olaf "$f" && { [ "$MODE" = remove ] || { [ "$f" = .dockerignore ] && ! $HAS_DOCKERFILE; }; }; then rm -f -- "$f"; continue; fi
    [ "$MODE" = remove ] && [ ! -f "$f" ] && continue
    desired "$f" > "$TMP/new"
    if ! cmp -s "$TMP/new" "$f"; then
        cat "$TMP/new" > "$f"
        # Boyut değiştiği için git dosyayı "değişmiş" sanır; içerik (filtreden sonra) index'le aynıysa kaydı tazele
        if is_tracked "$f" && [ "$(git hash-object --path="$f" -- "$f" 2>/dev/null)" = "$(git rev-parse -q --verify ":$f" 2>/dev/null)" ]; then
            # Eski tarih: git yeni yazılmış dosyanın kaydına güvenmez, her status'ta filtreyi yeniden çalıştırır.
            # Filtreleri çalıştırmayan araçlar (ör. korumalı git kullanan yapay zekâ araçları) bloğu o an görürdü.
            touch -t 202001010000 "$f" 2>/dev/null || true
            git update-index -- "$f" 2>/dev/null || true
        fi
    fi
    COUNT=$((COUNT + 1))
    if only_olaf "$f"; then echo "$f" >> "$TMP/created"; fi
done < "$TMP/targets"

# --- 3) Olaf'ın oluşturduğu dosyaları git'ten gizle; geri alma
if [ "$MODE" = apply ] && [ -f "$PATHS_FILE" ]; then
    while IFS= read -r f; do
        if [ -f "$f" ] && ! is_tracked "$f" && ! grep -qxF "$f" "$TMP/created"; then
            echo "ℹ️  [AI Olaf Team] $f dosyasına kendi satırlarınızı eklemişsiniz; artık git'te görünür, commit edebilirsiniz (Olaf satırları commit'e girmez)."
        fi
    done < "$PATHS_FILE"
fi
if [ -s "$TMP/created" ]; then write_if_changed "$TMP/created" "$PATHS_FILE"; else rm -f -- "$PATHS_FILE"; fi
if $IN_GIT; then
    sed 's|^|/|' "$TMP/created" > "$TMP/excl"
    set_block .git/info/exclude "$TMP/excl"
    if [ "$MODE" = remove ] || [ ! -s "$TMP/targets" ]; then
        : > "$TMP/none"
        set_block .git/info/attributes "$TMP/none"
        [ -s .git/info/attributes ] || rm -f -- .git/info/attributes
        git config --local --unset-all include.path '^olaf-build\.gitconfig$' 2>/dev/null || true
        rm -f -- ".git/$GIT_CONF"
    fi
fi

# --- Bilgi
if [ "$MODE" = remove ]; then say "✓ Build gizleme kapalı: Olaf satırları yoksayma dosyalarından kaldırıldı."; exit 0; fi
if [ "$COUNT" -gt 0 ]; then
    say "✓ Olaf build çıktılarından gizlendi: $(tr '\n' ' ' < "$TMP/targets")(git'te görünmez)"
    if $IN_GIT && $HAS_DOCKERFILE && ! grep -qE '^(\*\*/|/)?\.git/?[[:space:]]*$' .dockerignore 2>/dev/null; then
        say "   ⚠️  .dockerignore içinde .git yok: build .git klasörünü de kopyalıyorsa Olaf'ın kancaları orada görünür. .dockerignore dosyanıza .git satırı ekleyin."
    fi
else
    say "✓ Olaf'ı alabilecek bir build dosyası (Dockerfile, .npmignore vb.) yok."
fi
if npm_exposed; then
    say "   ⚠️  npm paketi: package.json içinde \"files\" listesi yok; npm publish kökteki Olaf dosyalarını (ör. AGENTS.md) alır. \"files\" ekleyin veya yayınlanmayacaksa \"private\": true yazın."
fi
exit 0
