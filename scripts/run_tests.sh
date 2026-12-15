#!/usr/bin/env bash
# Runs the smoke test, then every scripts/test_*.lua. Exits non-zero if any fails.
# Run from anywhere; uses luajit when present, else lua.
cd "$(dirname "$0")/.." || exit 1

if command -v luajit >/dev/null 2>&1; then LUA=luajit; else LUA=lua; fi

failed=0
for file in scripts/smoke_test.lua scripts/test_*.lua; do
	[ -e "$file" ] || continue
	echo "== $file"
	"$LUA" "$file" || { echo "FAILED: $file"; failed=1; }
done
exit $failed
