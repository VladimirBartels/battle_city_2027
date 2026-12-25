#!/bin/sh
# Builds build/macos/Battle City 2027.app and checks it. Works from any folder and deletes nothing outside build/macos.
# An existing app is replaced only when the new one has passed all checks.
set -eu
tools=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$tools")
name="Battle City 2027.app"
out="$root/build/macos"
# The bundle takes some names from the file name, so the new app has its final name in a folder of its own.
new="$out/new"
app="$new/$name"

fail() {
	echo "Build failed: $1" >&2
	exit 1
}

# Godot may exit with 0 after an error, so its output decides as well.
run() {
	what=$1
	shift
	code=0
	"$@" >"$temp/log" 2>&1 || code=$?
	if [ "$code" -ne 0 ] || grep -qE 'ERROR:|Parse Error' "$temp/log"; then
		grep -vE '\[ *[0-9]+% \]|\[ DONE \]' "$temp/log" >&2 || true
		fail "$what (exit code $code)"
	fi
}

plist() {
	plutil -extract "$1" raw "$app/Contents/Info.plist"
}

expect() {
	[ -n "$3" ] && [ "$2" = "$3" ] || fail "$1 is '$2', expected '$3'"
}

[ "$(uname)" = Darwin ] || fail "this script needs macOS"
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$root/project.godot")
bundle=$(sed -n 's/^application\/bundle_identifier="\(.*\)"$/\1/p' "$root/export_presets.cfg")

# 4.8.stable.official.6b1d9928d -> 4.8.stable
godot_version=$("$tools/godot.sh" --version | tail -n 1 | sed -E 's/\.[^.]+\.[^.]+$//')
templates="$HOME/Library/Application Support/Godot/export_templates/$godot_version"
[ -f "$templates/macos.zip" ] || fail "the export templates of Godot $godot_version are missing.
Expected file: $templates/macos.zip
Install them in the Godot editor: Editor > Manage Export Templates."

temp=$(mktemp -d)
trap 'rm -rf "$temp" "$new"' EXIT
rm -rf "$new"
mkdir -p "$new"
# Godot must not look for assets in the build.
touch "$root/build/.gdignore"

echo "Importing assets"
run "import" "$tools/godot.sh" --headless --path "$root" --import
echo "Exporting"
run "export" "$tools/godot.sh" --headless --path "$root" --export-release macOS "$app"
[ -d "$app" ] || fail "Godot made no app"

echo "Checking"
codesign --verify --deep --strict "$app" || fail "the signature is not valid"
expect "The bundle identifier" "$(plist CFBundleIdentifier)" "$bundle"
expect "The version" "$(plist CFBundleShortVersionString)" "$version"
expect "The build version" "$(plist CFBundleVersion)" "$version"
if grep -q UsageDescription "$app/Contents/Info.plist"; then
	fail "Info.plist has a text for a permission, the game needs none"
fi
if codesign -d --entitlements - "$app" 2>/dev/null | grep -q '\[Key\]'; then
	fail "the app has entitlements, the game needs none"
fi
# Loads the menu, the stage, the theme and the sounds from the package, without a window and the settings of the user.
binary="$app/Contents/MacOS/$(plist CFBundleExecutable)"
mkdir "$temp/home"
cd "$temp"
run "the app does not start" env HOME="$temp/home" "$binary" --headless --quit-after 30

rm -rf "${out:?}/$name"
mv "$app" "$out/"
echo "Built $out/$name, version $version, $(du -sh "$out/$name" | cut -f 1 | tr -d ' ')"
