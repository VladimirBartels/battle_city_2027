#!/bin/sh
# Checks a relay from this computer, the local or a deployed one: tools/check_relay.sh wss://<address>
# Options: see tools/relay/check_relay.gd.
tools=$(cd "$(dirname "$0")" && pwd) || exit 1
exec "$tools/godot.sh" --headless --path "$(dirname "$tools")" --script res://tools/relay/check_relay.gd -- "$@"
