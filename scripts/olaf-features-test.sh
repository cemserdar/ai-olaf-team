#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Görev panosu, ortak bilgi, token bütçesi ve istatistik testleri
# ==============================================================================
# olaf-board / olaf-knowledge / olaf-budget / olaf-stats betiklerini geçici
# klasörlerde dener. pwsh kuruluysa aynı senaryolar PowerShell sürümüyle de
# çalıştırılır ve iki sürümün çıktıları ile ürettiği dosyalar karşılaştırılır.
# Ayrıca olaf-init --ide claude'un Claude Code kancalarını doğru kurduğunu sınar.
#
# Kullanım:  bash scripts/olaf-features-test.sh
# ==============================================================================
set -u

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export AI_OLAF_TEAM_DIR="$REPO"
WORK="$(mktemp -d)"
trap '[ -n "${KEEP:-}" ] || rm -rf "$WORK"' EXIT; [ -n "${KEEP:-}" ] && echo "WORK=$WORK"
PASS=0
FAIL=0
ok()   { PASS=$((PASS + 1)); echo "  ✓ $1"; }
bad()  { FAIL=$((FAIL + 1)); echo "  ✗ $1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

IMPLS=(sh)
if command -v pwsh >/dev/null 2>&1; then IMPLS+=(ps); else echo "(pwsh yok: yalnızca bash sürümü test ediliyor)"; fi

# run <impl> <betik-adı> <argümanlar...>  (betik-adı: olaf-board, olaf-knowledge ...)
run() {
    local impl="$1" name="$2"; shift 2
    if [ "$impl" = sh ]; then bash "$REPO/scripts/$name.sh" "$@"
    else pwsh -NoProfile -File "$REPO/scripts/$name.ps1" "$@"; fi
}

write_sprint() {
    mkdir -p "$1/.olaf/memory"
    cat > "$1/.olaf/memory/active-sprint.md" << 'EOF'
# ACTIVE SPRINT - Test

## KEY: sprint-goal
Hedef

## KEY: task-board
| Kulvar / Faz | Görev ID | Açıklama | Ajan | Bağımlılık | Mod | Durum | Çıktı |
| :--- | :--- | :--- | :--- | :--- | :--- | :---: | :--- |
| Track 1 | `TASK-01` | API yaz | `@backend` | - | Paralel | Bekliyor | - |
| Track 2 | `TASK-02` | Ekran | `@mobile` | - | Paralel | Bekliyor | - |
| Track 3 | `TASK-03` | Entegrasyon testi | `@qa` | `TASK-01`, `TASK-02` | Sıralı | Bekliyor | - |

## KEY: communication-notes
- -

## KEY: memory-checklist
- [ ] x
EOF
}

# Claude Code oturum kaydı örneği (ana sohbet + iki alt ajan çağrısı)
write_claude_fixture() {
    local d="$1"
    mkdir -p "$d/S1/subagents"
    cat > "$d/S1.jsonl" << 'EOF'
{"type":"user","isSidechain":false,"message":{"role":"user","content":"başla"},"sessionId":"S1"}
{"type":"assistant","isSidechain":false,"message":{"id":"msg_A","role":"assistant","content":[{"type":"text","text":"x \"input_tokens\":999999"}],"usage":{"input_tokens":100,"cache_creation_input_tokens":2000,"cache_read_input_tokens":5000,"output_tokens":50,"cache_creation":{"ephemeral_5m_input_tokens":2000}}},"sessionId":"S1"}
{"type":"assistant","isSidechain":false,"message":{"id":"msg_A","role":"assistant","content":[{"type":"tool_use","id":"toolu_1","name":"Task","input":{"description":"api","prompt":"TASK-01","subagent_type":"olaf-backend"}}],"usage":{"input_tokens":100,"cache_creation_input_tokens":2000,"cache_read_input_tokens":5000,"output_tokens":50}},"sessionId":"S1"}
{"type":"user","isSidechain":false,"message":{"role":"user","content":[{"tool_use_id":"toolu_1","type":"tool_result","content":[{"type":"text","text":"bitti"}]}]},"toolUseResult":{"status":"completed","agentId":"abc","totalTokens":9000,"usage":{"input_tokens":10,"output_tokens":300}},"sessionId":"S1"}
{"type":"assistant","isSidechain":false,"message":{"id":"msg_B","role":"assistant","content":[{"type":"tool_use","id":"toolu_2","name":"Agent","input":{"description":"docs","prompt":"x","subagent_type":"olaf-docs"}}],"usage":{"input_tokens":10,"cache_creation_input_tokens":500,"cache_read_input_tokens":7000,"output_tokens":80}},"sessionId":"S1"}
{"type":"user","isSidechain":false,"message":{"role":"user","content":[{"tool_use_id":"toolu_2","type":"tool_result","content":[{"type":"text","text":"ok"}]}]},"toolUseResult":{"status":"completed","totalTokens":4000,"usage":{"output_tokens":120}},"sessionId":"S1"}
{"type":"assistant","isSidechain":true,"message":{"id":"msg_side","usage":{"input_tokens":500000,"output_tokens":1}},"sessionId":"S1"}
bozuk satır
EOF
    cat > "$d/S1/subagents/agent-abc.jsonl" << 'EOF'
{"type":"assistant","isSidechain":true,"message":{"id":"m1","usage":{"input_tokens":3000,"cache_creation_input_tokens":1000,"cache_read_input_tokens":0,"output_tokens":200}}}
{"type":"assistant","isSidechain":true,"message":{"id":"m2","usage":{"input_tokens":500,"cache_creation_input_tokens":200,"cache_read_input_tokens":4000,"output_tokens":300}}}
{"type":"assistant","isSidechain":true,"message":{"id":"m2","usage":{"input_tokens":500,"cache_creation_input_tokens":200,"cache_read_input_tokens":4000,"output_tokens":300}}}
EOF
}
# Tek satırlık kayıt: son ana yanıtın bağlamı = 1105 + <önbellekten>
write_transcript() {
    printf '{"type":"assistant","isSidechain":false,"message":{"id":"m","usage":{"input_tokens":5,"cache_creation_input_tokens":1000,"cache_read_input_tokens":%s,"output_tokens":100}},"sessionId":"S1"}\n' "$2" > "$1"
}

for impl in "${IMPLS[@]}"; do
    echo "== [$impl] A. Görev panosu (olaf-board) =="
    P="$WORK/board-$impl"; write_sprint "$P"; cd "$P" || exit 1
    out="$(run "$impl" olaf-board next --agent qa --root "$P" 2>&1)"
    check "bağımlılığı bitmemiş görev 'next' listesinde yok" '[ "$out" = "Hazır görev yok." ]'
    run "$impl" olaf-board claim TASK-03 --agent qa --root "$P" > /dev/null 2>&1; rc=$?
    check "bağımlılığı bitmemiş görev alınamaz (rc=4)" '[ $rc -eq 4 ]'
    out="$(run "$impl" olaf-board claim task-01 --agent @backend --root "$P" 2>&1)"; rc=$?
    check "görev alındı" '[ $rc -eq 0 ] && grep -q "| \`TASK-01\` | API yaz | \`@backend\` | - | Paralel | Sürüyor | - |" .olaf/memory/active-sprint.md'
    run "$impl" olaf-board claim TASK-01 --agent db --root "$P" > /dev/null 2>&1; rc=$?
    check "başkasının aldığı görev alınamaz (rc=3)" '[ $rc -eq 3 ]'
    mkdir -p .olaf/outputs; : > .olaf/outputs/TASK-01-output.md
    run "$impl" olaf-board done TASK-01 --root "$P" > /dev/null 2>&1
    check "done: çıktı manifestosu bağlandı" 'grep -q "Tamamlandı | \`.olaf/outputs/TASK-01-output.md\` |" .olaf/memory/active-sprint.md'
    run "$impl" olaf-board handoff TASK-02 --to frontend --note "web'e taşındı" --root "$P" > /dev/null 2>&1
    check "handoff: ajan değişti, not yazıldı" 'grep -q "\`@frontend\` | - | Paralel | Bekliyor" .olaf/memory/active-sprint.md && grep -q "TASK-02: @mobile → @frontend: web.e taşındı" .olaf/memory/active-sprint.md && ! grep -qx -- "- -" .olaf/memory/active-sprint.md'
    out="$(run "$impl" olaf-board done TASK-02 --root "$P" 2>&1)"
    check "done: kilidi açılan görev bildirildi" 'echo "$out" | grep -q "Kilidi açıldı: TASK-03 @qa"'
    out="$(run "$impl" olaf-board next --agent qa --root "$P" 2>&1)"
    check "kilidi açılan görev 'next' listesinde" 'echo "$out" | grep -q "^TASK-03 | Bekliyor | @qa"'
    run "$impl" olaf-board add TASK-04 --agent docs --desc "README | güncelle" --deps task-03 --root "$P" > /dev/null 2>&1
    check "add: yeni satır tabloya eklendi (| karakteri temizlendi)" 'grep -q "| - | \`TASK-04\` | README / güncelle | \`@docs\` | \`TASK-03\` | Paralel | Bekliyor | - |" .olaf/memory/active-sprint.md'
    run "$impl" olaf-board block TASK-03 --note "test ortamı yok" --root "$P" > /dev/null 2>&1
    out="$(run "$impl" olaf-board list --root "$P" 2>&1)"
    check "list: yalnızca açık görevler" '[ "$(echo "$out" | wc -l | tr -d " ")" = 2 ] && echo "$out" | grep -q "TASK-03 | Bloke"'
    run "$impl" olaf-board list --all --root "$P" > "$WORK/board-$impl.out" 2>&1
    check "kilit bırakıldı" '[ ! -d .olaf/memory/.board.lock ]'

    echo "== [$impl] B. Paralel claim: yalnızca bir ajan kazanır =="
    P2="$WORK/race-$impl"; write_sprint "$P2"
    for i in 1 2 3 4; do run "$impl" olaf-board claim TASK-02 --agent "a$i" --root "$P2" > "$P2/r$i.log" 2>&1 & done; wait
    wins="$(grep -l "(Sürüyor)" "$P2"/r*.log | wc -l | tr -d ' ')"
    check "4 eş zamanlı claim'den 1'i başarılı" '[ "$wins" = 1 ]'

    echo "== [$impl] C. Projeler arası ortak bilgi (olaf-knowledge) =="
    export OLAF_HOME="$WORK/home-$impl"
    P3="$WORK/proje-$impl"; mkdir -p "$P3/.olaf/learned-skills"; cd "$P3" || exit 1
    printf '# backend\n\n## KEY: conventions\n<!-- updated: x -->\n- Servisler Result<T> döner, exception fırlatmaz.\n' > .olaf/learned-skills/backend-skills.md
    out="$(run "$impl" olaf-knowledge list 2>&1)"
    check "boş depo bildirildi" 'echo "$out" | grep -q "^Ortak bilgi yok"'
    run "$impl" olaf-knowledge add Flutter "Riverpod State" --text "- Riverpod 2 kullan.
- Testte ProviderContainer." --tags mobile > /dev/null 2>&1
    run "$impl" olaf-knowledge add flutter build --text "eski" > /dev/null 2>&1
    run "$impl" olaf-knowledge add flutter build --text "Release için --obfuscate" > /dev/null 2>&1
    check "ortak bilgi proje dışında (~/.olaf/knowledge)" '[ -f "$OLAF_HOME/knowledge/flutter.md" ] && [ ! -e .olaf/knowledge ]'
    check "aynı anahtar güncellendi, kopya yok" '[ "$(grep -c "^## KEY: build" "$OLAF_HOME/knowledge/flutter.md")" = 1 ] && ! grep -q eski "$OLAF_HOME/knowledge/flutter.md"'
    run "$impl" olaf-knowledge promote backend conventions > /dev/null 2>&1
    check "promote: proje skills bölümü kopyalandı" 'grep -q "^## KEY: proje-$impl-conventions" "$OLAF_HOME/knowledge/backend.md" && grep -q "Result<T>" "$OLAF_HOME/knowledge/backend.md"'
    out="$(run "$impl" olaf-knowledge search riverpod 2>&1)"
    check "search: tek satırlık özet" '[ "$out" = "flutter/riverpod-state: Riverpod 2 kullan." ]'
    out="$(run "$impl" olaf-knowledge search mobile riverpod 2>&1)"
    check "search: etiketle de bulunur (tüm kelimeler)" 'echo "$out" | grep -q "^flutter/riverpod-state"'
    out="$(run "$impl" olaf-knowledge get flutter riverpod-state 2>&1)"
    check "get: yalnızca bölüm gövdesi" '[ "$out" = "- Riverpod 2 kullan.
- Testte ProviderContainer." ]'
    run "$impl" olaf-knowledge rm flutter build > /dev/null 2>&1
    check "rm: bölüm silindi" '! grep -q "^## KEY: build" "$OLAF_HOME/knowledge/flutter.md"'
    cat "$OLAF_HOME/knowledge/backend.md" "$OLAF_HOME/knowledge/flutter.md" | sed "s/proje-$impl/proje-X/g" > "$WORK/kb-$impl.md"
    unset OLAF_HOME

    echo "== [$impl] D. Token bütçesi (olaf-budget) =="
    P4="$WORK/budget-$impl"; mkdir -p "$P4/.olaf/memory"; cd "$P4" || exit 1
    printf 'budget.limit=100000\nbudget.warn=80\n' > .olaf/config
    T="$P4/t.jsonl"; : > "$WORK/budget-$impl.out"
    hook() { printf '{"session_id":"S1","transcript_path":"%s","hook_event_name":"UserPromptSubmit"}' "$T" | run "$impl" olaf-budget --root "$P4" --hook prompt 2>&1; }
    write_transcript "$T" 50000; out="$(hook)"
    check "eşik altında kanca sessiz (0 token)" '[ -z "$out" ]'
    write_transcript "$T" 82000; out="$(hook)"; echo "$out" >> "$WORK/budget-$impl.out"
    check "uyarı eşiğinde bir kez uyarır" 'echo "$out" | grep -q "~83k token (sınır 100k)"'
    write_transcript "$T" 85000; out="$(hook)"
    check "uyarı tekrarlanmaz" '[ -z "$out" ]'
    write_transcript "$T" 101000; out="$(hook)"; echo "$out" >> "$WORK/budget-$impl.out"
    check "sınır aşılınca devir talimatı verir" 'echo "$out" | grep -q "handover.md yaz"'
    write_transcript "$T" 110000; out="$(hook)"
    check "devir talimatı her mesajda tekrarlanmaz" '[ -z "$out" ]'
    write_transcript "$T" 130000; out="$(hook)"
    check "+25k token sonra hatırlatır" 'echo "$out" | grep -q "~131k token"'
    write_transcript "$T" 20000; out="$(hook)"
    check "/compact sonrası sıfırlanır" '[ -z "$out" ] && grep -q "^S1 0 " .olaf/memory/.budget-state'
    printf 'budget.limit=0\n' > .olaf/config
    write_transcript "$T" 500000; out="$(hook)"
    check "budget.limit=0 kapatır" '[ -z "$out" ]'
    printf 'Hedef: X\n' > .olaf/memory/handover.md
    out="$(run "$impl" olaf-budget --root "$P4" --hook start 2>&1)"
    check "oturum başında okunmamış devir bağlama eklenir" 'echo "$out" | grep -qx "Hedef: X" && head -n 1 .olaf/memory/handover.md | grep -q "okundu:"'
    out="$(run "$impl" olaf-budget --root "$P4" --hook start 2>&1)"
    check "okunmuş devir tekrar eklenmez" '[ -z "$out" ]'
    printf 'budget.limit=100000\n' > .olaf/config
    write_transcript "$T" 85000
    if [ "$impl" = sh ]; then out="$(run sh olaf-budget --root "$P4" --transcript "$T" 2>&1)"; else out="$(run ps olaf-budget -Root "$P4" -Transcript "$T" 2>&1)"; fi
    echo "$out" >> "$WORK/budget-$impl.out"
    check "rapor modu bağlamı gösterir" 'echo "$out" | grep -q "^Bağlam: 86105 token (%86)"'

    echo "== [$impl] E. Kullanım istatistiği (olaf-stats) =="
    P5="$WORK/stats-$impl"; write_sprint "$P5"; cd "$P5" || exit 1
    write_claude_fixture "$WORK/claude-$impl"
    mkdir -p .olaf/memory/archive .olaf/base-agents .olaf/learned-skills
    printf '| a | `TASK-10` | eski | `@backend` | - | P | Tamamlandı | - |\n| a | `TASK-11` | eski | `@backend` | - | P | Tamamlandı | - |\n| a | `TASK-12` | eski | `@qa` | - | P | Tamamlandı | - |\n' > .olaf/memory/archive/sprint-2026-11.md
    head -c 3200 /dev/zero | tr '\0' a > .olaf/base-agents/04-backend-agent.md
    if [ "$impl" = sh ]; then out="$(run sh olaf-stats --root "$P5" --claude-dir "$WORK/claude-$impl" 2>&1)"
    else out="$(run ps olaf-stats -Root "$P5" -ClaudeDir "$WORK/claude-$impl" 2>&1)"; fi
    echo "$out" | sed "s#$WORK/claude-$impl#CLAUDE#" > "$WORK/stats-$impl.out"
    if [ "$impl" = sh ] && ! command -v jq >/dev/null 2>&1; then
        check "jq yoksa bildirilir" 'echo "$out" | grep -q "jq bulunamadı"'
    else
        check "ana sohbet: tekrar eden mesaj bir kez sayılır, yan zincir hariç" 'echo "$out" | grep -Eq "ana sohbet \(oturum\) +1 +2610 +12000 +130 +14740"'
        check "alt ajan: ayrıntılı kayıttan toplanır" 'echo "$out" | grep -Eq "@backend +1 +4700 +4000 +500 +9200"'
        check "alt ajan: ayrıntı yoksa çağrı toplamı" 'echo "$out" | grep -Eq "@docs +1 +3880 +0 +120 +4000"'
    fi
    check "pano: biten görevler ajan başına" 'echo "$out" | grep -Eq "@backend +2 +1000" && echo "$out" | grep -Eq "@qa +1 +0"'
done

if [ ${#IMPLS[@]} -eq 2 ]; then
    echo "== F. bash ve PowerShell aynı sonucu üretiyor =="
    check "pano dosyası aynı" 'cmp -s "$WORK/board-sh/.olaf/memory/active-sprint.md" "$WORK/board-ps/.olaf/memory/active-sprint.md"'
    check "pano çıktısı aynı" 'cmp -s "$WORK/board-sh.out" "$WORK/board-ps.out"'
    check "ortak bilgi dosyaları aynı" 'cmp -s "$WORK/kb-sh.md" "$WORK/kb-ps.md"'
    check "bütçe mesajları aynı" 'cmp -s "$WORK/budget-sh.out" "$WORK/budget-ps.out"'
    if command -v jq >/dev/null 2>&1; then
        check "istatistik çıktısı aynı" 'cmp -s "$WORK/stats-sh.out" "$WORK/stats-ps.out"'
    fi
fi

echo "== G. olaf-init --ide claude: Claude Code kancaları =="
INIT_IMPLS=(sh); [ ${#IMPLS[@]} -eq 2 ] && INIT_IMPLS+=(ps)
for impl in "${INIT_IMPLS[@]}"; do
    init() { if [ "$impl" = sh ]; then bash "$REPO/scripts/olaf-init.sh" "$@"; else pwsh -NoProfile -File "$REPO/scripts/olaf-init.ps1" "$@"; fi; }
    R="$WORK/init-$impl"; rm -rf "$R"; mkdir -p "$R"; git -C "$R" init -q; cd "$R" || exit 1
    init --profile minimal --ide agents,claude > out.log 2>&1
    S=.claude/settings.local.json
    check "[$impl] yeni betikler .olaf/scripts içinde" '[ -f .olaf/scripts/olaf-board.sh ] && [ -f .olaf/scripts/olaf-knowledge.ps1 ] && [ -f .olaf/scripts/olaf-budget.sh ] && [ -f .olaf/scripts/olaf-stats.ps1 ]'
    check "[$impl] kanca dosyası yazıldı" 'grep -q "olaf-budget.sh\\\\\" --hook prompt" $S && grep -q "\"matcher\": \"startup|clear|compact\"" $S'
    check "[$impl] kanca dosyası git dışında" '[ -z "$(git status --porcelain --untracked-files=all | grep -v out.log)" ]'
    if [ "$impl" = sh ] || command -v jq >/dev/null 2>&1; then :; fi
    # Kullanıcının kendi ayar dosyası: Olaf kancaları eklenir, izinler korunur
    printf '{\n  "permissions": { "allow": ["Bash(npm test)"] }\n}\n' > $S
    init > out.log 2>&1
    if [ "$impl" = ps ] || command -v jq >/dev/null 2>&1; then
        check "[$impl] kullanıcı dosyasına kancalar eklendi, izin korundu" 'grep -q "Bash(npm test)" $S && grep -q "olaf-budget.sh" $S'
        init > out.log 2>&1
        check "[$impl] tekrar kurulum kancayı çoğaltmaz" '[ "$(grep -o "olaf-budget.sh" $S | wc -l | tr -d " ")" = 2 ]'
        init --ide agents > out.log 2>&1
        check "[$impl] claude kapatılınca yalnızca Olaf kancaları çıkar" '[ -f $S ] && grep -q "Bash(npm test)" $S && ! grep -q "olaf-budget" $S'
    fi
    rm -f $S
    init --ide agents,claude > out.log 2>&1
    init --ide agents > out.log 2>&1
    check "[$impl] Olaf'ın kendi kanca dosyası tamamen kaldırılır" '[ ! -e $S ] && [ ! -e .claude ]'
done

echo
echo "== olaf-model (hata geçmişine göre model) =="
unset CLAUDECODE   # testler Claude Code içinde de aynı sonucu versin
for impl in "${IMPLS[@]}"; do
    P="$WORK/model-$impl"; mkdir -p "$P/.olaf/memory"; L="$P/.olaf/memory/model-log.tsv"; O="$WORK/model-$impl.out"; : > "$O"
    printf 'ide=agents,claude\nmodel.docs=claude-haiku-5-5\nmodel.legal=inherit\n' > "$P/.olaf/config"
    printf '# x\npm\t01\tlarge\tr\nbackend\t04\tmedium\tr\nqa\t12\tmedium\tr\ndocs\t14\tclaude-haiku-5-5\tr\nlegal\t15\tinherit\tr\n' > "$P/.olaf/agents.tsv"
    m() { out="$(run "$impl" olaf-model "$@" --root "$P" 2>&1)"; rc=$?; printf '%s\n[%s]\n' "$out" "$rc" >> "$O"; }
    m report; check "[$impl] boş geçmiş" '[ $rc -eq 0 ] && [ "$out" = "Son 60 günde review kaydı yok." ]'
    m pick task-01 --agent backend; check "[$impl] normal iş: katmanın modeli" '[ "$out" = "sonnet | TASK-01 @backend | medium katmanı" ]'
    m pick TASK-01 --agent backend --level easy; check "[$impl] kolay iş: bir alt katman" 'case "$out" in "haiku |"*) true ;; *) false ;; esac'
    m pick TASK-01 --agent backend --level zor; check "[$impl] zor iş: bir üst katman" 'case "$out" in "opus |"*) true ;; *) false ;; esac'
    m pick TASK-01 --agent pm --level easy; check "[$impl] @pm kolay işte de yüksek model" 'case "$out" in "opus |"*) true ;; *) false ;; esac'
    m pick TASK-02 --agent docs; check "[$impl] elle seçilen model değişmez" 'case "$out" in "claude-haiku-5-5 | "*"elle seçili"*) true ;; *) false ;; esac'
    m pick TASK-03 --agent legal; m review TASK-03 --high 1; check "[$impl] inherit: model bilinmeden kayıt yok (rc=$rc)" '[ $rc -eq 2 ]'
    m review TASK-99 --high 1; check "[$impl] pick yoksa --agent/--model istenir (rc=$rc)" '[ $rc -eq 2 ]'
    m review TASK-01 --high -1; check "[$impl] geçersiz sayı reddedilir (rc=$rc)" '[ $rc -eq 2 ]'
    m pick TASK-01 --agent backend; m review TASK-01 --high 2 --note "a	b|c"
    m review TASK-01 --high 1 --medium 08 --low 4   # aynı işin ikinci incelemesi: tek iş
    m pick TASK-02 --agent backend; m review TASK-02 --medium 1
    m pick TASK-03 --agent backend; check "[$impl] 2 iş: henüz elenmez" 'case "$out" in "sonnet |"*) true ;; *) false ;; esac'
    m review TASK-03
    m report; check "[$impl] tablo: 3 iş, 3 yüksek, 9 orta, 6.0 puan, kullanma" 'echo "$out" | grep -Eq "^  @backend sonnet +3 +3 +9 +4 +6\.0  kullanma$"'
    m pick TASK-04 --agent backend; check "[$impl] çok hatalı model atlanır" 'case "$out" in "opus |"*"atlandı: sonnet | @backend için kullanma: sonnet") true ;; *) false ;; esac'
    m pick TASK-04 --agent qa; check "[$impl] başka ajan etkilenmez" 'case "$out" in "sonnet |"*) true ;; *) false ;; esac'
    m tiers --ide claude; check "[$impl] tiers yalnızca değişeni basar" '[ "$out" = "backend	large" ]'
    m tiers --ide gemini; check "[$impl] geçmiş araca özel" '[ -z "$out" ]'
    for n in 1 2 3; do m review TASK-2$n --agent backend --model claude-opus-5-6 --high 1; done
    m pick TASK-05 --agent backend; check "[$impl] hepsi kötüyse en az hatalısı" 'case "$out" in "opus |"*"uygun model kalmadı"*) true ;; *) false ;; esac'
    # Cursor / Copilot / Codex: model alt ajan dosyasına yazılır
    mkdir -p "$P/.cursor/agents" "$P/.github/agents" "$P/.codex/agents"
    printf -- '---\nname: olaf-qa\nmodel: grok-4.7\n---\nmodel: gövde\n' | tee "$P/.cursor/agents/olaf-qa.md" > "$P/.github/agents/olaf-qa.agent.md"
    printf 'name = "olaf-qa"\ndeveloper_instructions = """\nmodel = "gövde"\n"""\n' > "$P/.codex/agents/olaf-qa.toml"
    m pick TASK-08 --agent qa --ide cursor --level easy; check "[$impl] Cursor dosyasına yazılır, gövde değişmez" 'case "$out" in "composer-2.5 |"*) true ;; *) false ;; esac && [ "$(grep -c "^model: composer-2.5$" "$P/.cursor/agents/olaf-qa.md")" = 1 ] && grep -qx "model: gövde" "$P/.cursor/agents/olaf-qa.md"'
    m pick TASK-08 --agent qa --ide copilot; check "[$impl] Copilot dosyasına yazılır" 'grep -qx "model: claude-sonnet-5.5" "$P/.github/agents/olaf-qa.agent.md"'
    m pick TASK-08 --agent qa --ide codex; check "[$impl] Codex dosyasına model satırı eklenir" '[ "$(sed -n 2p "$P/.codex/agents/olaf-qa.toml")" = "model = \"gpt-6.2-sol\"" ] && grep -qx "model = \"gövde\"" "$P/.codex/agents/olaf-qa.toml"'
    for n in 1 2 3; do m pick TASK-3$n --agent qa --ide codex; m review TASK-3$n --high 1; done
    m pick TASK-34 --agent qa --ide codex; check "[$impl] Codex'te de çok hatalı model atlanır" 'case "$out" in "gpt-6.3-astra |"*"kullanma: gpt-sol") true ;; *) false ;; esac && grep -qx "model = \"gpt-6.3-astra\"" "$P/.codex/agents/olaf-qa.toml"'
    echo 'tier.codex.large=gpt-6.1-terra' >> "$P/.olaf/config"
    m pick TASK-35 --agent qa --ide codex; check "[$impl] tier.codex.large ayarı geçerli" 'case "$out" in "gpt-6.1-terra |"*) true ;; *) false ;; esac'
    m pick TASK-36 --agent backend --ide cursor; m review TASK-36; check "[$impl] alt ajan dosyası yoksa model kaydı tahmin edilmez (rc=$rc)" '[ $rc -eq 2 ]'
    sed -i.bak 's/^ide=.*/ide=agents,cursor,codex/' "$P/.olaf/config"
    m pick TASK-37 --agent qa; check "[$impl] birden çok araçta --ide istenir (rc=$rc)" '[ $rc -eq 2 ]'
    sed -i.bak 's/^ide=.*/ide=agents,claude/' "$P/.olaf/config"
    cat "$P/.cursor/agents/olaf-qa.md" "$P/.github/agents/olaf-qa.agent.md" "$P/.codex/agents/olaf-qa.toml" >> "$O"
    m pick TASK-06 --agent backend --ide none; m review TASK-06 --high 1; check "[$impl] model verilemeyen araç: --model istenir (rc=$rc)" '[ $rc -eq 2 ]'
    m review TASK-06 --high 1 --model gpt-5; check "[$impl] gerçek model adıyla kayıt" '[ $rc -eq 0 ]'
    m report
    for n in 1 2 3; do printf '2020-01-0%s\treview\tESKI-%s\tqa\tsonnet\t9\t0\t0\t\n' $n $n >> "$L"; done
    m pick TASK-07 --agent qa; check "[$impl] 60 günden eski kayıt sayılmaz" 'case "$out" in "sonnet |"*) true ;; *) false ;; esac'
    check "[$impl] not alanı satırı bozmaz" '[ "$(awk -F"\t" "NF != 9" "$L" | wc -l | tr -d " ")" = 0 ]'
done
if [ ${#IMPLS[@]} -gt 1 ]; then
    check "bash ve PowerShell: aynı çıktı ve aynı kayıt" 'diff "$WORK/model-sh.out" "$WORK/model-ps.out" && diff "$WORK/model-sh/.olaf/memory/model-log.tsv" "$WORK/model-ps/.olaf/memory/model-log.tsv"'
fi

echo
echo "TEST ÖZETİ: $PASS GEÇTİ, $FAIL BAŞARISIZ"
[ "$FAIL" -eq 0 ]
