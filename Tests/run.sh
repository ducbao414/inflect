#!/bin/bash
# Usage: Tests/run.sh [path to Sources/OpenKey] [extra clang flags]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
src="${1:-$here/../Sources/OpenKey}"; shift || true
flags=("$@"); [ $# -eq 0 ] && flags=(-DFORK)
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
clang++ -std=gnu++14 -fobjc-arc -g -O1 -fsanitize=address,undefined -w \
  -I"$src/engine" -I"$src/macOS/ModernKey" -include "$here/shim.h" "${flags[@]}" \
  "$src"/engine/*.cpp "$src/macOS/ModernKey/OpenKey.mm" "$here/tests.mm" \
  -framework Cocoa -framework Carbon -o "$out/openkey-tests"
"$out/openkey-tests"
