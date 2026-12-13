#!/usr/bin/env bash
# Usage: scripts/trim-changelog.sh [file]   (default CHANGELOG.md)
# Removes the "## [Unreleased]" heading when nothing is listed under it, so a
# full release's published notes start at the version. A heading that has lines
# under it (alpha and beta builds) is left alone. Run by the release workflow on
# its own checkout only; the file in the repository keeps the heading.
set -euo pipefail

file="${1:-CHANGELOG.md}"
tmp="$(mktemp)"

awk '
	/^## \[Unreleased\]/ { held = $0; blanks = ""; holding = 1; next }
	holding && /^[[:space:]]*$/ { blanks = blanks $0 "\n"; next }
	holding {
		if ($0 !~ /^## /) { printf "%s\n%s", held, blanks }
		holding = 0
	}
	{ print }
	END { if (holding) { printf "%s\n%s", held, blanks } }
' "$file" > "$tmp"

cat "$tmp" > "$file"
rm -f "$tmp"
