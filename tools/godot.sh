#!/bin/sh
# Запускает Godot с переданными аргументами. Порядок поиска: $GODOT, PATH, /Applications.
app=/Applications/Godot.app/Contents/MacOS/Godot
if [ -n "$GODOT" ]; then
	exec "$GODOT" "$@"
elif command -v godot >/dev/null 2>&1; then
	exec godot "$@"
elif [ -x "$app" ]; then
	exec "$app" "$@"
fi
echo "Godot не найден: укажите путь в переменной GODOT." >&2
exit 127
