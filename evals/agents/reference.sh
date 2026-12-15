#!/usr/bin/env bash
# Kalite testi ajanı: örnek çözüm. Görevin reference/ klasörünü projeye kopyalar,
# reference.remove içindeki yolları siler. Token harcamaz; puanlamanın doğru
# çalıştığını (örnek çözüm tam puan almalı) sınamak için kullanılır.
set -eo pipefail
WORK="$1"; OUT="$3"
[ -d "$TASK_DIR/reference" ] && cp -R "$TASK_DIR/reference/." "$WORK/"
[ -f "$TASK_DIR/reference.remove" ] && ( cd "$WORK" && xargs rm -rf < "$TASK_DIR/reference.remove" )
ans=""; [ -f "$TASK_DIR/reference.answer.md" ] && ans="$(cat "$TASK_DIR/reference.answer.md")"
jq -n --arg r "$ans" '{type: "result", result: $r, num_turns: 0, total_cost_usd: 0,
  usage: {input_tokens: 0, output_tokens: 0, cache_read_input_tokens: 0, cache_creation_input_tokens: 0}}' > "$OUT"
