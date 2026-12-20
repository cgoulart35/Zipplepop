---
name: release
description: Publish a new Zipplepop version to GitHub Releases with an installable APK. Use when asked to release, ship, publish or tag a version.
---

1. Be on an up-to-date `main` with a clean tree, and confirm that both the CI and Emulator workflows passed (a release only re-runs CI): `gh run list --branch main --limit 3`.
2. Pick the version from what changed since the last tag (`git log $(git describe --tags --abbrev=0)..`): patch for fixes, minor for new toys or features (0.9 is followed by 0.10). 1.0.0 is saved for the Google Play launch. Set `version:` in `pubspec.yaml` to match and commit it.
3. Add a `## vX.Y.Z` section to `CHANGELOG.md` saying what changed, in plain words for players. It becomes the release page's text, and the release fails without it. `tool/release_notes.sh vX.Y.Z` shows the result.
4. Show the version and a short summary of changes, and get a yes. Releases are public.
5. `git tag -m "Zipplepop vX.Y.Z" vX.Y.Z && git push origin main vX.Y.Z`
6. Watch it: `gh run watch $(gh run list --workflow release.yml --limit 1 --json databaseId -q '.[0].databaseId') --exit-status`
7. Check that the release page shows what changed, that https://github.com/cgoulart35/Zipplepop/releases/latest/download/Zipplepop.apk downloads, and share that link.

If it fails, fix it on `main` and release the next patch version. Never move a published tag.

The signing key is in the `release` environment's secrets, with the original outside the repo. Never print, copy or regenerate it: a different key means nobody can update without uninstalling. Build numbers come from the workflow's run count, so do not rename `release.yml`; that would restart the count and phones would reject the update.
