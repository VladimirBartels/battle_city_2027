#!/bin/sh
# Tests the relay with the JavaScript engine of macOS, without Node and without a network.
folder=$(cd "$(dirname "$0")/test" && pwd) || exit 1
engine=${JSC:-/System/Library/Frameworks/JavaScriptCore.framework/Versions/Current/Helpers/jsc}
if [ ! -x "$engine" ]; then
	echo "No JavaScript engine found: set the path of jsc in the JSC variable." >&2
	exit 127
fi
cd "$folder" && exec "$engine" -m run_tests.js
