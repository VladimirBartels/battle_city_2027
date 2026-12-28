#!/bin/sh
# Shows the ceremony after the last stage without playing the whole campaign: the real game begins on the last stage and
# wins it after a second, with sample scores. "Play again" shows it once more.
#
#   tools/show_ceremony.sh [solo|computer|you|draw|friend]
#
# solo: one player (default). computer, you: a game with the computer that this side wins. draw: equal points.
# friend: two copies side by side with a small relay on this Mac, the right one is silent. Close both to end it.
tools=$(cd "$(dirname "$0")" && pwd) || exit 1
root=$(dirname "$tools")
show=${1:-solo}
case "$show" in
solo | computer | you | draw | friend) ;;
*)
	sed -n '/^#   tools/s/^# *//p' "$0" >&2
	exit 1
	;;
esac
"$tools/godot.sh" --headless --path "$root" --import >/dev/null 2>&1
# Another script can stand in, for example to take pictures.
script=${CEREMONY_SCRIPT:-res://tools/ceremony/show_ceremony.gd}
if [ "$show" != friend ]; then
	exec "$tools/godot.sh" --path "$root" --script "$script" -- "--show=$show"
fi

temp=$(mktemp -d) || exit 1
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
	rm -rf "$temp"
}
trap finish EXIT
trap 'exit 130' INT TERM
"$tools/relay.sh" --port=0 >"$temp/relay" 2>&1 &
relay=$!
tries=0
until grep -q "Relay on" "$temp/relay"; do
	tries=$((tries + 1))
	if [ "$tries" -gt 50 ]; then
		cat "$temp/relay" >&2
		exit 1
	fi
	sleep 0.2
done
address=$(sed -n 's/^Relay on //p' "$temp/relay")
"$tools/godot.sh" --path "$root" --script "$script" -- \
	--show=friend "--relay=$address" "--code-file=$temp/code" --half=left &
left=$!
"$tools/godot.sh" --path "$root" --audio-driver Dummy --script "$script" -- \
	--show=friend "--relay=$address" "--code-file=$temp/code" --join --half=right &
right=$!
wait "$left" "$right"
