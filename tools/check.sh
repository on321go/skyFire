#!/bin/sh
# Headless check: import, compile every script, run tests. Exits non-zero on any failure.
# Usage: tools/check.sh            (uses $GODOT, else the macOS app, else `godot` on PATH)
set -e
cd "$(dirname "$0")/.."
MAC_GODOT=/Applications/Godot.app/Contents/MacOS/Godot
if [ -z "$GODOT" ]; then
    if [ -x "$MAC_GODOT" ]; then GODOT=$MAC_GODOT; else GODOT=godot; fi
fi
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . -s res://tools/compile_all.gd   # parse and type errors
"$GODOT" --headless --path . -s res://tests/run_tests.gd
echo "check.sh: OK"
