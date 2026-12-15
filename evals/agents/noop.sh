#!/usr/bin/env bash
# Kalite testi ajanı: hiçbir şey yapmaz. Puanlamanın boş çıktıya puan vermediğini sınar.
jq -n '{type: "result", result: "", num_turns: 0, total_cost_usd: 0, usage: {}}' > "$3"
