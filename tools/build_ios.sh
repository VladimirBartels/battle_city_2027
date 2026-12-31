#!/bin/sh
# Builds the app for the iOS Simulator or for an iPhone and checks it. Works from any folder and deletes nothing outside
# build/ios. The options are explained in usage().
set -eu
tools=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$tools")
out="$root/build/ios"
team_file="$tools/ios/team_id"
name=battle_city_2027
work=

usage() {
	cat <<'END'
Usage:
  tools/build_ios.sh --simulator   makes build/ios/simulator/battle_city_2027.app, without a signature
  tools/build_ios.sh --device      makes build/ios/device/battle_city_2027.app, signs it and installs it on the
                                   iPhone or iPad connected to this Mac, if there is one
  tools/build_ios.sh --device --allow-provisioning-updates
                                   the same, but Xcode may change your Apple account: register the bundle identifier
                                   of the game and the connected device, make or renew the provisioning profile, and
                                   make a certificate if yours does not fit. Needed for the first build, and again
                                   when the profile has expired, with a free account after 7 days.
                                   Without the option nothing in the account changes.

--device needs the ID of your team, 10 letters and digits, and a certificate "Apple Development" (Xcode > Settings >
Accounts > Manage Certificates). The ID is private and the repository is public, so it comes from one of these:
  the environment variable IOS_TEAM_ID
  the file tools/ios/team_id, which Git ignores
--device leaves the project for Xcode in build/ios/project. It contains the ID, and Git ignores it as well.
END
}

fail() {
	echo "Build failed: $1" >&2
	exit 1
}

# The working folder of this build. Its fixed part keeps the removal inside build/ios whatever the variables hold.
clean_up() {
	[ -z "$work" ] || rm -rf "$root/build/ios/work.$work"
}

# Godot may exit with 0 after an error, so its output decides as well.
run_godot() {
	what=$1
	shift
	code=0
	"$tools/godot.sh" --headless --path "$root" "$@" >"$new/log" 2>&1 || code=$?
	if [ "$code" -ne 0 ] || grep -qE 'ERROR:|Parse Error' "$new/log"; then
		grep -vE '\[ *[0-9]+% \]|\[ DONE \]|^(READ|ADDING|Creating)' "$new/log" >&2 || true
		fail "$what (exit code $code)"
	fi
}

run_xcodebuild() {
	code=0
	xcodebuild -project "$project/$name.xcodeproj" -scheme "$name" -configuration Release -derivedDataPath "$new/xcode" \
		-destination-timeout 60 "$@" build >"$out/xcodebuild.log" 2>&1 || code=$?
	if [ "$code" -ne 0 ]; then
		grep -E 'error: |Undefined symbol|^  "_' "$out/xcodebuild.log" | sort -u | head -n 20 >&2 || true
		if grep -qE 'No profiles for|allowProvisioningUpdates|No Account for Team|registered' "$out/xcodebuild.log"; then
			echo "Something is missing in your Apple account or on this Mac. --allow-provisioning-updates lets Xcode make it, see --help." >&2
		fi
		fail "xcodebuild (exit code $code), the complete output is in $out/xcodebuild.log"
	fi
}

# A text from the preset iOS, which ends where the next one begins.
preset() {
	sed -n '/^name="iOS"$/,/^\[preset\.[0-9]*\]$/p' "$root/export_presets.cfg" |
		sed -n "s|^$1=\"\\(.*\\)\"\$|\\1|p"
}

plist() {
	plutil -extract "$1" raw "$app/Info.plist" 2>/dev/null || true
}

expect() {
	[ -n "$3" ] && [ "$2" = "$3" ] || fail "$1 is '$2', expected '$3'"
}

target=
updates=
for argument in "$@"; do
	case "$argument" in
		--simulator | --device)
			[ -z "$target" ] || fail "only one of --simulator and --device is possible"
			target=${argument#--}
			;;
		--allow-provisioning-updates) updates=yes ;;
		--help | -h)
			usage
			exit 0
			;;
		*) fail "unknown argument '$argument', see --help" ;;
	esac
done
if [ -z "$target" ]; then
	usage >&2
	exit 1
fi
[ -z "$updates" ] || [ "$target" = device ] || fail "--allow-provisioning-updates is only for --device"
[ "$(uname)" = Darwin ] || fail "this script needs macOS"
xcodebuild -version >/dev/null 2>&1 || fail "Xcode is missing or not set up. Open it once, and check 'xcode-select -p'."
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$root/project.godot")
[ -n "$version" ] || fail "project.godot has no version"
bundle=$(preset application/bundle_identifier)
placeholder=$(preset application/app_store_team_id)
minimum=$(preset application/min_ios_version)
[ -n "$bundle" ] && [ -n "$placeholder" ] && [ -n "$minimum" ] || fail "export_presets.cfg has no complete preset iOS"

if [ "$target" = device ]; then
	team=${IOS_TEAM_ID:-}
	if [ -z "$team" ] && [ -f "$team_file" ]; then
		team=$(tr -d '[:space:]' <"$team_file")
	fi
	if [ -z "$team" ]; then
		fail "there is no team ID. Put it into the file tools/ios/team_id, which Git ignores, or into IOS_TEAM_ID.
Once there is a certificate on this Mac, this shows the ID after 'OU':
  security find-certificate -c 'Apple Development' -p | openssl x509 -noout -subject"
	fi
	echo "$team" | grep -qE '^[A-Z0-9]{10}$' || fail "the team ID has to be 10 capital letters and digits"
	if ! security find-identity -v -p codesigning | grep -q '"Apple Development'; then
		fail "there is no valid certificate 'Apple Development' on this Mac.
Make one in Xcode: Settings > Accounts > your account > Manage Certificates > + > Apple Development."
	fi
fi

# 4.8.stable.official.6b1d9928d -> 4.8.stable
godot_version=$("$tools/godot.sh" --version | tail -n 1 | sed -E 's/\.[^.]+\.[^.]+$//')
templates="$HOME/Library/Application Support/Godot/export_templates/$godot_version"
[ -f "$templates/ios.zip" ] || fail "the export templates of Godot $godot_version for iOS are missing.
Expected file: $templates/ios.zip
Install them in the Godot editor: Editor > Manage Export Templates."

mkdir -p "$out"
trap clean_up EXIT
trap 'exit 130' HUP INT TERM
new=$(mktemp -d "$out/work.XXXXXX")
work=${new##*.}
# Godot must not look for assets in the build.
touch "$root/build/.gdignore"

echo "Importing assets"
run_godot "import" --import
echo "Exporting"
project="$new/project"
mkdir "$project"
run_godot "export" --export-release iOS "$project/$name.ipa"
[ -d "$project/$name.xcodeproj" ] || fail "Godot made no project for Xcode"
# Godot writes these texts even when they are empty. iOS takes them for permissions the game may ask for.
for key in NSCameraUsageDescription NSMicrophoneUsageDescription NSPhotoLibraryUsageDescription; do
	plutil -remove "$key" "$project/$name/$name-Info.plist" >/dev/null || true
done

if [ "$target" = simulator ]; then
	echo "Building for the simulator"
	platform=iphonesimulator
	set -- CODE_SIGNING_ALLOWED=NO
	# See the two files in tools/ios. Not needed any more once Godot brings arm64 code for the simulator.
	library=$(find "$project/$name.xcframework" -path '*-simulator/libgodot.a')
	if ! lipo -archs "$library" | grep -qw arm64; then
		python3 "$tools/ios/simulator_library.py" "$project/$name.xcframework/ios-arm64/libgodot.a" "$library" >/dev/null ||
			fail "the library for the simulator cannot be made"
		xcrun -sdk iphonesimulator clang -c -arch arm64 "-mios-simulator-version-min=$minimum" -fno-objc-arc -Wall \
			"$tools/ios/simulator_metal.m" -o "$project/simulator_metal.o" || fail "simulator_metal.m cannot be compiled"
		# The simulator does not have these two names. Godot accepts that they are missing when it runs.
		set -- "$@" "OTHER_LDFLAGS=\$(inherited) \"$project/simulator_metal.o\" -Wl,-U,_MTLIOErrorDomain -Wl,-U,_MTLTensorDomain"
	fi
	run_xcodebuild -destination "generic/platform=iOS Simulator" "$@"
else
	platform=iphoneos
	sed -i '' "s/$placeholder/$team/g" "$project/$name.xcodeproj/project.pbxproj" "$project/$name/export_options.plist"
	# Stays there, so that it can be opened in Xcode when signing does not work.
	rm -rf "$root/build/ios/project"
	mv "$project" "$out/project"
	project="$out/project"
	device=$(xcrun devicectl list devices --timeout 20 --json-output "$new/devices.json" >/dev/null 2>&1 &&
		python3 "$tools/ios/connected_device.py" "$new/devices.json" || true)
	if [ -n "$device" ]; then
		echo "Building for the connected device"
		set -- -destination "id=$device"
	else
		echo "Building for an iPhone, none is connected"
		set -- -destination "generic/platform=iOS"
	fi
	if [ -n "$updates" ]; then
		set -- "$@" -allowProvisioningUpdates -allowProvisioningDeviceRegistration
	fi
	run_xcodebuild "$@"
fi
app="$new/xcode/Build/Products/Release-$platform/$name.app"
[ -d "$app" ] || fail "Xcode made no app"

echo "Checking"
expect "The bundle identifier" "$(plist CFBundleIdentifier)" "$bundle"
expect "The version" "$(plist CFBundleShortVersionString)" "$version"
expect "The build version" "$(plist CFBundleVersion)" "$version"
expect "The minimum version of iOS" "$(plist MinimumOSVersion)" "$minimum"
expect "The platform" "$(plist DTPlatformName)" "$platform"
expect "The architecture" "$(lipo -archs "$app/$name")" arm64
for key in UISupportedInterfaceOrientations 'UISupportedInterfaceOrientations~ipad'; do
	expect "The number of orientations in $key" "$(plist "$key")" 2
	expect "One orientation in $key" "$(plist "$key.0")" UIInterfaceOrientationLandscapeLeft
	expect "One orientation in $key" "$(plist "$key.1")" UIInterfaceOrientationLandscapeRight
done
if plutil -p "$app/Info.plist" | grep -q UsageDescription; then
	fail "Info.plist has a text for a permission, the game needs none"
fi
[ -s "$app/$name.pck" ] || fail "the app has no game data"
[ "$(plist CFBundleIcons.CFBundlePrimaryIcon.CFBundleIconName)" = AppIcon ] || fail "the app has no icon"
[ -d "$app/$(plist UILaunchStoryboardName).storyboardc" ] || fail "the app has no launch screen"
if [ "$target" = device ]; then
	codesign --verify --deep --strict "$app" || fail "the signature is not valid"
	codesign -d --entitlements - --xml "$app" >"$new/entitlements" 2>/dev/null || fail "the entitlements cannot be read"
	# Xcode adds these by itself to every app in development.
	extra=$(plutil -convert json -o - "$new/entitlements" | python3 -c '
import json, sys
known = {"application-identifier", "com.apple.developer.team-identifier", "get-task-allow", "keychain-access-groups"}
print(*sorted(set(json.load(sys.stdin)) - known))') || fail "the entitlements cannot be read"
	[ -z "$extra" ] || fail "the app has entitlements the game does not need: $extra"
fi

if [ "$target" = simulator ]; then
	rm -rf "$root/build/ios/simulator"
else
	rm -rf "$root/build/ios/device"
fi
mkdir "$out/$target"
mv "$app" "$out/$target/"
app="$out/$target/$name.app"
echo "Built $app, version $version, $(du -sh "$app" | cut -f 1 | tr -d ' ')"
if [ "$target" = simulator ]; then
	echo "To start it in a simulator that is running:
  xcrun simctl install booted '$app' && xcrun simctl launch booted $bundle"
elif [ -n "$device" ]; then
	echo "Installing"
	if ! xcrun devicectl device install app --timeout 300 --device "$device" "$app" >"$new/log" 2>&1; then
		cat "$new/log" >&2
		fail "the app is built, but cannot be installed. Is the device unlocked, does it trust this Mac, and is its Developer Mode on (Settings > Privacy & Security)?"
	fi
	echo "Installed. If iOS does not open the game: Settings > General > VPN & Device Management, and trust your own account there."
else
	echo "Not installed: no iPhone or iPad is connected. Connect one, unlock it, trust this Mac and start this script again."
fi
