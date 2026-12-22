#!/bin/sh
# Runs every bot strategy in parallel. Usage: tools/balance.sh [runs]
cd "$(dirname "$0")/.." || exit 1
for s in maze casual wide mono; do
	godot --headless -s tests/balance_bot.gd -- "$s" 1 "${1:-6}" > "/tmp/balance_$s.txt" 2>&1 &
done
wait
grep -hE "ERROR|seed" /tmp/balance_maze.txt /tmp/balance_casual.txt /tmp/balance_wide.txt /tmp/balance_mono.txt | sort | uniq -c | cut -c1-420
