#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# One-boot guard of the hardware video (VCN) test. Installed by `test-vcn.sh arm` as the LaunchDaemon
# com.rluf.rmbvcn-guard; runs as root at every boot and does nothing unless a test is armed.
#
# In the boot that follows `test-vcn.sh arm`:
#   1. First act: the config.plist of before goes back to the EFI (the running kernel keeps the
#      boot-args it was started with). From here on any hang, panic or power cycle brings the machine
#      up in the configuration of before. The arming is used up: it holds for one boot.
#   2. NVRAM rmb-vcn is deleted, so a request left from an earlier test does not stay.
#   3. For MINUTES minutes: WindowServer running, a user at the console, no new .panic or .gpuRestart
#      report. If that holds at the end the boot is CONFIRMED and the machine stays up. If not, the
#      machine restarts (into the configuration of before).
# State and log: /var/db/rmbvcn-guard (guard.log, last-result).
set -u
STATE=${RMBVCN_STATE:-/var/db/rmbvcn-guard}
REPORTS=${RMBVCN_REPORTS:-/Library/Logs/DiagnosticReports}
STEP=${RMBVCN_STEP:-10}
A="$STATE/armed"
[ -f "$A" ] || exit 0
LOG="$STATE/guard.log"
say() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"; }
val() { sed -n "s/^$1=//p" "$A" | head -1; }
sha() { shasum -a 256 "$1" 2>/dev/null | cut -c1-64; }
mpoint() { diskutil info "$UUID" 2>/dev/null | sed -n 's/^ *Mount Point: *//p' | head -1; }
UUID=$(val EFI_UUID); TEST=$(val TEST_SHA); PREV=$(val PREV_SHA); MIN=$(val MINUTES)
BOOTARGS=$(sysctl -n kern.bootargs 2>/dev/null)
say "== boot with a test armed. boot-args: $BOOTARGS"
[ -n "$UUID" ] && [ -n "$TEST" ] && [ -n "$PREV" ] && [ "$(sha "$STATE/config-previous.plist")" = "$PREV" ] || {
  say "armed file or config-previous.plist incomplete: nothing done"; echo "BAD-STATE" > "$STATE/last-result"; exit 1; }

# 1. The configuration of before goes back to the EFI.
RESTORED=
for TRY in 1 2 3 4 5 6; do
  M=$(mpoint); MINE=
  if [ -z "$M" ]; then
    diskutil mount "$UUID" >/dev/null 2>&1 && MINE=1
    M=$(mpoint)
  fi
  CFG="$M/EFI/OC/config.plist"
  if [ -n "$M" ] && [ -f "$CFG" ]; then
    NOW=$(sha "$CFG")
    if [ "$NOW" = "$PREV" ]; then
      RESTORED=already
    elif [ "$NOW" = "$TEST" ]; then
      if cp "$STATE/config-previous.plist" "$CFG.rmbvcn-new" && [ "$(sha "$CFG.rmbvcn-new")" = "$PREV" ] &&
         mv -f "$CFG.rmbvcn-new" "$CFG"; then
        sync
        [ "$(sha "$CFG")" = "$PREV" ] && RESTORED=yes
      fi
    else
      RESTORED=foreign
    fi
    [ -z "$MINE" ] || diskutil unmount "$UUID" >/dev/null 2>&1
  fi
  [ -z "$RESTORED" ] || break
  say "try $TRY: the EFI ($UUID) did not mount or config.plist was not written; again in 5 s"
  sleep 5
done
case "$RESTORED" in
  yes) say "config.plist of before written back to the EFI and compared (try $TRY)" ;;
  already) say "the EFI already holds the config.plist of before" ;;
  foreign) say "config.plist in the EFI is neither the test one nor the one of before: left as it is" ;;
  *) say "COULD NOT write the config.plist of before: the test stays armed for the next boot"
     echo "FAILED-RESTORE" > "$STATE/last-result"; exit 1 ;;
esac
mv "$A" "$STATE/armed.used-$(date +%Y%m%d-%H%M%S)"

# 2. No publish request left from before.
nvram -d rmb-vcn >/dev/null 2>&1 && say "NVRAM rmb-vcn deleted"

case " $BOOTARGS " in
  *" -rmbvcn "*) ;;
  *) say "this boot has no -rmbvcn: nothing to watch"; echo "NOT-A-TEST-BOOT" > "$STATE/last-result"; exit 0 ;;
esac

# 3. The boot is confirmed good, or the machine restarts.
BOOT=$(sysctl -n kern.boottime 2>/dev/null | sed -n 's/.* sec = \([0-9]*\).*/\1/p')
STAMP=$(date -r "${BOOT:-0}" +%Y%m%d%H%M.%S 2>/dev/null || date -d "@${BOOT:-0}" +%Y%m%d%H%M.%S)
touch -t "$STAMP" "$STATE/boot-mark"
kextlines() { dmesg 2>/dev/null | grep -a -E "RembrandtGfx: (vcn|novcn):" | cut -c1-400; }
SEEN=$(kextlines | wc -l | tr -d ' ')
kextlines >> "$LOG"
END=$(( $(date +%s) + ${MIN:-3} * 60 ))
WHY=
while :; do
  NEW=$(find "$REPORTS" -type f \( -name '*.panic' -o -name '*.gpuRestart' \) -newer "$STATE/boot-mark" 2>/dev/null | head -1)
  if [ -n "$NEW" ]; then WHY="new report: $NEW"; break; fi
  [ "$(date +%s)" -lt "$END" ] || break
  sleep "$STEP"
done
if [ -z "$WHY" ]; then
  pgrep -x WindowServer >/dev/null 2>&1 || WHY="WindowServer is not running"
  U=$(stat -f %Su /dev/console 2>/dev/null)
  if [ -z "$WHY" ] && { [ -z "$U" ] || [ "$U" = root ]; }; then WHY="no user at the console"; fi
fi
kextlines | tail -n +$(( SEEN + 1 )) >> "$LOG"
if [ -z "$WHY" ]; then
  say "CONFIRMED after ${MIN:-3} min: WindowServer running, user $U at the console, no new report. The EFI holds the configuration of before; 'test-vcn.sh keep' makes -rmbvcn stay."
  echo "CONFIRMED" > "$STATE/last-result"
  exit 0
fi
say "NOT CONFIRMED: $WHY. Restarting into the configuration of before."
echo "NOT-CONFIRMED: $WHY" > "$STATE/last-result"
sync
shutdown -r now
