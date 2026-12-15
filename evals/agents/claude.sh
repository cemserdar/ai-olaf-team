#!/usr/bin/env bash
# Kalite testi ajanı: Claude Code (gerçek çalıştırma).
# Kullanım: claude.sh <çalışma klasörü> <prompt dosyası> <çıktı json>
# Ortam: OLAF_EVAL_MODEL (isteğe bağlı ana model), MAX_TURNS, ANTHROPIC_API_KEY (veya oturum açılmış claude)
# Çıktı: claude -p --output-format json sonucu (result, usage, modelUsage, total_cost_usd, num_turns).
set -eo pipefail
WORK="$1"; PROMPT_FILE="$2"; OUT="$3"
command -v claude >/dev/null 2>&1 || { echo "HATA: claude CLI yok (npm i -g @anthropic-ai/claude-code)" >&2; exit 2; }
args=(-p "$(cat "$PROMPT_FILE")" --output-format json --max-turns "${MAX_TURNS:-40}"
      --permission-mode bypassPermissions --no-session-persistence)
[ -n "${OLAF_EVAL_MODEL:-}" ] && args+=(--model "$OLAF_EVAL_MODEL")
cd "$WORK"
claude "${args[@]}" < /dev/null > "$OUT"
