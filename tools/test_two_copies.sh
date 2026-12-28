#!/bin/sh
# Two copies of the whole game in processes of their own play the campaign with each other through the local relay,
# driven by bots, without windows. Succeeds if both had the same battle in every tick. It takes some minutes, depending
# on how often the bots lose. Options for the relay come first, those for the copies after `--`, see
# tests/processes/friend_player.gd: tools/test_two_copies.sh --delay=50 -- --wins=2
# A level of difficulty for each copy: tools/test_two_copies.sh -- --wins=5 --level=hard --friend-level=easy
# The length of a game in the same way: --length=10 --friend-length=30. Without it the longest one is played.
#
# With --relay=<address> it uses that relay instead of a local one, always at real speed: a relay on the internet limits
# the messages and counts them. After a deployment: tools/test_two_copies.sh --relay=wss://... -- --wins=2 --rest=25
tools=$(cd "$(dirname "$0")" && pwd) || exit 1
root=$(dirname "$tools")
temp=$(mktemp -d) || exit 1
relay=
first=
second=
finish() {
	trap - EXIT INT TERM
	for process in $first $second $relay; do
		kill "$process" 2>/dev/null
		# Otherwise the shell reports its end.
		wait "$process" 2>/dev/null
	done
	rm -rf "$temp"
}
trap finish EXIT
trap 'exit 130' INT TERM

relay_options=
address=
speed=
while [ $# -gt 0 ] && [ "$1" != -- ]; do
	case "$1" in
	--relay=*)
		address=${1#--relay=}
		speed=--real-time
		;;
	*) relay_options="$relay_options $1" ;;
	esac
	shift
done
[ $# -gt 0 ] && shift

"$tools/godot.sh" --headless --path "$root" --import >/dev/null 2>&1
# Nothing here may touch the settings of the user.
mkdir "$temp/home"
export HOME="$temp/home"
if [ -z "$address" ]; then
	# shellcheck disable=SC2086
	"$tools/relay.sh" --port=0 --stats $relay_options >"$temp/relay" 2>&1 &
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
fi
copy() {
	"$tools/godot.sh" --headless --path "$root" --script res://tests/processes/friend_player.gd -- "--relay=$address" "--code-file=$temp/code" $speed "$@"
}
copy "$@" >"$temp/first" 2>&1 &
first=$!
copy --join "$@" >"$temp/second" 2>&1 &
second=$!
code=0
wait "$first" || code=1
wait "$second" || code=1
for number in first second; do
	echo "== $number copy"
	grep -v '^Godot Engine\|^$' "$temp/$number"
	grep '^battle over\|^played' "$temp/$number" >"$temp/$number.result"
	if grep -q 'ERROR:\|Parse Error' "$temp/$number"; then
		code=1
	fi
done
[ -z "$relay" ] || tail -n 1 "$temp/relay"
if ! cmp -s "$temp/first.result" "$temp/second.result"; then
	echo "The two copies did not play the same" >&2
	code=1
elif ! grep -q '^played' "$temp/first.result"; then
	echo "The two copies did not come to the end" >&2
	code=1
fi
[ "$code" -eq 0 ] && echo "Both copies played the same battles"
exit "$code"
