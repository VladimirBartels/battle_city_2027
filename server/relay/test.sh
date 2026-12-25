#!/bin/sh
# Tests the relay with the JavaScript engine of macOS, without Node and without a network.
folder=$(cd "$(dirname "$0")" && pwd) || exit 1
engine=${JSC:-/System/Library/Frameworks/JavaScriptCore.framework/Versions/Current/Helpers/jsc}
if [ ! -x "$engine" ]; then
	echo "No JavaScript engine found: set the path of jsc in the JSC variable." >&2
	exit 127
fi
# The tests run in a copy, where the Cloudflare runtime is replaced by our own small one.
temp=$(mktemp -d) || exit 1
trap 'rm -rf "$temp"' EXIT
cp -R "$folder/src" "$folder/test" "$folder/wrangler.jsonc" "$temp" || exit 1
echo 'export { DurableObject } from "../test/fake_runtime.js";' >"$temp/src/runtime.js" || exit 1
cd "$temp/test" && "$engine" -m run_tests.js
