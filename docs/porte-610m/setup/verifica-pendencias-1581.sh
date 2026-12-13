#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Closes the checks that were left open on 2026-11-22. Read only: nothing is loaded or changed.
# Short output on purpose, to fit in the read through the bridge.
K=/Volumes/CATREC/fzmac/porte-610m/kext-5patches/RembrandtGfx.kext
P='process == "WallpaperAgent"'
L='process == "loginwindow"'
echo "== wallpaper: lines with metal/mtl in the last 12h"
log show --last 12h --style compact --predicate "$P" 2>/dev/null | grep -i -c -E 'metal|mtl'
log show --last 12h --style compact --predicate "$P" 2>/dev/null | grep -i -E 'metal|mtl' | tail -2 | cut -c1-180
echo "== wallpaper: saved choice"
I="$HOME/Library/Application Support/com.apple.wallpaper/Store/Index.plist"
plutil -p "$I" 2>&1 | grep -i -E 'Provider|aerial|relative' | sort | uniq -c | head -6 | cut -c1-160
echo "== unlock"
log show --last 12h --style compact --predicate "$L" 2>/dev/null | grep -i -E 'unlock|hang|timed out|timeout' | tail -5 | cut -c1-180
echo "== plan B: would the system accept our kext through its own mechanism?"
codesign -dv "$K" 2>&1 | head -2 | cut -c1-160
kextutil -n -t "$K" 2>&1 | tail -6 | cut -c1-200
echo "== git on the new system"
git --version 2>&1 | head -1
