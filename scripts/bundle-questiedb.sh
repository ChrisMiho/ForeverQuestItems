#!/usr/bin/env bash
# Builds a second zip that holds this addon AND QuestieDB, for people who
# install by hand, and attaches it to the GitHub release. CurseForge never gets
# this zip: there QuestieDB is a required dependency and installs by itself.
#
# Usage:  scripts/bundle-questiedb.sh <tag>            build and attach to the release
#         scripts/bundle-questiedb.sh <tag> --no-upload   build only (for trying it locally)
#
# Run it after the packager (the release workflow, or scripts/build.sh): it
# takes the packaged addon from .release/WhyDoIHaveThisItem. It needs the gh CLI,
# and GH_TOKEN in the environment when it runs in a workflow.
#
# QuestieDB is the newest stable release of https://github.com/Questie/QuestieDB
# on the day this runs. It is shipped unmodified, with its own license file.
set -euo pipefail

ADDON="WhyDoIHaveThisItem"
QUESTIEDB_REPO="Questie/QuestieDB"

tag="${1:?usage: bundle-questiedb.sh <tag> [--no-upload]}"
upload=1
[ "${2:-}" = "--no-upload" ] && upload=0

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

pkg=".release/$ADDON"
[ -f "$pkg/$ADDON.toc" ] || { echo "No packaged addon at $pkg: run the packager first" >&2; exit 1; }

# Work in a temporary folder: in a workflow .release may belong to another user.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/download" "$work/stage"

# --- QuestieDB: newest stable release, the Forever build -------------------------
gh release download --repo "$QUESTIEDB_REPO" --pattern "*-Forever.zip" --dir "$work/download"
dbzip="$(ls "$work/download"/*-Forever.zip | head -n 1)"
[ -n "$dbzip" ] || { echo "No QuestieDB Forever zip found in the latest release" >&2; exit 1; }
dbversion="$(basename "$dbzip" | sed -E 's/^QuestieDB-(.+)-Forever\.zip$/\1/')"

unzip -q "$dbzip" -d "$work/stage"
[ -f "$work/stage/QuestieDB/QuestieDB_Forever.toc" ] || {
	echo "The QuestieDB zip does not hold QuestieDB/QuestieDB_Forever.toc: its layout changed" >&2
	exit 1
}

# --- Put this addon next to it and zip the two folders ---------------------------
cp -r "$pkg" "$work/stage/$ADDON"

out="$ADDON-$tag-forever-with-QuestieDB.zip"
if command -v zip > /dev/null 2>&1; then
	(cd "$work/stage" && zip -qr "../$out" "$ADDON" QuestieDB)
elif [ -x /c/Windows/System32/tar.exe ]; then
	# Windows' own tar (bsdtar) writes standard zip files with -a
	/c/Windows/System32/tar.exe -a -c -f "$(cygpath -w "$work/$out")" -C "$(cygpath -w "$work/stage")" "$ADDON" QuestieDB
else
	echo "No zip tool found (need zip, or Windows tar.exe)" >&2
	exit 1
fi
echo "Built $out (QuestieDB $dbversion)"

if [ "$upload" -eq 0 ]; then
	cp "$work/$out" ".release/$out"
	echo "Kept as .release/$out"
	exit 0
fi

# --- Attach it, and say in the release notes what is inside ----------------------
gh release upload "$tag" "$work/$out" --clobber

notes="$work/notes.md"
{
	echo "**Installing by hand?** If you do not have QuestieDB yet, take \`$out\`: it holds this addon and QuestieDB $dbversion, the newest when this was released. Unzip it into \`Interface\\AddOns\`. If you already have QuestieDB, or you use the CurseForge app, take the plain zip so that a newer QuestieDB is not overwritten."
	echo
	gh release view "$tag" --json body --jq .body
} > "$notes"
gh release edit "$tag" --notes-file "$notes" > /dev/null
echo "Attached $out to release $tag"
