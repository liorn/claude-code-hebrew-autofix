#!/bin/sh
# Compiles the hook binary on first run, then hands stdin/stdout straight to it.
DIR="$(cd "$(dirname "$0")/.." && pwd)"
BIN="$DIR/bin/hebrew-fix"
if [ ! -x "$BIN" ]; then
    command -v swiftc >/dev/null 2>&1 || exit 0
    mkdir -p "$DIR/bin"
    swiftc -O -o "$BIN" "$DIR/scripts/hebrew-fix.swift" 2>/dev/null || exit 0
fi
exec "$BIN"
