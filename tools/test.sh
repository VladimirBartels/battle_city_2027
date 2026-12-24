#!/bin/sh
# Imports changed project files and runs the tests. Arguments are passed to the runner.
tools=$(cd "$(dirname "$0")" && pwd) || exit 1
root=$(dirname "$tools")
if ! import_log=$("$tools/godot.sh" --headless --path "$root" --import 2>&1); then
	printf '%s\n' "$import_log" >&2
	exit 1
fi
# If run_tests.gd fails to parse, Godot exits with code 0. So a file confirms success as well.
temp=$(mktemp -d) || exit 1
trap 'rm -rf "$temp"' EXIT
"$tools/godot.sh" --headless --path "$root" --script res://tests/run_tests.gd -- "--done-file=$temp/done" "$@"
code=$?
if [ "$code" -eq 0 ] && [ ! -e "$temp/done" ]; then
	echo "The test runner did not complete" >&2
	exit 1
fi
exit "$code"
