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
#   olaf-build-hide.sh [--quiet]   Gizle / güncelle; çıktı klasörlerine (dist/ vb.) kopyalanmış Olaf dosyalarını sil
#   olaf-build-hide.sh --check     Yalnızca denetle. Her sorun için bir satır: "eksik <dosya>", "temizle <klasör>"
#                                  (çıktı klasöründe Olaf kopyası), "kopya <klasör>", "betik <dosya:satır>"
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
GIT_CONF=build-local.gitconfig     # .git/ içinde; .git/config bunu include.path ile okur (adında Olaf geçmez, .git/config imaja girebilir)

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
    # .npmignore ve .gcloudignore yoksa OLUŞTURULMAZ: varlıkları .gitignore kurallarını devre dışı bırakır.
    # npm .npmignore yoksa .gitignore'u okur; blok oraya yazılır (repodaki .gitignore değişmez)
    if npm_exposed; then echo .gitignore; fi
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
# .git klasörü kopyalanırsa Olaf'ın orada bıraktığı dosyalar
GIT_TRACES=(hooks/pre-commit hooks/post-commit hooks/post-checkout hooks/post-merge info/exclude info/attributes "$GIT_CONF" worktrees)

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
    if $IN_GIT; then printf "$slash.git/%s\n" "${GIT_TRACES[@]}"; fi
    # Blok taşıyan yoksayma dosyaları da Olaf'ın adını taşır. .gitignore'a yazılırsa kullanıcının henüz
    # eklemediği dosyayı git'ten gizlerdi: orada yalnızca izlenen veya Olaf'ın oluşturduğu dosyalar.
    # .npmignore hiç gizlenmez: eksikliği, paketi imajın içinde yayınlayan projede gizli dosyaları sızdırırdı.
    while IFS= read -r t; do
        [ "$t" = .npmignore ] && continue
        if [ "$f" = .gitignore ] && { [ "$t" = .gitignore ] || { [ -f "$t" ] && ! is_tracked "$t" && ! only_olaf "$t"; }; }; then continue; fi
        echo "$slash$t"
    done < "$TMP/targets"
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
# Artık hedef olmayan .gitignore'da (ör. package.json'a "files" eklendi) blok kaldıysa çıkarılır
STALE_GITIGNORE=false
if [ -f .gitignore ] && ! grep -qx .gitignore "$TMP/targets" && grep -q '^# >>> AI OLAF TEAM - BUILD' .gitignore; then STALE_GITIGNORE=true; fi

# --- Klasörü doğrudan kopyalayan betikler ("cp -r . dist") yoksayma dosyası okumaz: kopyayı bul
list_dirs() {
    {
        # Aynı kurulumun kopyası: installed_at aynıdır (alt projedeki ayrı bir Olaf kurulumunda farklıdır)
        id="$(grep '^installed_at=' .olaf/version 2>/dev/null)"
        [ -n "$id" ] && find . -maxdepth 6 \( -name node_modules -o -name .git -o -path ./.olaf \) -prune -o -type d -name .olaf -print -prune 2>/dev/null |
            while IFS= read -r d; do grep -qxF "$id" "$d/version" 2>/dev/null && dirname "$d"; done
        # Yalnızca görünür dosyalar kopyalanmışsa ("cp -r ./* dist")
        for m in AGENTS.md CLAUDE.md GEMINI.md; do
            grep -qx "$m" .olaf/managed-paths 2>/dev/null || continue
            find . -maxdepth 6 \( -name node_modules -o -name .git -o -name .olaf \) -prune -o -type f -name "$m" ! -path "./$m" -print 2>/dev/null |
                while IFS= read -r c; do cmp -s "$m" "$c" && dirname "$c"; done
        done
    } | sed 's|^\./||' | LC_ALL=C sort -u
}
# Yalnızca build çıktısı olan klasör temizlenir; elle alınmış bir yedekteki hafızaya dokunulmaz
is_output() {
    [ -f "$1/.git" ] && return 1     # bağlı git worktree'si
    case "/$1/" in
        */dist/*|*/build/*|*/out/*|*/output/*|*/publish/*|*/release/*|*/public/*|*/www/*|*/_site/*|*/target/*|*/bin/*|*/deploy/*|*/package/*) return 0 ;;
    esac
    $IN_GIT && [ ! -e "$1/.git" ] && git check-ignore -q -- "$1" 2>/dev/null
}
# clean_copy <klasör> : Olaf kopyasını siler, projenin dosyalarına dokunmaz. Klasöre girilir ve yalnızca
# "./" ile başlayan yollar silinir: boş bir değişken bile proje kökünü ya da / dizinini hedefleyemez.
clean_copy() (
    root="$(pwd -P)"
    cd -- "$1" 2>/dev/null || exit 0
    case "$(pwd -P)" in "$root"/?*) ;; *) exit 0 ;; esac
    rm -rf ./.olaf
    if [ -f "$TMP/managed" ]; then
        while IFS= read -r p; do
            cmp -s "$root/$p" "./$p" || continue
            rm -f "./$p"
            while p="$(dirname "$p")" && [ "$p" != . ]; do rmdir "./$p" 2>/dev/null || break; done
        done < "$TMP/managed"
    fi
    for p in CLAUDE.local.md .claude/settings.local.json; do
        if grep -qx "$p" "$TMP/paths" && cmp -s "$root/$p" "./$p"; then rm -f "./$p"; fi
    done
    if [ -d ./.git ]; then
        for p in "${GIT_TRACES[@]}"; do [ "$p" = worktrees ] || rm -f "./.git/$p"; done
        rm -rf ./.git/worktrees
    fi
    { cat "$TMP/targets"; echo .gitignore; } | while IFS= read -r p; do
        grep -qs '^# >>> AI OLAF TEAM - BUILD' "./$p" || continue
        strip_block < "./$p" > "$TMP/copy"
        if [ -s "$TMP/copy" ]; then cat "$TMP/copy" > "./$p"; else rm -f "./$p"; fi
    done
)
# Proje kökünü toptan kopyalayan veya arşivleyen satırlar
copy_scripts() {
    find_project \( -name package.json -o -name Makefile -o -name makefile -o -name justfile -o -name 'Taskfile.y*ml' -o -name '*.sh' -o -name '*.ps1' -o -name '*.bat' -o -name '*.cmd' \) |
        while IFS= read -r f; do
            case "$f" in */*) is_output "$(dirname "$f")" && continue ;; esac
            grep -nE '(^|[^[:alnum:]_-])(cp +-[a-zA-Z]*[rRa][a-zA-Z]*( +-[^ ]+)* +\.(/\.?|/?\*)? |rsync +([^|;&]* )?\./? |zip +-[a-zA-Z]*r[a-zA-Z]* +[^ ]+ +\.(/?\*|/)?([" ;&]|$)|tar +[^|;&]* \.(/?\*|/)?([" ;&]|$)|(Copy-Item|Compress-Archive) +(-(Path|LiteralPath) +)?["'"'"']?(\.|\*|\.[\\/]\*?)["'"'"']? |(xcopy|robocopy) +\.[\\/]? )' "$f" 2>/dev/null |
                grep -v -e olaf -e ' -C ' | sed -e 's/:.*//' -e "s|^|$f:|"
        done
}

if [ "$MODE" = check ]; then
    while IFS= read -r f; do
        desired "$f" > "$TMP/new"
        cmp -s "$TMP/new" "$f" || echo "eksik $f"
    done < "$TMP/targets"
    $STALE_GITIGNORE && echo "eksik .gitignore"
    list_dirs | while IFS= read -r d; do if is_output "$d"; then echo "temizle $d"; else echo "kopya $d"; fi; done
    copy_scripts | sed 's/^/betik /'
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
        echo '[filter "build-local"]'
        printf '\tclean = "%s"\n' "$(printf '%s' "(cat; echo x) | LC_ALL=C awk '$STRIP'" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"
    } > "$TMP/conf"
    write_if_changed "$TMP/conf" ".git/$GIT_CONF"
    git config --local --get-all include.path 2>/dev/null | grep -qxF "$GIT_CONF" || git config --local --add include.path "$GIT_CONF"
    sed -e 's|^|/|' -e 's|$| filter=build-local|' "$TMP/targets" > "$TMP/attr"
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

if $STALE_GITIGNORE; then
    if only_olaf .gitignore; then rm -f ./.gitignore; else
        strip_block < .gitignore > "$TMP/new"; cat "$TMP/new" > .gitignore
        is_tracked .gitignore && [ "$(git hash-object -- .gitignore)" = "$(git rev-parse -q --verify :.gitignore)" ] && git update-index -- .gitignore 2>/dev/null
    fi
fi
list_dirs > "$TMP/copies"
while IFS= read -r d; do
    if is_output "$d"; then clean_copy "$d"; say "✓ $d/ içine kopyalanmış Olaf dosyaları silindi."
    else say "   ⚠️  $d/ içinde Olaf'ın bir kopyası var; build çıktısı olduğu anlaşılamadı, silinmedi."; fi
done < "$TMP/copies"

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
        git config --local --unset-all include.path '^build-local\.gitconfig$' 2>/dev/null || true
        rm -f -- ".git/$GIT_CONF"
    fi
fi

# --- Bilgi
if [ "$MODE" = remove ]; then say "✓ Build gizleme kapalı: Olaf satırları yoksayma dosyalarından kaldırıldı."; exit 0; fi
if [ "$COUNT" -gt 0 ]; then
    say "✓ Olaf build çıktılarından gizlendi: $(tr '\n' ' ' < "$TMP/targets")(git'te görünmez)"
else
    say "✓ Olaf'ı alabilecek bir build dosyası (Dockerfile, .npmignore vb.) yok."
fi
SCRIPTS="$(copy_scripts | tr '\n' ' ')"
[ -z "$SCRIPTS" ] || say "   ⚠️  Proje klasörünü toptan kopyalayan betik: ${SCRIPTS}(çıktıdaki Olaf dosyalarını bu komut siler; arşive veya sunucuya giden kopyayı silemez)"
exit 0
