#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
#
# Writes the notes of a release to stdout: the fixed opening paragraph, the section of the version in the
# CHANGELOG and, last, the text of $RECOMMENDATION. Stops if the CHANGELOG has no section for the version
# or if $RECOMMENDATION is empty. Used by .github/workflows/release.yml.
#   RECOMMENDATION="..." bash tools/release-notes.sh v0045 CHANGELOG.md docs/porte-610m/patches
set -eu
TAG=${1:?tag}; LOG=${2:?changelog}; PATCHES=${3:?patches folder}
[ -n "${RECOMMENDATION:-}" ] || { echo "RECOMMENDATION is empty" >&2; exit 1; }
N=$(find "$PATCHES" -maxdepth 1 -name '*.patch' | wc -l | tr -d ' ')
SECTION=$(awk -v v="$TAG" '
  index($0, "## [" v "]") == 1 {on=1; next}
  on && /^## \[/ {exit}
  on {print}
' "$LOG" | sed -e '/./,$!d')
[ -n "$SECTION" ] || { echo "$LOG has no section for $TAG" >&2; exit 1; }
cat <<TXT
RembrandtGfx.kext built by CI from docs/porte-610m/patches ($N patches). Working-state boot-args: rmbstage=3 -rmbfbstubs -rmbirqauto -rmbgopfb -rmbpcalloc7e -rmbagdc -rmbgopflip -rmbgoplinear. To install: download Radeon610M-${TAG}.zip and follow INSTALL.md. The package also carries MendocinoPowerManagement.kext (CPU idle for the Ryzen 5 7520U / Mendocino, by HarveyYasuo, GPL-2.0), installed only with --power. Verify against SHA256SUMS. Radeon 610M port by Roger Luft, GPL-2.0 (LICENSE, CREDITS.md and AUTHORS.md are inside the package).

## What changed in ${TAG}

$SECTION

---

$RECOMMENDATION
TXT
