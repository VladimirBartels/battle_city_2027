#!/bin/sh
# Imports changed project files and runs the tests, several processes side by side. With arguments, which are passed to
# the runner, there is only one process.
tools=$(cd "$(dirname "$0")" && pwd) || exit 1
root=$(dirname "$tools")
if ! import_log=$("$tools/godot.sh" --headless --path "$root" --import 2>&1); then
	printf '%s\n' "$import_log" >&2
	exit 1
fi
# If run_tests.gd fails to parse, Godot exits with code 0. So a file confirms success as well.
temp=$(mktemp -d) || exit 1
trap 'rm -rf "$temp"' EXIT
# The frames follow each other without waiting, each of them 1/100 s of the game. Not a multiple of the 60 ticks, so
# that there are frames between two ticks as in real life.
frames=100

run() {
	number=$1
	shift
	"$tools/godot.sh" --headless --fixed-fps "$frames" --path "$root" --script res://tests/run_tests.gd -- \
		"--frames=$frames" "--done-file=$temp/done$number" "$@"
	code=$?
	if [ "$code" -eq 0 ] && [ ! -e "$temp/done$number" ]; then
		echo "The test runner did not complete" >&2
		return 1
	fi
	return "$code"
}

if [ $# -gt 0 ]; then
	run 1 "$@"
	exit $?
fi
parts=4
processes=
trap 'kill $processes 2>/dev/null; rm -rf "$temp"; exit 130' INT TERM
for part in $(seq "$parts"); do
	run "$part" "--part=$part/$parts" >"$temp/log$part" 2>&1 &
	processes="$processes $!"
done
result=0
for process in $processes; do
	wait "$process" || result=1
done
for part in $(seq "$parts"); do
	grep -vE '^Godot Engine|^$|^Tests: ' "$temp/log$part"
done
cat "$temp"/log* | awk '/^Tests: /{tests += $2; failures += $4} END {printf "Tests: %d, failures: %d\n", tests, failures}'
exit "$result"
