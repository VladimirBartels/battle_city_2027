#!/bin/sh
# Two copies of the game side by side on this Mac, to try out a game with a friend. Starts the relay as well and stops
# it when both copies are closed. The right copy is silent and keeps its settings in a file of its own.
# Options go to the relay: --delay=100 --jitter=20 imitates a slow connection.
tools=$(cd "$(dirname "$0")" && pwd) || exit 1
root=$(dirname "$tools")
port=8765
log=$(mktemp) || exit 1
relay=
left=
right=
# Only what was started here.
finish() {
	trap - EXIT INT TERM
	for process in $left $right $relay; do
		kill "$process" 2>/dev/null
		# Otherwise the shell reports its end.
		wait "$process" 2>/dev/null
	done
	rm -f "$log"
}
trap finish EXIT
trap 'exit 130' INT TERM

"$tools/godot.sh" --headless --path "$root" --import >/dev/null 2>&1
"$tools/relay.sh" "--port=$port" --limit "$@" >"$log" 2>&1 &
relay=$!
tries=0
until grep -q "Relay on" "$log"; do
	tries=$((tries + 1))
	if [ "$tries" -gt 50 ] || ! kill -0 "$relay" 2>/dev/null; then
		cat "$log" >&2
		echo "The relay does not start. Is another one running?" >&2
		exit 1
	fi
	sleep 0.2
done
address="--relay=ws://127.0.0.1:$port"
"$tools/godot.sh" --path "$root" -- "$address" --half=left &
left=$!
"$tools/godot.sh" --path "$root" --audio-driver Dummy -- "$address" --half=right --settings=user://settings_2.cfg &
right=$!
wait "$left" "$right"
