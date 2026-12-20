#!/usr/bin/env bash
# Prints what changed in a version, from CHANGELOG.md. Fails if it isn't there.
# Usage: tool/release_notes.sh v1.2.3
set -euo pipefail
cd "$(dirname "$0")/.."
notes=$(awk -v heading="## $1" '$0 == heading { on = 1; next } /^## / { on = 0 } on' CHANGELOG.md)
if [[ "$notes" != *-* ]]; then
  echo "CHANGELOG.md needs a '## $1' section that says what changed." >&2
  exit 1
fi
echo "## What's new"
echo "$notes"
