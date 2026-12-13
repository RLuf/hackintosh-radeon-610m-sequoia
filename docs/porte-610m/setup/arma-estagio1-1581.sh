#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Arms the stage 1 test in the experiment (EFI/OCX) with the 5-patch kext that is on CATREC
# and starts, in the background, the installation of Apple's command line tools.
# The sudo password comes in through the FZPW variable. No password in this file.
# Usage: FZPW=... bash arma-estagio1-1581.sh
set -u
: "${FZPW:?set FZPW to the sudo password}"
EFIUUID=A664EFC6-4915-4FD7-9704-3FE79ADAED97
ESPERA=4599e05abc50e423263eba3c040578f06bdad858f1e6dd8f22a6ec242462f2b4
APPLE=7C436110-AB2A-4BBB-A880-FE41995C9F82
echo "$FZPW" | sudo -S diskutil mount "$EFIUUID" 2>&1 | tail -1
E=/Volumes/EFI/EFI
ls "$E" 2>&1 | tr '\n' ' '; echo
K=$E/OCX/Kexts/RembrandtGfx.kext
N=/Volumes/CATREC/fzmac/porte-610m/kext-5patches/RembrandtGfx.kext
if [ -d "$K" ] && [ -d "$N" ]; then
  echo "before: $(shasum -a 256 "$K/Contents/MacOS/RembrandtGfx" | cut -c1-64)"
  B="$HOME/fzdrv/ocx-kext-antes-$(date +%Y%m%d-%H%M)"
  mkdir -p "$HOME/fzdrv"
  cp -R "$K" "$B" && echo "copy in $B"
  sudo rm -rf "$K" && sudo cp -R "$N" "$E/OCX/Kexts/" && sudo find "$K" -name "._*" -delete
  echo "after:  $(shasum -a 256 "$K/Contents/MacOS/RembrandtGfx" | cut -c1-64)"
  echo "expect: $ESPERA"
else
  echo "MISSING: OCX=$([ -d "$K" ] && echo ok || echo no) CATREC=$([ -d "$N" ] && echo ok || echo no)"
fi
echo "boot-args OCX: $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$APPLE:boot-args" "$E/OCX/config.plist" 2>&1)"
echo "boot-args OC:  $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$APPLE:boot-args" "$E/OC/config.plist" 2>&1)"
ls "$E/OC/Tools" 2>&1 | tr '\n' ' '; echo
sudo diskutil unmount /Volumes/EFI 2>&1 | tail -1
cat > "$HOME/fzdrv/instala-clt-1581.sh" <<'X'
#!/bin/bash
touch /tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
L=$(softwareupdate -l 2>&1 | grep -E "Label: Command Line Tools" | sed 's/^.*Label: //' | sort -V | tail -1)
echo "label: $L"
[ -n "$L" ] && echo "$FZPW" | sudo -S softwareupdate -i "$L" --verbose 2>&1 | tail -20
rm -f /tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
xcode-select -p 2>&1
echo "FIM-CLT $(date)"
X
FZPW="$FZPW" nohup bash "$HOME/fzdrv/instala-clt-1581.sh" > "$HOME/fzdrv/instala-clt.log" 2>&1 &
echo "CLT in the background, log in ~/fzdrv/instala-clt.log"
