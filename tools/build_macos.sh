#!/bin/sh
# Builds the app and a .zip of it in build/macos and checks them. Works from any folder and deletes nothing outside
# build/macos.
#   tools/build_macos.sh            "Battle City 2027 v<version> preview", replaces the last preview of this version
#   tools/build_macos.sh --release  "Battle City 2027 v<version>", never replaces anything
# A preview is replaced only when the new one has passed all checks.
set -eu
tools=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$tools")
out="$root/build/macos"

fail() {
	echo "Build failed: $1" >&2
	exit 1
}

# Until the new files are both in place, the last preview waits in $new/old and comes back if something goes wrong.
clean_up() {
	# Only an empty folder of a build that was stopped in `place`.
	[ ! -d "$new/old" ] || rmdir "$out/$name.app" 2>/dev/null || true
	for file in "$name.app" "$name.zip"; do
		if [ -e "$new/old/$file" ] && [ ! -e "$out/$file" ]; then
			mv "$new/old/$file" "$out/" || { echo "The last preview is in $new/old" >&2; return; }
		fi
	done
	rm -rf "$temp" "$new"
}

# `ln` and `mkdir` fail if there is something of this name, so nothing is ever replaced, even by two builds at once.
place() {
	ln "$new/$name.zip" "$out/$name.zip" || return 1
	if ! mkdir "$out/$name.app"; then
		rm "$out/$name.zip"
		return 1
	fi
	if ! mv "$app/Contents" "$out/$name.app/"; then
		rm "$out/$name.zip"
		rmdir "$out/$name.app"
		return 1
	fi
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

case "$*" in
	"") suffix=" preview" ;;
	--release) suffix="" ;;
	*) fail "unknown arguments '$*', only --release is possible" ;;
esac
[ "$(uname)" = Darwin ] || fail "this script needs macOS"
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$root/project.godot")
[ -n "$version" ] || fail "project.godot has no version"
name="Battle City 2027 v$version$suffix"
if [ -z "$suffix" ]; then
	for file in "$out/$name.app" "$out/$name.zip"; do
		[ ! -e "$file" ] || fail "there is a release $version already: $file
Raise the version in project.godot."
	done
fi
mkdir -p "$out"
temp=$(mktemp -d)
new=$(mktemp -d "$out/new.XXXXXX")
trap clean_up EXIT
trap 'exit 130' HUP INT TERM
# Made in a folder of its own for every build, so that builds do not disturb each other and the present files stay until all checks are over. Inside the app, the names have no
# version: they come from the name of the project.
app="$new/$name.app"
# Only from the preset macOS, which ends where the next one begins.
bundle=$(sed -n '/^name="macOS"$/,/^\[preset\.[0-9]*\]$/p' "$root/export_presets.cfg" |
	sed -n 's/^application\/bundle_identifier="\(.*\)"$/\1/p')

# 4.8.stable.official.6b1d9928d -> 4.8.stable
godot_version=$("$tools/godot.sh" --version | tail -n 1 | sed -E 's/\.[^.]+\.[^.]+$//')
templates="$HOME/Library/Application Support/Godot/export_templates/$godot_version"
[ -f "$templates/macos.zip" ] || fail "the export templates of Godot $godot_version are missing.
Expected file: $templates/macos.zip
Install them in the Godot editor: Editor > Manage Export Templates."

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

echo "Packing"
ditto -c -k --norsrc --keepParent "$app" "$new/$name.zip" || fail "the archive cannot be made"
ditto -x -k "$new/$name.zip" "$temp/unpacked" || fail "the archive cannot be opened"
codesign --verify --deep --strict "$temp/unpacked/$name.app" || fail "the signature in the archive is not valid"

if [ -n "$suffix" ]; then
	mkdir "$new/old"
	for file in "$out/$name.app" "$out/$name.zip"; do
		[ ! -e "$file" ] || mv "$file" "$new/old/"
	done
fi
place || fail "the new files cannot be put in place. Has another build made $name in the meantime?"
for file in "$out/$name.app" "$out/$name.zip"; do
	echo "Built $file, $(du -sh "$file" | cut -f 1 | tr -d ' ')"
done
