#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Hardware video (VCN) test in stages, each with its way back. Patches 0053, 0055 and 0058.
#
#   bash test-vcn.sh kext      stage 0: build the kext (0001 to 0055 and 0058), copy the EFI twice, swap
#                              the kext. boot-args stay as they are: the new kext then behaves as the
#                              one before
#   bash test-vcn.sh arm       stage 1: boot-args gain -rmbvcn for ONE boot. Installs the guard
#                              (rmbvcn-guard.sh): the first act of that boot is to write the config.plist
#                              of before back to the EFI; if the boot is not confirmed good in 3 minutes
#                              the machine restarts. With patch 0058 the kext publishes the codecs by
#                              itself in that boot, 20 s after the accelerator, once its checks pass
#   bash test-vcn.sh arm --ask the same with -rmbvcnask: the codecs stay hidden until 'show'
#   bash test-vcn.sh show      in a boot with -rmbvcn, no restart: the codecs are published (NVRAM
#                              rmb-vcn-off deleted; NVRAM rmb-vcn written when the kext waits for it).
#                              The kext does it only if its checks pass
#   bash test-vcn.sh hide      the codecs are hidden again (NVRAM rmb-vcn deleted; NVRAM rmb-vcn-off
#                              written when the kext publishes by itself)
#   bash test-vcn.sh status    the "vcn:" lines of this boot, the guard log, the codec properties
#   bash test-vcn.sh keep      after the tests: -rmbvcn stays in boot-args (no guard); --ask adds
#                              -rmbvcnask
#   bash test-vcn.sh --undo    kext of before back from the newest copy, -rmbvcn out of boot-args,
#                              guard removed
# Options: --kext DIR (a RembrandtGfx.kext already built), --efi diskXsY (default disk0s1),
#          --minutes N (guard window, default 3), --dry-run (show the plan and stop),
#          --with ARG (arm, keep: one more boot-arg written with -rmbvcn, such as -rmbsensors; may repeat;
#          --undo takes it out again).
#
# What is written in the EFI: EFI/OC/Kexts/RembrandtGfx.kext (kext, --undo) and the boot-args string
# of EFI/OC/config.plist (arm, keep, --undo). Every other key of config.plist is compared before and
# after and must be equal. Before the kext is swapped the whole EFI folder is copied to
# ~/EFI-before-vcn-<time> and, without EFI/vmlinuz (not used by OpenCore), to the CATREC volume (read
# from Linux); both are compared with the EFI.
set -eu
EFIDISK=disk0s1; KEXT=; DRY=; UNDO=; CMD=; MINUTES=3; ASK=; WITH=
usage() { sed -n '5,37p' "$0" | sed 's/^# \{0,1\}//'; }
while [ $# -gt 0 ]; do
  case "$1" in
    kext|arm|show|hide|status|keep) CMD=$1; shift ;;
    --kext) KEXT=$2; shift 2 ;;
    --efi) EFIDISK=$2; shift 2 ;;
    --minutes) MINUTES=$2; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    --undo) UNDO=1; shift ;;
    --ask) ASK=1; shift ;;
    --with) WITH="$WITH $2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done
[ -n "$CMD" ] || [ -n "$UNDO" ] || { usage; exit 2; }
HERE=$(cd "$(dirname "$0")" && pwd)
NVRAM_GUID=7C436110-AB2A-4BBB-A880-FE41995C9F82
STATE=${RMBVCN_STATE:-/var/db/rmbvcn-guard}
DAEMON=${RMBVCN_DAEMON:-/Library/LaunchDaemons/com.rluf.rmbvcn-guard.plist}
GUARD=${RMBVCN_GUARD:-/usr/local/libexec/rmbvcn-guard.sh}
ACCEL=AMDRadeonX6000_AMDNavi23GraphicsAccelerator
MARK53="vcn: -rmbvcn: AmdTtlServices::getFirmware"
MARK55="vcn: codecs hidden; publish request"
MARK58="vcn: publish request %s%s"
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
mount_catrec() {
  CAT=$(mountpoint_of CATREC)
  if [ -z "$CAT" ]; then
    diskutil mount CATREC >/dev/null 2>&1 || sudo diskutil mount CATREC >/dev/null 2>&1 || true
    CAT=$(mountpoint_of CATREC)
  fi
  [ -n "$CAT" ] && [ -d "$CAT" ] || stop "the CATREC volume is not mounted and did not mount. The copy Linux reads goes there."
  [ -w "$CAT" ] || stop "\"$CAT\" is not writable."
}
bootargs() {
  python3 -I - "$1" "$NVRAM_GUID" <<'PY'
import plistlib, sys
c = plistlib.load(open(sys.argv[1], 'rb'))
print(c['NVRAM']['Add'][sys.argv[2]]['boot-args'])
PY
}
# $1 = file to write, $2 = the config.plist it comes from, $3 = its new boot-args.
new_config() {
  cp "$2" "$1"
  python3 -I - "$1" "$2" "$NVRAM_GUID" "$3" <<'PY'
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
  if command -v plutil >/dev/null; then plutil -lint "$1" >/dev/null || stop "plutil rejects the new config.plist. Nothing was written in the EFI."; fi
}
without_vcn() { echo " $1 " | sed -e 's/ -rmbvcnshow / /g' -e 's/ -rmbvcnask / /g' -e 's/ -rmbvcn / /g' -e 's/^ *//' -e 's/ *$//'; }
# macOS adds "._*" files when it copies to a FAT volume (EFI, CATREC); they are not part of the comparison.
same_tree() { diff -r -x '._*' "$1" "$2" >/dev/null 2>&1; }
sha() { shasum -a 256 "$1" | cut -c1-64; }
has() { grep -a -q "$1" "$2" 2>/dev/null; }
running_vcn() { case " $(sysctl -n kern.bootargs 2>/dev/null) " in *" -rmbvcn "*) return 0 ;; esac; return 1; }
# The kext lines: from dmesg when sudo needs no password here, otherwise from the kext's log file.
MSGLOG=${RMBVCN_MSGLOG:-/private/var/log/rmb-msgbuf.log}
vcn_lines() {
  local pat="RembrandtGfx: (vcn|novcn):|ativvaxy_vcn|fw is unsupported|s3 wait" out
  out=$(sudo -n dmesg 2>/dev/null | grep -a -E "$pat" | cut -c1-330 | tail -"$1" || true)
  if [ -z "$out" ] && [ -r "$MSGLOG" ]; then
    echo "     (read from $MSGLOG)"
    out=$(grep -a -E "$pat" "$MSGLOG" | cut -c1-330 | tail -"$1" || true)
  fi
  [ -z "$out" ] || echo "$out"
}
# Distinct property names: ioreg shows the accelerator's properties on more than one node.
codec_props() {
  ioreg -r -c "$ACCEL" -d 1 -w0 2>/dev/null | grep -o -E '"(IOGVA[A-Za-z0-9]*|IOVARendererID|IOVARendererSubID|IODVDBundleName)"' | sort -u | wc -l | tr -d ' '
}
asking() { case " $(sysctl -n kern.bootargs 2>/dev/null) " in *" -rmbvcnask "*) return 0 ;; esac; return 1; }
remove_guard() {
  sudo rm -f "$DAEMON" "$GUARD"
  [ ! -f "$STATE/armed" ] || sudo mv "$STATE/armed" "$STATE/armed.removed-$(date +%Y%m%d-%H%M%S)"
}

# ---- The readings and stage 2. Nothing here touches the EFI.
case "$CMD" in
  status)
    echo "boot-args of this boot: $(sysctl -n kern.bootargs 2>/dev/null)"
    echo "NVRAM rmb-vcn: $(nvram rmb-vcn 2>/dev/null || echo absent)"
    echo "NVRAM rmb-vcn-off: $(nvram rmb-vcn-off 2>/dev/null || echo absent)"
    echo "codec properties on the accelerator: $(codec_props) (8 = published, 0 = hidden)"
    if [ -f "$STATE/armed" ]; then echo "guard: armed for the next boot"; else echo "guard: not armed"; fi
    echo "guard, last result: $(cat "$STATE/last-result" 2>/dev/null || echo none)"
    [ ! -f "$STATE/guard.log" ] || { echo "-- guard log, last 12 lines"; tail -12 "$STATE/guard.log"; }
    echo "-- kext lines of this boot (sudo dmesg)"
    vcn_lines 40
    exit 0 ;;
  show)
    running_vcn || stop "this boot has no -rmbvcn in boot-args. Run 'arm' and restart first."
    [ ! -f "$STATE/armed" ] || stop "the guard is still armed: this is not the boot of stage 1."
    R=$(cat "$STATE/last-result" 2>/dev/null || echo none)
    [ "$R" = CONFIRMED ] || [ -f "$STATE/kept" ] || stop "the guard has not confirmed this boot (last result: $R). See: bash $0 status"
    [ -z "$DRY" ] || { echo "     --dry-run: would run: sudo nvram -d rmb-vcn-off; sudo nvram rmb-vcn=1 if the codecs are still hidden"; exit 0; }
    ! sudo nvram -d rmb-vcn-off 2>/dev/null || ok "NVRAM rmb-vcn-off deleted"
    asking || sleep ${RMBVCN_STEP:-3}
    if asking || [ "$(codec_props)" = 0 ]; then
      sudo nvram rmb-vcn=1
      ok "NVRAM rmb-vcn=1 written; a kext that waits for the request reads it every second"
    fi
    sleep ${RMBVCN_STEP:-4}
    vcn_lines 14
    echo "codec properties on the accelerator: $(codec_props) (8 = published; 0 = the kext kept them hidden and says why in the lines above)"
    echo "     Take the request back with: bash $0 hide"
    exit 0 ;;
  hide)
    [ -z "$DRY" ] || { echo "     --dry-run: would run: sudo nvram -d rmb-vcn; sudo nvram rmb-vcn-off=1 if the codecs are still published"; exit 0; }
    sudo nvram -d rmb-vcn 2>/dev/null || true
    sleep ${RMBVCN_STEP:-3}
    ok "NVRAM rmb-vcn deleted; codec properties on the accelerator: $(codec_props)"
    # A kext with patch 0058 and no -rmbvcnask publishes by itself: its switch is NVRAM rmb-vcn-off.
    if ! asking && [ "$(codec_props)" != 0 ]; then
      sudo nvram rmb-vcn-off=1
      sleep ${RMBVCN_STEP:-3}
      ok "NVRAM rmb-vcn-off=1 written (it stays for the next boots; 'show' or 'sudo nvram -d rmb-vcn-off' deletes it); codec properties on the accelerator: $(codec_props)"
    fi
    exit 0 ;;
esac

# ---- --undo: the kext of before, boot-args without -rmbvcn, no guard.
if [ -n "$UNDO" ]; then
  B=
  for d in $(ls -d "$HOME"/EFI-before-vcn-2* 2>/dev/null | sort -r); do
    [ -d "$d/EFI/OC/Kexts/RembrandtGfx.kext" ] || continue
    ! has "$MARK58" "$d/EFI/OC/Kexts/RembrandtGfx.kext/Contents/MacOS/RembrandtGfx" || continue
    B=$d; break
  done
  [ -n "$B" ] || stop "there is no copy ~/EFI-before-vcn-<time> with the kext of before to restore from."
  mount_efi
  OLD=$(bootargs "$OC/config.plist"); NEW=$(without_vcn "$OLD")
  for a in $(cat "$STATE/extra-args" 2>/dev/null); do NEW=$(echo " $NEW " | sed -e "s/ $a / /g" -e 's/^ *//' -e 's/ *$//'); done
  echo "     kext to restore:  $B/EFI/OC/Kexts/RembrandtGfx.kext"
  echo "     boot-args now:    $OLD"
  echo "     boot-args after:  $NEW"
  echo "     guard:            $DAEMON and $GUARD removed, NVRAM rmb-vcn and rmb-vcn-off deleted"
  [ -z "$DRY" ] || { echo "     --dry-run: nothing written."; exit 0; }
  printf '   Type YES to restore: '; read -r R
  case "$R" in YES|yes) ;; *) stop "cancelled. Nothing was written." ;; esac
  S=$(date +%Y%m%d-%H%M%S)
  mkdir -p "$B/undone-$S"
  cp "$OC/config.plist" "$B/undone-$S/config.plist"
  remove_guard
  sudo rm -f "$STATE/kept" "$STATE/extra-args"
  sudo nvram -d rmb-vcn 2>/dev/null || true
  sudo nvram -d rmb-vcn-off 2>/dev/null || true
  if [ "$NEW" != "$OLD" ]; then
    W=$(mktemp -d)
    new_config "$W/config.plist" "$OC/config.plist" "$NEW"
    sudo cp "$W/config.plist" "$OC/config.plist"
    cmp -s "$W/config.plist" "$OC/config.plist" || stop "config.plist in the EFI differs from the one written. The one of before is $B/undone-$S/config.plist"
    rm -rf "$W"
  fi
  [ ! -d "$OC/Kexts/RembrandtGfx.kext" ] || sudo mv "$OC/Kexts/RembrandtGfx.kext" "$B/undone-$S/RembrandtGfx.kext"
  sudo cp -R "$B/EFI/OC/Kexts/RembrandtGfx.kext" "$OC/Kexts/RembrandtGfx.kext"
  same_tree "$B/EFI/OC/Kexts/RembrandtGfx.kext" "$OC/Kexts/RembrandtGfx.kext" || stop "RembrandtGfx.kext in the EFI differs from the copy after the restore."
  ok "RembrandtGfx.kext is the one of $B"
  ok "boot-args: $(bootargs "$OC/config.plist")"
  ok "what was in the EFI went to $B/undone-$S"
  echo "     Restart to boot with the kext of before."
  exit 0
fi

# ---- Stage 1 (arm) and keep: boot-args only. The kext of stage 0 is already in the EFI.
if [ "$CMD" = arm ] || [ "$CMD" = keep ]; then
  mount_efi
  has "$MARK55" "$OC/Kexts/RembrandtGfx.kext/Contents/MacOS/RembrandtGfx" || stop "the kext in the EFI does not carry patch 0055. Run stage 0 first: bash $0 kext"
  OLD=$(bootargs "$OC/config.plist")
  case " $OLD " in *" -rmbvcn "*) stop "boot-args already carry -rmbvcn. To start again: bash $0 --undo" ;; esac
  NEW="$OLD -rmbvcn"
  [ -z "$ASK" ] || NEW="$NEW -rmbvcnask"
  EXTRA=
  for a in $WITH; do
    case "$a" in -*) ;; *) stop "--with takes one boot-arg that starts with '-': $a" ;; esac
    case " $NEW " in *" $a "*) ;; *) NEW="$NEW $a"; EXTRA="$EXTRA $a" ;; esac
  done
  if [ -z "$ASK" ] && has "$MARK58" "$OC/Kexts/RembrandtGfx.kext/Contents/MacOS/RembrandtGfx"; then
    MODE="the kext publishes the codecs by itself 20 s after the accelerator, once its checks pass (patch 0058)"
  else
    MODE="the codecs stay hidden until: bash $0 show"
  fi
  mount_catrec
  S=$(date +%Y%m%d-%H%M%S)
  B="$HOME/EFI-before-vcn-$CMD-$S"; C="$CAT/EFI-before-vcn-$CMD-$S"
  UUID=$(diskutil info "$EFIDISK" 2>/dev/null | sed -n 's/^ *Volume UUID: *//p' | head -1)
  echo
  echo "   Plan ($CMD):"
  echo "   1. copy EFI/OC/config.plist to $B/ and to \"$C/\", compare both"
  if [ "$CMD" = arm ]; then
    [ -n "$UUID" ] || stop "diskutil gives no Volume UUID for $EFIDISK: the guard finds the EFI by it."
    [ -f "$HERE/rmbvcn-guard.sh" ] || stop "$HERE/rmbvcn-guard.sh is missing."
    echo "   2. install the guard: $GUARD, $DAEMON, state in $STATE"
    echo "      (EFI volume $UUID, window $MINUTES min)"
    echo "   3. boot-args for the NEXT BOOT ONLY (the guard writes the ones of now back as its first act):"
  else
    echo "   2. boot-args, to stay:"
  fi
  echo "        now:   $OLD"
  echo "        after: $NEW"
  echo "      with these boot-args $MODE"
  echo "   Way back from Linux: copy \"EFI-before-vcn-$CMD-$S/config.plist\" of CATREC over EFI/OC/config.plist."
  [ -z "$DRY" ] || { echo "   --dry-run: nothing written."; exit 0; }
  printf '   Type YES to continue: '; read -r R
  case "$R" in YES|yes) ;; *) stop "cancelled. Nothing was written." ;; esac
  mkdir -p "$B" "$C"
  cp "$OC/config.plist" "$B/config.plist"
  cp "$OC/config.plist" "$C/config.plist"
  cmp -s "$OC/config.plist" "$B/config.plist" || stop "the copy in $B differs from the EFI. Nothing was written in the EFI."
  cmp -s "$OC/config.plist" "$C/config.plist" || stop "the copy in \"$C\" differs from the EFI. Nothing was written in the EFI."
  ok "config.plist copied to $B and to \"$C\", both equal to the EFI"
  W=$(mktemp -d)
  new_config "$W/config.plist" "$OC/config.plist" "$NEW"
  sudo mkdir -p "$STATE"
  # The boot-args this run adds besides -rmbvcn, for --undo.
  [ -z "$EXTRA" ] || echo "$EXTRA" | sudo tee "$STATE/extra-args" >/dev/null
  if [ "$CMD" = arm ]; then
    sudo mkdir -p "$STATE" "$(dirname "$GUARD")" "$(dirname "$DAEMON")"
    sudo chmod 755 "$STATE"
    sudo cp "$HERE/rmbvcn-guard.sh" "$GUARD"
    sudo chmod 755 "$GUARD"
    sudo cp "$OC/config.plist" "$STATE/config-previous.plist"
    # A file of the FAT volume comes as root's, mode 700: the copy has to be readable for the comparison below.
    sudo chmod 644 "$STATE/config-previous.plist"
    cat > "$W/daemon.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key><string>com.rluf.rmbvcn-guard</string>
	<key>ProgramArguments</key><array><string>/bin/bash</string><string>$GUARD</string></array>
	<key>RunAtLoad</key><true/>
</dict>
</plist>
PLIST
    sudo cp "$W/daemon.plist" "$DAEMON"
    sudo chmod 644 "$DAEMON"
    sudo chown 0:0 "$DAEMON" "$GUARD" 2>/dev/null || true
    printf 'EFI_UUID=%s\nTEST_SHA=%s\nPREV_SHA=%s\nMINUTES=%s\n' "$UUID" "$(sha "$W/config.plist")" "$(sha "$OC/config.plist")" "$MINUTES" > "$W/armed"
    sudo rm -f "$STATE/last-result" "$STATE/kept"
    sudo cp "$W/armed" "$STATE/armed"
    sudo chmod 644 "$STATE/armed"
    if [ "$(sha "$STATE/config-previous.plist")" != "$(sha "$OC/config.plist")" ] || [ ! -f "$GUARD" ] || [ ! -f "$DAEMON" ] || [ ! -f "$STATE/armed" ]; then
      remove_guard
      stop "the guard is not complete. Nothing was written in the EFI."
    fi
    ok "guard installed and armed for one boot"
  else
    sudo mkdir -p "$STATE"
    sudo touch "$STATE/kept"
  fi
  sudo cp "$W/config.plist" "$OC/config.plist"
  cmp -s "$W/config.plist" "$OC/config.plist" || stop "config.plist in the EFI differs from the one written. Run: bash $0 --undo"
  rm -rf "$W"
  ok "boot-args: $(bootargs "$OC/config.plist")"
  [ "$CMD" = arm ] || exit 0
  cat <<EOF

   Restart. In that boot the guard writes the boot-args of before back to the EFI at once, watches for
   $MINUTES minutes and restarts the machine if the boot is not confirmed. After the boot:
     bash $0 status      CONFIRMED, the "vcn:" lines, codec properties: 8 when the kext publishes
                         them by itself (patch 0058), 0 with --ask until 'show'
     bash $0 show        with --ask: publish the codecs in this same boot
     bash $0 hide        hide them again, no restart
   Outside the guard: a hang before launchd starts it (the first seconds of the boot) and a full freeze
   with no panic, which needs the power button. For the first, from Linux: copy
   EFI-before-vcn-$CMD-$S/config.plist of CATREC over EFI/OC/config.plist of the EFI partition (nvme0n1p1).
EOF
  exit 0
fi

# ---- Stage 0 (kext): the two copies and the kext swap. boot-args are not touched.
# 1. The kext with patches 0053, 0055 and 0058.
if [ -z "$KEXT" ]; then
  PATCHES="$HERE/../patches"
  for n in $(seq 1 55) 58; do
    ls "$PATCHES"/"$(printf %04d "$n")"-*.patch >/dev/null 2>&1 || stop "patch $(printf %04d "$n") is not in $PATCHES. The kext of this test is the series 0001 to 0055, whole, and 0058."
  done
  ok "patches 0001 to 0055 and 0058 in $PATCHES ($(ls "$PATCHES"/[0-9][0-9][0-9][0-9]-*.patch | wc -l | tr -d ' ') files)"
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
  has "$MARK53" "$BIN" || stop "$KEXT does not carry patch 0053 (no 'vcn:' lines in it)."
  has "$MARK55" "$BIN" || stop "$KEXT does not carry patch 0055."
  has "$MARK58" "$BIN" || stop "$KEXT does not carry patch 0058."
  ok "kext with patches 0053, 0055 and 0058: $KEXT ($(shasum -a 256 "$BIN" | cut -c1-16)...)"
elif [ -z "$DRY" ]; then
  stop "$BIN does not exist."
fi

# 2. EFI and the two places of the copy.
mount_efi
[ -d "$OC/Kexts/RembrandtGfx.kext" ] || stop "the EFI has no EFI/OC/Kexts/RembrandtGfx.kext: install the driver first (install-610m.sh)."
OLD=$(bootargs "$OC/config.plist")
case " $OLD " in
  *" -rmbvcn "*) stop "boot-args already carry -rmbvcn. To start again, first run: bash $0 --undo" ;;
esac
! has "$MARK58" "$OC/Kexts/RembrandtGfx.kext/Contents/MacOS/RembrandtGfx" || stop "the kext in the EFI already carries patch 0058. Next stage: bash $0 arm"
mount_catrec
# The copy on CATREC leaves EFI/vmlinuz out: OpenCore does not use it and the way back from Linux needs
# EFI/OC only. The copy in the home folder is whole.
SKIP=vmlinuz
NEEDK=$(( $(du -sk "$MP/EFI" | cut -f1) + 4096 ))
SKIPK=0; [ ! -e "$MP/EFI/$SKIP" ] || SKIPK=$(du -sk "$MP/EFI/$SKIP" | cut -f1)
NEEDCK=$(( NEEDK - SKIPK ))
FREEK=$(df -k "$CAT" | awk 'NR==2 {print $4}')
[ "$FREEK" -ge "$NEEDCK" ] || stop "\"$CAT\" has $FREEK KB free; the copy needs $NEEDCK KB."
HOMEFREEK=$(df -k "$HOME" | awk 'NR==2 {print $4}')
[ "$HOMEFREEK" -ge "$NEEDK" ] || stop "$HOME has $HOMEFREEK KB free; the copy needs $NEEDK KB."
ok "CATREC mounted at \"$CAT\", $FREEK KB free (the copy takes $NEEDCK KB, EFI/$SKIP left out; $NEEDK KB in $HOME)"
S=$(date +%Y%m%d-%H%M%S)
B="$HOME/EFI-before-vcn-$S"
C="$CAT/EFI-before-vcn-$S"

echo
echo "   Plan (kext):"
echo "   1. copy \"$MP/EFI\" to $B/EFI and, without EFI/$SKIP, to \"$C/EFI\"; compare both with the EFI"
echo "   2. move EFI/OC/Kexts/RembrandtGfx.kext to $B/replaced/ and put $KEXT in its place"
echo "   config.plist is not touched. boot-args stay: $OLD"
echo "   Way back: bash $0 --undo, or from Linux put \"EFI-before-vcn-$S/EFI/OC/Kexts/RembrandtGfx.kext\" of CATREC"
echo "   in place of EFI/OC/Kexts/RembrandtGfx.kext."
[ -z "$DRY" ] || { echo "   --dry-run: nothing written."; exit 0; }
printf '   Type YES to continue: '; read -r R
case "$R" in YES|yes) ;; *) stop "cancelled. Nothing was written." ;; esac

# 3. The two copies, compared before anything is written in the EFI.
mkdir -p "$B" "$C"
cp -R "$MP/EFI" "$B/EFI"
mkdir "$C/EFI"
for e in "$MP/EFI"/* "$MP/EFI"/.[!.]*; do
  [ -e "$e" ] || continue
  n=$(basename "$e")
  case "$n" in "$SKIP"|._*) continue ;; esac
  cp -R "$e" "$C/EFI/$n"
  same_tree "$e" "$C/EFI/$n" || stop "the copy of EFI/$n in \"$C\" differs from the EFI. Nothing was written in the EFI."
done
[ -f "$C/EFI/OC/config.plist" ] || stop "the copy in \"$C\" has no EFI/OC/config.plist. Nothing was written in the EFI."
same_tree "$MP/EFI" "$B/EFI" || stop "the copy in $B differs from the EFI. Nothing was written in the EFI."
ok "copy in $B equals the EFI"
ok "copy in \"$C\" equals the EFI (EFI/$SKIP left out)"

# 4. Write: the kext only.
mkdir -p "$B/replaced"
sudo mv "$OC/Kexts/RembrandtGfx.kext" "$B/replaced/RembrandtGfx.kext"
same_tree "$B/replaced/RembrandtGfx.kext" "$B/EFI/OC/Kexts/RembrandtGfx.kext" || stop "the kext moved out of the EFI differs from the copy. Run: bash $0 --undo"
sudo cp -R "$KEXT" "$OC/Kexts/RembrandtGfx.kext"
same_tree "$KEXT" "$OC/Kexts/RembrandtGfx.kext" || stop "the kext in the EFI differs from $KEXT. Run: bash $0 --undo"
cmp -s "$B/EFI/OC/config.plist" "$OC/config.plist" || stop "config.plist in the EFI changed during the kext swap. Run: bash $0 --undo"
ok "RembrandtGfx.kext with patches 0053, 0055 and 0058 in the EFI; config.plist equal to the copy"
cat <<EOF

   Restart. This boot has the boot-args of before: the kext leaves the VCN alone and hides the codecs,
   as the one before did. After the boot:
     bash $0 status      "novcn: hid 8 hardware video properties", no "vcn:" line, codec properties 0
     Hackintosh Video Tools: the same result as before the swap
   Next stage: bash $0 arm
   Way back on macOS:  bash $0 --undo
   Way back on Linux:  put EFI-before-vcn-$S/EFI/OC/Kexts/RembrandtGfx.kext of CATREC in place of
                       EFI/OC/Kexts/RembrandtGfx.kext of the EFI partition (nvme0n1p1).
EOF
