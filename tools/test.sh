#!/bin/sh
# Импортирует изменённые файлы проекта и запускает тесты. Аргументы передаются запускателю.
tools=$(cd "$(dirname "$0")" && pwd) || exit 1
root=$(dirname "$tools")
if ! import_log=$("$tools/godot.sh" --headless --path "$root" --import 2>&1); then
	printf '%s\n' "$import_log" >&2
	exit 1
fi
# Если run_tests.gd не разбирается, Godot выходит с кодом 0. Поэтому успех подтверждает ещё и файл.
temp=$(mktemp -d) || exit 1
trap 'rm -rf "$temp"' EXIT
"$tools/godot.sh" --headless --path "$root" --script res://tests/run_tests.gd -- "--done-file=$temp/done" "$@"
code=$?
if [ "$code" -eq 0 ] && [ ! -e "$temp/done" ]; then
	echo "Запускатель тестов не отработал" >&2
	exit 1
fi
exit "$code"
