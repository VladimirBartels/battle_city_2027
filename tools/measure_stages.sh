#!/bin/sh
# Measures how hard the stages are: a bot plays many battles on each, alone and with the computer as a partner, always
# with the lives of a new game and without stars. The same options give the same numbers. The bot is no human: compare
# the stages with each other, the numbers say little about a single one.
#
#   tools/measure_stages.sh [--stages=11-20] [--seeds=40] [--level=easy|medium|hard|expert]
#
# The default of 10 seeds takes about a minute and a half for all 30 stages. It is enough for the rows of five stages
# (about 7 points of error), but not for one stage (about 15). To design a stage, measure only that one with --seeds=40.
# Without --level it is medium.
#
# won, base, lives, limit: share of battles won, lost by the base, lost by lives, not over after 10 minutes.
# lost: lives lost by all players in a battle. seconds: of the game, for a battle.
tools=$(cd "$(dirname "$0")" && pwd) || exit 1
root=$(dirname "$tools")
"$tools/godot.sh" --headless --path "$root" --import >/dev/null 2>&1
temp=$(mktemp -d) || exit 1
parts=4
processes=
trap 'rm -rf "$temp"' EXIT
trap 'kill $processes 2>/dev/null; exit 130' INT TERM
for part in $(seq "$parts"); do
	"$tools/godot.sh" --headless --path "$root" --script res://tools/measure/measure_stages.gd -- \
		--seeds=10 "$@" "--part=$part/$parts" >"$temp/log$part" 2>&1 &
	processes="$processes $!"
done
result=0
for process in $processes; do
	wait "$process" || result=1
done
# Godot goes on after an error in a script.
if [ "$result" -ne 0 ] || grep -q 'ERROR' "$temp"/log*; then
	grep -hvE '^battle |^Godot Engine|^$' "$temp"/log* >&2
	exit 1
fi
cat "$temp"/log* | awk '
	function add(key) {
		count[key]++; ends[key, $5]++; lost[key] += $6; ticks[key] += $7
	}
	function share(key, end) { return sprintf("%5.0f%%", 100 * ends[key, end] / count[key]) }
	/^battle / {
		if ($2 > last) last = $2
		add($2 " " $3)
		five = int(($2 - 1) / 5) * 5
		add((five + 1) "-" (five + 5) " " $3)
	}
	# Only with all five stages: a part of them says nothing about the group.
	function group(first, kind,    stage) {
		for (stage = first; stage < first + 5; stage++) if (!((stage " " kind) in count)) return
		row(first "-" (first + 4), kind)
	}
	function row(title, kind,    key) {
		key = title " " kind
		if (key in count)
			printf "%-6s %-8s %7d %s %s %s %s %6.2f %8.0f\n", title, kind, count[key], share(key, "won"), share(key, "base"), \
				share(key, "lives"), share(key, "limit"), lost[key] / count[key], ticks[key] / count[key] / 60
	}
	END {
		if (!last) { print "No battles: check --stages and --seeds" > "/dev/stderr"; exit 1 }
		printf "%-6s %-8s %7s %6s %6s %6s %6s %6s %8s\n", "stage", "game", "battles", "won", "base", "lives", "limit", "lost", "seconds"
		for (k = 1; k <= 2; k++) {
			kind = k == 1 ? "alone" : "partner"
			for (stage = 1; stage <= last; stage++) row(stage, kind)
			for (stage = 1; stage <= last; stage += 5) group(stage, kind)
		}
	}'
