---
name: release
description: Cut a release of the addon. Checks, changelog, commit, tag and push, then the GitHub release and the CurseForge listing.
disable-model-invocation: true
argument-hint: "[version, e.g. 1.4.0]"
---

# Release the addon

A release is a pushed `v*` tag. The Release workflow on GitHub does the
packaging. Version to release: `$ARGUMENTS`. If none was given, read the
`## [Unreleased]` section of `CHANGELOG.md`, propose one by Semantic
Versioning (new mark or feature: minor; fixes only: patch), and ask.

Stop and report at the first step that fails. Do not skip a step.

1. **Clean tree.** `git status` must show nothing uncommitted that is not part
   of this release. Ask about anything unexpected.
2. **Checks.** Run lint, `bash scripts/run_tests.sh`, and
   `python scripts/review_known_items.py --strict`. A flagged list line is
   fixed or explained before going on.
3. **Changelog.** In `CHANGELOG.md`, rename `## [Unreleased]` to
   `## [<version>] - <today's date>` and add a fresh empty `## [Unreleased]`
   above it. Never write the version into the `.toc` or the code: the packager
   fills in `@project-version@` from the tag.
4. **Stale listing.** If a mark, a command or the window changed since the
   last tag, say that `curseforge/description.md` and the images in
   `curseforge/images/` may be stale, and ask whether to update them first
   (`scripts/make_listing_images.py` rebuilds the images).
5. **Commit and push to `main`.** Show the commit message first. Wait for CI
   to pass (`gh run watch`).
6. **Tag and push the tag.** `git tag v<version>` then
   `git push origin v<version>`. Confirm with the user before pushing the tag:
   it cannot be taken back cleanly.
7. **Check the result.** `gh release view v<version>` should show two zips:
   the plain one (which is also what goes to CurseForge) and one with
   QuestieDB inside for installing by hand
   (`scripts/bundle-questiedb.sh`, run by the workflow; it says so at the top
   of the notes).
8. **CurseForge.** The upload happens by itself only when the repository has a
   `CF_API_KEY` secret. Otherwise tell the user to upload the plain zip by
   hand; `curseforge/README.md` walks through the form. If the description
   changed, it must be pasted again after the push.

Files left out of the addon zip are listed in `.pkgmeta`.
