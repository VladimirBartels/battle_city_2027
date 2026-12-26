#!/bin/sh
# Starts the relay for playing with a friend on this computer. Options: see tools/relay/relay.gd. Ctrl+C ends it.
tools=$(cd "$(dirname "$0")" && pwd) || exit 1
exec "$tools/godot.sh" --headless --path "$(dirname "$tools")" --script res://tools/relay/relay.gd -- "$@"
