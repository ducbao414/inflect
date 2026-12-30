#!/bin/bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
src="$here/.."
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
clang++ -std=gnu++14 -fobjc-arc -g -O1 -fsanitize=address,undefined -w \
  -I"$src/Engine" -I"$src/Inflect" -include "$here/shim.h" \
  "$src"/Engine/*.cpp "$src/Inflect/Inflect.mm" "$here/tests.mm" \
  -framework Cocoa -framework Carbon -o "$out/inflect-tests"
"$out/inflect-tests"
