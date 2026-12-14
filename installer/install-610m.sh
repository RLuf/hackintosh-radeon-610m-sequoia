#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
#
# Installer for the Radeon 610M driver (RembrandtGfx) on macOS Sequoia with OpenCore.
#
# With no options it only CHECKS: detects the GPU, its path, the video BIOS and the OpenCore EFI,
# assembles everything in a temporary folder and shows what would change. Writes nothing to the EFI.
#
#   bash install-610m.sh                 check (nothing is written)
#   bash install-610m.sh --apply         back up the EFI and install
#   bash install-610m.sh --undo          restore EFI/OC from the newest backup
#
# Options (for when automatic detection is not enough):
#   --kext FILE       RembrandtGfx.kext or the release .zip (default: the kext next to this script,
#                     otherwise downloads the latest release and verifies SHA256SUMS)
#   --vfct FILE       copy of the ACPI VFCT table (from /sys/firmware/acpi/tables/VFCT on a Linux
#                     booted from a USB stick), if macOS does not publish it
#   --gpu-path PATH   GPU path in OpenCore, e.g. 'PciRoot(0x1)/Pci(0x8,0x1)/Pci(0x0,0x0)'
#   --vram-mb N       video memory reserved by the BIOS (UMA), in MB (default 2048)
#   --efi DISK        EFI partition to use, e.g. disk0s1 (default: the one OpenCore booted from)
#   --power           also install MendocinoPowerManagement.kext (CPU idle C1/C2 for the Ryzen 5 7520U,
#                     Mendocino family 17h model A0h; macOS 15.6 to 15.8, Darwin 24.6.0)
set -euo pipefail

REPO=RLuf/hackintosh-radeon-610m-sequoia
LILU_URL=https://github.com/acidanthera/Lilu/releases/download/1.7.2/Lilu-1.7.2-RELEASE.zip
OCGUID=4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102
HERE=$(cd "$(dirname "$0")" && pwd)
PY=$HERE/radeon610m.py
BACKUPS=$HOME/Radeon610M-backup

MODE=check; KEXT=; VFCT=; GPU=; VRAM=2048; EFIDISK=; POWER=no; PMKEXT=
while [ $# -gt 0 ]; do
  case "$1" in
    --apply|--aplicar) MODE=apply ;;
    --undo|--desfazer) MODE=undo ;;
    --kext) KEXT=$2; shift ;;
    --vfct) VFCT=$2; shift ;;
    --gpu-path) GPU=$2; shift ;;
    --vram-mb) VRAM=$2; shift ;;
    --efi) EFIDISK=$2; shift ;;
    --power) POWER=yes ;;
    -h|--help) sed -n '6,24p' "$0"; exit 0 ;;
    *) echo "unknown option: $1 (see --help)"; exit 2 ;;
  esac
  shift
done

step() { printf '\n== %s\n' "$*"; }
ok() { printf '   ok  %s\n' "$*"; }
warn() { printf '   WARNING  %s\n' "$*"; }
stop() { printf '\nSTOPPED: %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = Darwin ] || stop "this installer runs on macOS, on the machine that has the Radeon 610M."
command -v python3 >/dev/null && python3 -c 1 2>/dev/null || stop "python3 is missing. Install Apple's command line tools with: xcode-select --install"
W=$(mktemp -d /tmp/radeon610m.XXXXXX)
MP=; MOUNTED=
cleanup() { [ -n "$MOUNTED" ] && diskutil unmount "$MP" >/dev/null 2>&1 || true; rm -rf "$W"; }
trap cleanup EXIT

# ---------------------------------------------------------------- EFI
mount_efi() {
  step "OpenCore EFI partition"
  if [ -z "$EFIDISK" ]; then
    BP=$(nvram "$OCGUID:boot-path" 2>/dev/null | cut -f2- || true)
    UUID=$(printf '%s' "$BP" | grep -Eio 'GPT,[0-9A-F-]{36}' | head -1 | cut -c5- || true)
    [ -n "$UUID" ] || stop "could not find the partition OpenCore booted from (boot-path variable). Pass --efi diskXsY (see: diskutil list)."
    EFIDISK=$UUID
  fi
  INFO=$(diskutil info "$EFIDISK") || stop "diskutil does not recognize '$EFIDISK'."
  DEV=$(printf '%s\n' "$INFO" | sed -n 's/^ *Device Identifier: *//p')
  PUUID=$(printf '%s\n' "$INFO" | sed -n 's/^ *Disk \/ Partition UUID: *//p')
  printf '%s\n' "$INFO" | grep -Eq 'Partition Type: +EFI' || stop "$DEV is not an EFI partition."
  if printf '%s\n' "$INFO" | grep -Eq '(Removable Media|Device Location): +(Removable|External)'; then
    warn "$DEV is on an external/removable disk (USB stick?). The driver will be installed ON IT."
  fi
  MP=$(printf '%s\n' "$INFO" | sed -n 's/^ *Mount Point: *//p')
  if [ -z "$MP" ]; then
    echo "   mounting $DEV (asks for the administrator password)"
    sudo diskutil mount "$DEV" >/dev/null || stop "could not mount $DEV."
    MOUNTED=1
    MP=$(diskutil info "$DEV" | sed -n 's/^ *Mount Point: *//p')
  fi
  OC=$MP/EFI/OC
  [ -f "$OC/config.plist" ] || stop "there is no EFI/OC/config.plist on $DEV ($MP)."
  ok "$DEV mounted at $MP, OpenCore in EFI/OC"
}

# ---------------------------------------------------------------- undo
if [ "$MODE" = undo ]; then
  LAST=$(ls -1d "$BACKUPS"/*/ 2>/dev/null | sort | tail -1 || true)
  [ -n "$LAST" ] && [ -f "$LAST/EFI/OC/config.plist" ] || stop "there is no backup in $BACKUPS."
  # the partition is stored by UUID: when booting from a USB stick the internal disk may get another number
  # (efi-disco is the name written by releases up to v0041)
  if [ -z "$EFIDISK" ]; then
    if [ -f "$LAST/efi-disk" ]; then EFIDISK=$(cat "$LAST/efi-disk")
    elif [ -f "$LAST/efi-disco" ]; then EFIDISK=$(cat "$LAST/efi-disco"); fi
  fi
  mount_efi
  echo "   will restore EFI/OC from: $LAST"
  printf '   Type YES to continue: '; read -r R; [ "$R" = YES ] || stop "cancelled."
  sudo rm -rf "$OC" && sudo ditto "$LAST/EFI/OC" "$OC"
  ok "EFI/OC restored. Restart the computer."
  exit 0
fi

# ---------------------------------------------------------------- machine
step "Machine"
VER=$(sw_vers -productVersion)
case $VER in
  15.8.1) ok "macOS $VER" ;;
  15.8.3) warn "macOS $VER: the driver is built from 15.8.1 (24H32) binaries; its hooks resolve on 15.8.3 (24H241) and acceleration on 15.8.3 is being validated. If it does not boot, the way back is --undo or the USB stick." ;;
  *) warn "macOS $VER: the driver is built for macOS 15.8.1. If it does not boot, the way back is --undo or the USB stick." ;;
esac

python3 -I "$PY" detect --save-vfct "$W/VFCT.bin" --path-out "$W/gpu-path" | sed 's/^/   /' || true
if [ -z "$GPU" ]; then
  [ -s "$W/gpu-path" ] || stop "could not build the GPU path. Pass --gpu-path (the guide explains how to find it)."
  GPU=$(cat "$W/gpu-path")
fi
ok "GPU path: $GPU"
if [ -n "$VFCT" ]; then cp "$VFCT" "$W/VFCT.bin"; fi
[ -s "$W/VFCT.bin" ] || stop "the VFCT table (video BIOS) is missing. Pass --vfct FILE (the guide explains how to get it)."

# ---------------------------------------------------------------- ROM
step "Video BIOS for the driver"
python3 -I "$PY" rom "$W/VFCT.bin" "$W/610m-73ff-aug.rom" --vram-mb "$VRAM" | sed 's/^/   /'

# ---------------------------------------------------------------- kext
step "Driver (RembrandtGfx.kext)"
if [ -z "$KEXT" ] && [ -d "$HERE/../RembrandtGfx.kext" ]; then KEXT=$HERE/../RembrandtGfx.kext; fi
if [ -z "$KEXT" ]; then
  echo "   downloading the latest release from github.com/$REPO"
  curl -fsSL -o "$W/SHA256SUMS" "https://github.com/$REPO/releases/latest/download/SHA256SUMS" || stop "could not download the release SHA256SUMS."
  ZIP=$(awk '$2 ~ /^RembrandtGfx-.*\.zip$/ {print $2; exit}' "$W/SHA256SUMS")
  [ -n "$ZIP" ] || stop "the release SHA256SUMS does not list the kext .zip."
  curl -fsSL -o "$W/$ZIP" "https://github.com/$REPO/releases/latest/download/$ZIP" || stop "could not download $ZIP."
  (cd "$W" && grep " $ZIP\$" SHA256SUMS | shasum -a 256 -c - >/dev/null) || stop "the downloaded $ZIP does not match SHA256SUMS."
  ok "$ZIP downloaded and verified"
  KEXT=$W/$ZIP
fi
case "$KEXT" in
  *.zip) mkdir -p "$W/kext"; ditto -x -k "$KEXT" "$W/kext"; KEXT=$W/kext/RembrandtGfx.kext ;;
esac
[ -f "$KEXT/Contents/MacOS/RembrandtGfx" ] || stop "$KEXT is not a RembrandtGfx.kext."
ok "kext: $KEXT ($(shasum -a 256 "$KEXT/Contents/MacOS/RembrandtGfx" | cut -c1-16)…)"

# ---------------------------------------------------------------- CPU power module (optional)
if [ $POWER = yes ]; then
  step "CPU power module (MendocinoPowerManagement.kext)"
  # the kext implements C1/C2 for one processor only (family 17h, model A0h) and the pmDispatch ABI of Darwin 24.6.0
  FAM=$(sysctl -n machdep.cpu.family 2>/dev/null || echo ?); MOD=$(sysctl -n machdep.cpu.model 2>/dev/null || echo ?)
  [ "$FAM" = 23 ] && [ "$MOD" = 160 ] || stop "--power: this processor is family $FAM model $MOD; the module is only for family 23 (17h) model 160 (A0h), the Ryzen 5 7520U / Mendocino."
  [ "$(uname -r)" = 24.6.0 ] || warn "kernel $(uname -r): the module is built for Darwin 24.6.0 (macOS 15.6 to 15.8); OpenCore only loads it on 24.6.0."
  if [ -d "$HERE/../MendocinoPowerManagement.kext" ]; then PMKEXT=$HERE/../MendocinoPowerManagement.kext; else
    [ -s "$W/SHA256SUMS" ] || curl -fsSL -o "$W/SHA256SUMS" "https://github.com/$REPO/releases/latest/download/SHA256SUMS" || stop "could not download the release SHA256SUMS."
    PZIP=$(awk '$2 ~ /^MendocinoPowerManagement-.*\.zip$/ {print $2; exit}' "$W/SHA256SUMS")
    [ -n "$PZIP" ] || stop "the latest release does not carry MendocinoPowerManagement; use the package that has it next to RembrandtGfx.kext."
    curl -fsSL -o "$W/$PZIP" "https://github.com/$REPO/releases/latest/download/$PZIP" || stop "could not download $PZIP."
    (cd "$W" && grep " $PZIP\$" SHA256SUMS | shasum -a 256 -c - >/dev/null) || stop "the downloaded $PZIP does not match SHA256SUMS."
    mkdir -p "$W/pm"; ditto -x -k "$W/$PZIP" "$W/pm"; PMKEXT=$W/pm/MendocinoPowerManagement.kext
  fi
  [ -f "$PMKEXT/Contents/MacOS/MendocinoPowerManagement" ] || stop "$PMKEXT is not a MendocinoPowerManagement.kext."
  ok "kext: $PMKEXT ($(shasum -a 256 "$PMKEXT/Contents/MacOS/MendocinoPowerManagement" | cut -c1-16)…)"
fi

# ---------------------------------------------------------------- EFI and config
mount_efi
cp "$OC/config.plist" "$W/config.plist"
LILU=yes
[ -d "$OC/Kexts/Lilu.kext" ] || LILU=no
if [ $LILU = no ]; then
  warn "Lilu.kext is not in EFI/OC/Kexts; the official Lilu 1.7.2 will be installed."
  python3 -I - "$W/config.plist" <<'PY'
import plistlib, sys
p = sys.argv[1]; c = plistlib.load(open(p, 'rb'))
ka = c.setdefault('Kernel', {}).setdefault('Add', [])
if not any(e.get('BundlePath') == 'Lilu.kext' for e in ka):
    ka.insert(0, {'Arch': 'Any', 'BundlePath': 'Lilu.kext', 'Comment': 'Lilu', 'Enabled': True,
                  'ExecutablePath': 'Contents/MacOS/Lilu', 'MaxKernel': '', 'MinKernel': '', 'PlistPath': 'Contents/Info.plist'})
for e in ka:
    if e.get('BundlePath') == 'Lilu.kext': e['Enabled'] = True
plistlib.dump(c, open(p, 'wb'))
PY
fi
if [ $POWER = yes ]; then
  # entry right after Lilu, pinned to Darwin 24.6.0, as in the HP 14-em0021la EFI the module comes from
  python3 -I - "$W/config.plist" <<'PY'
import plistlib, sys
p = sys.argv[1]; c = plistlib.load(open(p, 'rb'))
ka = c['Kernel']['Add']
ka[:] = [e for e in ka if e.get('BundlePath') != 'MendocinoPowerManagement.kext']
at = next((i + 1 for i, e in enumerate(ka) if e.get('BundlePath') == 'Lilu.kext'), 0)
ka.insert(at, {'Arch': 'x86_64', 'BundlePath': 'MendocinoPowerManagement.kext', 'Comment': 'MendocinoPowerManagement 0.4.2 (CPU idle C1/C2)',
               'Enabled': True, 'ExecutablePath': 'Contents/MacOS/MendocinoPowerManagement', 'MaxKernel': '24.6.0',
               'MinKernel': '24.6.0', 'PlistPath': 'Contents/Info.plist'})
plistlib.dump(c, open(p, 'wb'))
print('   + Kernel/Add: MendocinoPowerManagement.kext after Lilu (MinKernel = MaxKernel = 24.6.0)')
PY
fi
step "Changes to config.plist"
python3 -I "$PY" config "$W/config.plist" --rom "$W/610m-73ff-aug.rom" --gpu-path "$GPU" --dry-run | sed 's/^/  /'

if [ "$MODE" = check ]; then
  printf '\nCheck finished. Nothing was written to the EFI.\nTo install, run the same command adding --apply.\n'
  exit 0
fi

# ---------------------------------------------------------------- apply
step "Installation"
STAMP=$(date +%Y%m%d-%H%M%S)
B=$BACKUPS/$STAMP
echo "   1. back up the whole EFI to $B"
echo "   2. copy RembrandtGfx.kext$( [ $LILU = no ] && printf ', Lilu.kext')$( [ $POWER = yes ] && printf ', MendocinoPowerManagement.kext') to EFI/OC/Kexts"
echo "   3. write config.plist with the changes above"
printf '   Type YES to continue: '; read -r R; [ "$R" = YES ] || stop "cancelled. Nothing was written."
mkdir -p "$B"
ditto "$MP/EFI" "$B/EFI"
printf '%s\n' "${PUUID:-$DEV}" > "$B/efi-disk"
[ -f "$B/EFI/OC/config.plist" ] && cmp -s "$B/EFI/OC/config.plist" "$OC/config.plist" || stop "the backup does not match. Nothing was written."
ok "backup in $B"
if [ $LILU = no ]; then
  curl -fsSL -o "$W/lilu.zip" "$LILU_URL" || stop "could not download Lilu."
  mkdir -p "$W/lilu" && ditto -x -k "$W/lilu.zip" "$W/lilu"
  sudo ditto "$W/lilu/Lilu.kext" "$OC/Kexts/Lilu.kext"
  ok "Lilu 1.7.2 installed"
fi
sudo rm -rf "$OC/Kexts/RembrandtGfx.kext"
sudo ditto "$KEXT" "$OC/Kexts/RembrandtGfx.kext"
ok "RembrandtGfx.kext installed"
if [ $POWER = yes ]; then
  sudo rm -rf "$OC/Kexts/MendocinoPowerManagement.kext"
  sudo ditto "$PMKEXT" "$OC/Kexts/MendocinoPowerManagement.kext"
  ok "MendocinoPowerManagement.kext installed"
fi
python3 -I "$PY" config "$W/config.plist" --rom "$W/610m-73ff-aug.rom" --gpu-path "$GPU" | tail -1 | sed 's/^/   /'
sudo cp "$W/config.plist" "$OC/config.plist"
cmp -s "$W/config.plist" "$OC/config.plist" || stop "the written config.plist does not match. Run: bash $0 --undo"
ok "config.plist written"
cat <<END

Done. Restart the computer.
- After the restart, run:  bash $HERE/check-610m.sh
- If it does not boot: start from the installation USB stick (or another EFI) and run
    bash $0 --undo
  The backup is in $B
END
