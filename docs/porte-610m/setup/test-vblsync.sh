#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Puts the kext of patch 0054 and the boot-arg -rmbvblsync in the EFI, so the display tick follows the
# vertical blank of OTG0, measures the tick rate from the driver log, and takes them out again.
#
#   bash test-vblsync.sh                 build the kext, show the plan, ask YES, copy the EFI twice, write
#   bash test-vblsync.sh --kext DIR      use a RembrandtGfx.kext that is already built
#   bash test-vblsync.sh --efi diskXsY   EFI partition (default: disk0s1)
#   bash test-vblsync.sh --dry-run       show the plan and stop
#   bash test-vblsync.sh --check         tick rate of the current boot, read from the driver log (writes nothing)
#   bash test-vblsync.sh --undo          put back config.plist and RembrandtGfx.kext from the newest copy
#
# What it writes in the EFI: EFI/OC/Kexts/RembrandtGfx.kext and the boot-args string of
# EFI/OC/config.plist, which gains " -rmbvblsync". Every other key of config.plist is compared before
# and after and must be equal. Before writing, the whole EFI folder is copied to
# ~/EFI-before-vblsync-<time> and to the CATREC volume (read from Linux), and both copies are compared
# with the EFI.
set -eu
EFIDISK=disk0s1; KEXT=; DRY=; UNDO=; CHECK=
while [ $# -gt 0 ]; do
  case "$1" in
    --kext) KEXT=$2; shift 2 ;;
    --efi) EFIDISK=$2; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    --undo) UNDO=1; shift ;;
    --check) CHECK=1; shift ;;
    -h|--help) sed -n '5,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done
HERE=$(cd "$(dirname "$0")" && pwd)
NVRAM_GUID=7C436110-AB2A-4BBB-A880-FE41995C9F82
ok() { echo "ok   $*"; }
stop() { echo "STOP $*" >&2; exit 1; }
command -v python3 >/dev/null && python3 -c 1 2>/dev/null || stop "python3 is missing. Install Apple's command line tools with: xcode-select --install"

# Mount point of a disk or volume, read from diskutil (the EFI of this notebook mounts as "NO NAME").
mountpoint_of() {
  diskutil info -plist "$1" 2>/dev/null | python3 -I -c '
import plistlib, sys
try:
    print(plistlib.loads(sys.stdin.buffer.read()).get("MountPoint", ""))
except Exception:
    print("")'
}
MOUNTED=
cleanup() { [ -n "$MOUNTED" ] && diskutil unmount "$EFIDISK" >/dev/null 2>&1 || true; }
trap cleanup EXIT
mount_efi() {
  MP=$(mountpoint_of "$EFIDISK")
  if [ -z "$MP" ]; then
    echo "     mounting $EFIDISK (sudo asks for the password)"
    sudo diskutil mount "$EFIDISK" >/dev/null || stop "could not mount $EFIDISK. See: diskutil list"
    MOUNTED=1
    MP=$(mountpoint_of "$EFIDISK")
  fi
  [ -n "$MP" ] && [ -d "$MP" ] || stop "$EFIDISK has no mount point."
  OC="$MP/EFI/OC"
  [ -f "$OC/config.plist" ] || stop "there is no EFI/OC/config.plist in \"$MP\" ($EFIDISK). Pass --efi diskXsY."
  ok "EFI: $EFIDISK mounted at \"$MP\""
}
bootargs() {
  python3 -I - "$1" "$NVRAM_GUID" <<'PY'
import plistlib, sys
c = plistlib.load(open(sys.argv[1], 'rb'))
print(c['NVRAM']['Add'][sys.argv[2]]['boot-args'])
PY
}
# '._*': attribute files macOS keeps on FAT volumes; on APFS they are attributes, not files
same_tree() { diff -r -x '._*' "$1" "$2" >/dev/null 2>&1; }

# --check: ticks per second of the current boot, from the tick lines of the driver's disk log.
if [ -n "$CHECK" ]; then
  LOG=/private/var/log/rmb-msgbuf.log
  [ -r "$LOG" ] || stop "$LOG is not readable."
  python3 -I - "$LOG" <<'PY'
import re, sys
text = open(sys.argv[1], 'rb').read().decode('utf-8', 'replace')
boot = text[text.rfind('disklog: new boot'):] if 'disklog: new boot' in text else text
mode = re.findall(r'gopfb: tick (follows OTG0 V_BLANK_START \(-rmbvblsync\)|by timer \(IOSleep\))', boot)
print("     tick: %s" % (mode[-1] if mode else "by timer (kext without patch 0054)"))
t = re.search(r'OTG0 total (\d+)x(\d+)', boot)
if t: print("     OTG0 total %sx%s" % t.groups())
pts = [(float(a), int(b)) for a, b in re.findall(r'^\[\s*(\d+\.\d+)\]: RembrandtGfx: gopfb: tick (\d+),', boot, re.M)]
if len(pts) < 2:
    sys.exit("     the log has %d tick line(s) with a time stamp; the second one comes 10 minutes after the boot." % len(pts))
(t0, n0), (t1, n1) = pts[0], pts[-1]
print("     ticks %d to %d in %.3f s: %.2f ticks per second" % (n0, n1, t1 - t0, (n1 - n0) / (t1 - t0)))
for a, b, c in re.findall(r'vblsync tick (\d+): (\d+) on OTG0 blank, (\d+) on the frame period', boot)[-3:]:
    print("     tick %s: %s on OTG0 blank, %s on the frame period" % (a, b, c))
PY
  exit 0
fi

if [ -n "$UNDO" ]; then
  B=
  for d in $(ls -d "$HOME"/EFI-before-vblsync-* 2>/dev/null | sort -r); do
    [ -f "$d/EFI/OC/config.plist" ] || continue
    case " $(bootargs "$d/EFI/OC/config.plist") " in *" -rmbvblsync "*) continue ;; esac
    B=$d; break
  done
  [ -n "$B" ] || stop "there is no copy ~/EFI-before-vblsync-* without -rmbvblsync to restore from."
  [ -d "$B/EFI/OC/Kexts/RembrandtGfx.kext" ] || stop "$B has no EFI/OC/Kexts/RembrandtGfx.kext."
  mount_efi
  echo "     copy to restore from: $B"
  echo "     boot-args now:        $(bootargs "$OC/config.plist")"
  echo "     boot-args restored:   $(bootargs "$B/EFI/OC/config.plist")"
  [ -z "$DRY" ] || { echo "     --dry-run: nothing written."; exit 0; }
  printf '   Type YES to restore config.plist and RembrandtGfx.kext: '; read -r R
  case "$R" in YES|yes) ;; *) stop "cancelled. Nothing was written." ;; esac
  S=$(date +%Y%m%d-%H%M%S)
  mkdir -p "$B/undone-$S"
  sudo cp "$OC/config.plist" "$B/undone-$S/config.plist"
  [ ! -d "$OC/Kexts/RembrandtGfx.kext" ] || sudo mv "$OC/Kexts/RembrandtGfx.kext" "$B/undone-$S/RembrandtGfx.kext"
  sudo cp -R "$B/EFI/OC/Kexts/RembrandtGfx.kext" "$OC/Kexts/RembrandtGfx.kext"
  sudo cp "$B/EFI/OC/config.plist" "$OC/config.plist"
  cmp -s "$B/EFI/OC/config.plist" "$OC/config.plist" || stop "config.plist in the EFI differs from the copy after the restore."
  same_tree "$B/EFI/OC/Kexts/RembrandtGfx.kext" "$OC/Kexts/RembrandtGfx.kext" || stop "RembrandtGfx.kext in the EFI differs from the copy after the restore."
  ok "config.plist and RembrandtGfx.kext are the ones of $B"
  ok "what was in the EFI went to $B/undone-$S"
  echo "     Restart to boot without -rmbvblsync."
  exit 0
fi

# 1. The kext with patch 0054.
if [ -z "$KEXT" ]; then
  PATCHES="$HERE/../patches"
  ls "$PATCHES"/0054-*.patch >/dev/null 2>&1 || stop "patch 0054 is not in $PATCHES."
  if [ -n "$DRY" ]; then
    echo "     --dry-run: the kext would be built with $HERE/build-mac.sh (output ~/fzdrv/out/RembrandtGfx.kext)."
    KEXT="$HOME/fzdrv/out/RembrandtGfx.kext"
  else
    echo "     building the kext (build-mac.sh, a few minutes)"
    bash "$HERE/build-mac.sh" "$PATCHES" || stop "the build failed. Nothing was written in the EFI."
    KEXT="$HOME/fzdrv/out/RembrandtGfx.kext"
  fi
fi
BIN="$KEXT/Contents/MacOS/RembrandtGfx"
if [ -f "$BIN" ]; then
  grep -a -q "follows OTG0 V_BLANK_START (-rmbvblsync)" "$BIN" || stop "$KEXT does not carry patch 0054 (its log line is not in it)."
  ok "kext with patch 0054: $KEXT ($(shasum -a 256 "$BIN" | cut -c1-16)...)"
elif [ -z "$DRY" ]; then
  stop "$BIN does not exist."
fi

# 2. EFI and the two places of the copy.
mount_efi
[ -d "$OC/Kexts/RembrandtGfx.kext" ] || stop "the EFI has no EFI/OC/Kexts/RembrandtGfx.kext: install the driver first (install-610m.sh)."
OLD=$(bootargs "$OC/config.plist")
case " $OLD " in
  *" -rmbvblsync "*) stop "boot-args already carry -rmbvblsync. To apply again, first run: bash $0 --undo" ;;
esac
NEW="$OLD -rmbvblsync"
CAT=$(mountpoint_of CATREC)
if [ -z "$CAT" ]; then
  diskutil mount CATREC >/dev/null 2>&1 || sudo diskutil mount CATREC >/dev/null 2>&1 || true
  CAT=$(mountpoint_of CATREC)
fi
[ -n "$CAT" ] && [ -d "$CAT" ] || stop "the CATREC volume is not mounted and did not mount. The copy Linux reads goes there."
[ -w "$CAT" ] || stop "\"$CAT\" is not writable."
NEEDK=$(( $(du -sk "$MP/EFI" | cut -f1) + 4096 ))
FREEK=$(df -k "$CAT" | awk 'NR==2 {print $4}')
[ "$FREEK" -ge "$NEEDK" ] || stop "\"$CAT\" has $FREEK KB free; the copy needs $NEEDK KB."
HOMEFREEK=$(df -k "$HOME" | awk 'NR==2 {print $4}')
[ "$HOMEFREEK" -ge "$NEEDK" ] || stop "$HOME has $HOMEFREEK KB free; the copy needs $NEEDK KB."
ok "CATREC mounted at \"$CAT\", $FREEK KB free (the copy takes $NEEDK KB)"
S=$(date +%Y%m%d-%H%M%S)
B="$HOME/EFI-before-vblsync-$S"
C="$CAT/EFI-before-vblsync-$S"

echo
echo "   Plan:"
echo "   1. copy \"$MP/EFI\" to $B/EFI and to \"$C/EFI\", compare both with the EFI"
echo "   2. move EFI/OC/Kexts/RembrandtGfx.kext to $B/replaced/ and put $KEXT in its place"
echo "   3. boot-args, the only key of config.plist that changes:"
echo "        now:   $OLD"
echo "        after: $NEW"
echo "   Way back: bash $0 --undo, or from Linux copy \"EFI-before-vblsync-$S/EFI/OC/config.plist\" of CATREC over EFI/OC/config.plist."
[ -z "$DRY" ] || { echo "   --dry-run: nothing written."; exit 0; }
printf '   Type YES to continue: '; read -r R
case "$R" in YES|yes) ;; *) stop "cancelled. Nothing was written." ;; esac

# 3. The two copies, compared before anything is written in the EFI.
mkdir -p "$B" "$C"
cp -R "$MP/EFI" "$B/EFI"
cp -R "$MP/EFI" "$C/EFI"
same_tree "$MP/EFI" "$B/EFI" || stop "the copy in $B differs from the EFI. Nothing was written in the EFI."
same_tree "$MP/EFI" "$C/EFI" || stop "the copy in \"$C\" differs from the EFI. Nothing was written in the EFI."
ok "copy in $B equals the EFI"
ok "copy in \"$C\" equals the EFI"

# 4. New config.plist, built and checked outside the EFI.
W=$(mktemp -d)
cp "$OC/config.plist" "$W/config.plist"
python3 -I - "$W/config.plist" "$OC/config.plist" "$NVRAM_GUID" "$NEW" <<'PY'
import plistlib, sys
new, old, guid, args = sys.argv[1:5]
c = plistlib.load(open(new, 'rb'))
c['NVRAM']['Add'][guid]['boot-args'] = args
plistlib.dump(c, open(new, 'wb'), sort_keys=False)
a = plistlib.load(open(old, 'rb')); b = plistlib.load(open(new, 'rb'))
assert b['NVRAM']['Add'][guid]['boot-args'] == args
b['NVRAM']['Add'][guid]['boot-args'] = a['NVRAM']['Add'][guid]['boot-args']
if a != b:
    sys.exit("config.plist: a key other than boot-args changed")
print("ok   config.plist: every key equal to the one in the EFI except boot-args (%d kexts in Kernel/Add, %d enabled)"
      % (len(a['Kernel']['Add']), sum(1 for k in a['Kernel']['Add'] if k.get('Enabled'))))
PY
if command -v plutil >/dev/null; then plutil -lint "$W/config.plist" >/dev/null || stop "plutil rejects the new config.plist. Nothing was written in the EFI."; fi

# 5. Write: kext, then config.plist.
mkdir -p "$B/replaced"
sudo mv "$OC/Kexts/RembrandtGfx.kext" "$B/replaced/RembrandtGfx.kext"
same_tree "$B/replaced/RembrandtGfx.kext" "$B/EFI/OC/Kexts/RembrandtGfx.kext" || stop "the kext moved out of the EFI differs from the copy. Run: bash $0 --undo"
sudo cp -R "$KEXT" "$OC/Kexts/RembrandtGfx.kext"
same_tree "$KEXT" "$OC/Kexts/RembrandtGfx.kext" || stop "the kext in the EFI differs from $KEXT. Run: bash $0 --undo"
sudo cp "$W/config.plist" "$OC/config.plist"
cmp -s "$W/config.plist" "$OC/config.plist" || stop "config.plist in the EFI differs from the one written. Run: bash $0 --undo"
rm -rf "$W"
ok "RembrandtGfx.kext with patch 0054 in the EFI"
ok "boot-args: $(bootargs "$OC/config.plist")"
cat <<EOF

   Restart. After the boot, 10 minutes later (the second tick line of the log):
     bash $0 --check                   ticks per second and the vblsync counters
   Way back on macOS:  bash $0 --undo
   Way back on Linux:  copy EFI-before-vblsync-$S/EFI/OC/config.plist of CATREC over EFI/OC/config.plist
                       of the EFI partition (nvme0n1p1). Without -rmbvblsync the new kext keeps the timer tick.
EOF
