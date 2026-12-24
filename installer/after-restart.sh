#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
#
# The check after the restart, run by itself. install-610m.sh --apply leaves a copy of this file in
# ~/Radeon610M-backup/tool and a LaunchAgent that calls it at the next login. It runs once: at the first
# login after the computer was restarted it runs check-610m.sh, saves the report in ~/Radeon610M-backup
# and opens it on the screen. A login with no restart in between leaves it for the next start.
# Read-only on the system; it writes its report, one line in the record of the installation, and removes
# its own LaunchAgent.
#   bash after-restart.sh [LAUNCHAGENT.plist]
set -u
TOOL=$(cd "$(dirname "$0")" && pwd)
BASE=$(dirname "$TOOL")
RECORD=$BASE/last-install
AGENTFILE=${1:-}
record() { sed -n "s/^$1=//p" "$RECORD" 2>/dev/null | tail -1; }
boot_time() { sysctl -n kern.boottime 2>/dev/null | sed -n 's/^[^0-9]*sec = \([0-9]*\).*/\1/p'; }
unschedule() { [ -z "$AGENTFILE" ] || rm -f "$AGENTFILE"; }

[ -f "$RECORD" ] || { unschedule; exit 0; }            # the driver was removed (--undo): nothing to check
[ "$(record boot)" != "$(boot_time)" ] || exit 0       # a login without a restart: stays for the next start
unschedule                                             # it runs once
[ -z "$(record checked)" ] || exit 0                   # already checked by hand

# the graphics accelerator and the log of the driver take some seconds to settle after the login
N=0
until ioreg -r -c IOAccelerator -d 1 2>/dev/null | grep -q . || [ $N -ge ${RADEON610M_WAIT_TRIES:-12} ]; do sleep 5; N=$((N + 1)); done

STAMP=$(date +%Y%m%d-%H%M%S)
REPORT=$BASE/after-restart-$STAMP.txt
RC=0
{
  echo "Radeon 610M driver: check after the restart, $(date '+%Y-%m-%d %H:%M:%S')"
  echo "macOS $(sw_vers -productVersion 2>/dev/null) ($(sw_vers -buildVersion 2>/dev/null)); driver installed on $(record stamp)"
  echo
  bash "$TOOL/check-610m.sh"
} > "$REPORT" 2>&1 || RC=$?
printf 'checked=%s result=%s\n' "$STAMP" "$([ $RC -eq 0 ] && echo ok || echo failed)" >> "$RECORD"
{
  echo
  if [ $RC -eq 0 ]; then echo "The driver came up. Nothing else to do."
  else
    echo "The driver did not come up as expected. To go back to how the EFI was before it, open Terminal and run:"
    echo "    bash $TOOL/install-610m.sh --undo"
    echo "When asking for help, send this file: $REPORT"
  fi
} >> "$REPORT"
open -e "$REPORT" 2>/dev/null || true
exit $RC
