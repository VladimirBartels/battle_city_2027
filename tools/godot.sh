#!/bin/sh
# Runs Godot with the given arguments. Search order: $GODOT, PATH, /Applications.
app=/Applications/Godot.app/Contents/MacOS/Godot
if [ -n "$GODOT" ]; then
	exec "$GODOT" "$@"
elif command -v godot >/dev/null 2>&1; then
	exec godot "$@"
elif [ -x "$app" ]; then
	exec "$app" "$@"
fi
echo "Godot not found: set its path in the GODOT variable." >&2
exit 127
