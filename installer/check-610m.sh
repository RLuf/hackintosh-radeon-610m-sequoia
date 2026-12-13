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
MET=$(system_profiler SPDisplaysDataType 2>/dev/null | sed -n 's/^ *Metal Support: *//p' | head -1)
if [ -n "$MET" ]; then ok "Metal: $MET"; else fail "macOS does not report Metal support"; fi
LOG=/private/var/log/rmb-msgbuf.log
if [ -r "$LOG" ]; then
  P=$(grep -o 'kext patch [0-9a-z]*' "$LOG" | tail -1)
  [ -n "$P" ] && ok "driver log: $P"
fi
echo
if [ $FAILED -eq 0 ]; then echo "All good: $OK checks passed."
else echo "$FAILED check(s) failed. Open an issue with the output above and the file $LOG (if it exists)."; exit 1; fi
