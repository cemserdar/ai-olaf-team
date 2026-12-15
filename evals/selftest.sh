#!/usr/bin/env bash
# ==============================================================================
# AI OLAF TEAM - Kalite testi altyapısının kendi testi (API anahtarı gerekmez, CI'da koşar)
# ==============================================================================
#  1. Örnek çözüm (reference) her görevde 100 almalı: kontroller doğru çözümü geçiriyor.
#  2. Boş ajan (noop) her görevde en fazla 20 almalı: kontroller yapılmamış işe puan vermiyor.
#  3. compare.sh düşüşü yakalamalı, düşüş yoksa geçmeli.
# ==============================================================================
set -eo pipefail
EVAL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
ok()  { PASS=$((PASS + 1)); echo "  ✓ $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  ✗ $1"; }

echo "== 1. Örnek çözümler tam puan almalı =="
bash "$EVAL_DIR/run-evals.sh" --agent reference --out "$TMP/ref.json" > "$TMP/ref.log" 2>&1 || { cat "$TMP/ref.log"; exit 1; }
while IFS=$'\t' read -r id sc; do
    [ "$sc" = 100 ] && ok "$id: $sc" || { bad "$id: $sc (100 bekleniyordu)"; grep -A20 "$id" "$TMP/ref.log" | grep "✗" || true; }
done < <(jq -r '.tasks[] | [.id, .score] | @tsv' "$TMP/ref.json")

echo "== 2. Boş çıktı puan almamalı =="
bash "$EVAL_DIR/run-evals.sh" --agent noop --out "$TMP/noop.json" > "$TMP/noop.log" 2>&1 || { cat "$TMP/noop.log"; exit 1; }
while IFS=$'\t' read -r id sc; do
    [ "$sc" -le 20 ] && ok "$id: $sc" || bad "$id: $sc (en fazla 20 bekleniyordu)"
done < <(jq -r '.tasks[] | [.id, .score] | @tsv' "$TMP/noop.json")

echo "== 3. compare.sh =="
jq '.version = "0.0.1" | .tasks |= map(.tokens.total = 1000) | .summary.tokens = 4000' "$TMP/ref.json" > "$TMP/old.json"
jq '.version = "0.0.2" | .tasks |= map(.tokens.total = 1100) | .summary.tokens = 4400' "$TMP/ref.json" > "$TMP/same.json"
jq '.version = "0.0.2" | .tasks[0].score = 80 | .summary.score = 95 | .tasks |= map(.tokens.total = 1000) | .summary.tokens = 4000' "$TMP/ref.json" > "$TMP/drop.json"
jq '.version = "0.0.2" | .tasks |= map(.tokens.total = 2000) | .summary.tokens = 8000' "$TMP/ref.json" > "$TMP/tokens.json"
bash "$EVAL_DIR/compare.sh" "$TMP/old.json" "$TMP/same.json" > /dev/null 2>&1 && ok "düşüş yok → 0" || bad "düşüş yokken başarısız oldu"
if bash "$EVAL_DIR/compare.sh" "$TMP/old.json" "$TMP/drop.json" > /dev/null 2>&1; then bad "20 puanlık düşüşü yakalamadı"; else ok "20 puan düşüş → 1"; fi
bash "$EVAL_DIR/compare.sh" "$TMP/old.json" "$TMP/tokens.json" > /dev/null 2>&1 && ok "token artışı yalnızca uyarı" || bad "token artışı varsayılan modda başarısız oldu"
if bash "$EVAL_DIR/compare.sh" --strict-tokens "$TMP/old.json" "$TMP/tokens.json" > /dev/null 2>&1; then bad "--strict-tokens token artışını yakalamadı"; else ok "--strict-tokens → 1"; fi
md="$(bash "$EVAL_DIR/compare.sh" --markdown "$TMP/old.json" "$TMP/drop.json" 2>/dev/null || true)"
grep -q "kalite düştü" <<< "$md" && ok "Markdown tablosu" || bad "Markdown tablosu"

# 4. Token sayımı: modelUsage (alt ajanlar dahil) ve usage biçimleri
mkdir -p "$TMP/agent"
cat > "$TMP/agent/fake.sh" <<'EOS'
#!/usr/bin/env bash
cat > "$3" <<'J'
{"type":"result","result":"tamam","num_turns":7,"total_cost_usd":0.42,
 "usage":{"input_tokens":1,"output_tokens":1},
 "modelUsage":{"claude-opus-5-5":{"inputTokens":100,"outputTokens":50,"cacheReadInputTokens":1000,"cacheCreationInputTokens":200},
               "claude-sonnet-5-5":{"inputTokens":10,"outputTokens":5,"cacheReadInputTokens":300,"cacheCreationInputTokens":0}}}
J
EOS
bash "$EVAL_DIR/run-evals.sh" --agent "$TMP/agent/fake.sh" --tasks api-docs --out "$TMP/fake.json" > /dev/null 2>&1
[ "$(jq -r '.tasks[0].tokens.total' "$TMP/fake.json")" = 1665 ] && ok "token toplamı modelUsage'dan (1665)" || bad "token toplamı: $(jq -c '.tasks[0].tokens' "$TMP/fake.json")"
[ "$(jq -r '.tasks[0].turns' "$TMP/fake.json")" = 7 ] && ok "tur sayısı" || bad "tur sayısı"

echo ""
echo "Sonuç: $PASS geçti, $FAIL kaldı"
[ "$FAIL" -eq 0 ]
