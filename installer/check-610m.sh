#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
#
# Checks, after the restart, whether the Radeon 610M driver came up. Read-only; changes nothing.
#   bash check-610m.sh
set -u
OK=0; FAILED=0
ok() { printf '   ok    %s\n' "$*"; OK=$((OK + 1)); }
fail() { printf '   FAIL  %s\n' "$*"; FAILED=$((FAILED + 1)); }

echo "== Radeon 610M: post-boot check"
ARGS=$(sysctl -n kern.bootargs)
case " $ARGS " in
  *" rmbstage=3 "*) ok "boot-args carry rmbstage=3" ;;
  *) fail "boot-args lack rmbstage=3 ($ARGS): this boot did not come from the EFI that has the driver" ;;
esac
if kmutil showloaded --list-only 2>/dev/null | grep -q RembrandtGfx; then ok "RembrandtGfx loaded"
else fail "RembrandtGfx is not loaded"; fi
if kmutil showloaded --list-only 2>/dev/null | grep -q 'as.vit9696.Lilu'; then ok "Lilu loaded"
else fail "Lilu is not loaded"; fi
if ioreg -c IOAccelerator 2>/dev/null | grep -q IOAccelerator; then ok "GPU accelerator present (ioreg -c IOAccelerator)"
else fail "ioreg -c IOAccelerator is empty: no acceleration"; fi
# Metal: the accelerator declares its Metal driver in the registry (MetalPluginName); reading it does not
# go through the text of system_profiler. Only the accelerator node's own property counts: the same key
# also appears inside dictionaries of other entries (e.g. "MetalPluginName"="AGXMetalA12"), which are not
# this GPU. system_profiler is the second source: its line reads "Metal Support: Metal 3" on some builds
# and "Metal: Supported" on others (15.8.5).
PLUG=$(ioreg -r -c IOAccelerator -d 1 -w0 2>/dev/null | sed -n 's/^[ |]*"MetalPluginName" = "\([^"]*\)" *$/\1/p' | sort -u | tr '\n' ' ' | sed 's/ $//')
MET=$(system_profiler SPDisplaysDataType 2>/dev/null | sed -n -E 's/^ *Metal( Support)?: *//p' | head -1)
case "$(printf '%s' "$MET" | tr '[:upper:]' '[:lower:]')" in
  *"not supported"*|*unsupported*) fail "macOS reports Metal as: $MET${PLUG:+ (Metal driver in the registry: $PLUG)}" ;;
  *) if [ -n "$PLUG" ]; then ok "Metal driver declared by the accelerator: $PLUG${MET:+ (system_profiler: $MET)}"
     elif [ -n "$MET" ]; then ok "Metal: $MET"
     else fail "no Metal driver declared by the accelerator (MetalPluginName) and no Metal line in system_profiler"; fi ;;
esac
LOG=/private/var/log/rmb-msgbuf.log
if [ -r "$LOG" ]; then
  P=$(grep -o 'kext patch [0-9a-z]*' "$LOG" | tail -1)
  [ -n "$P" ] && ok "driver log: $P (label of the video driver; a release that does not change the video driver keeps it)"
fi
echo
if [ $FAILED -eq 0 ]; then echo "All good: $OK checks passed."
else echo "$FAILED check(s) failed. Open an issue with the output above and the file $LOG (if it exists)."; exit 1; fi
