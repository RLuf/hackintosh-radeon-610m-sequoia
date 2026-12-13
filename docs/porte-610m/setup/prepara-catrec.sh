#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Rebuilds the video driver with all the patches and leaves on CATREC what the new system needs:
# kext, patches, tools and the MediaTek USB Wi-Fi package (MT7601U, 148f:7601).
# CATREC is the FAT partition of the SSD, visible in both systems (15.8.3 and 15.8.1).
# Usage: bash setup/prepara-catrec.sh   (from inside the folder that has patches, setup and tools-fzmacinstall)
set -euo pipefail
P=$(cd "$(dirname "$0")/.." && pwd)
C=/Volumes/CATREC/fzmac
[ -d "$C" ] || { echo "CATREC is not mounted"; exit 1; }
bash "$P/setup/build-mac.sh" "$P/patches" 2>&1 | tail -8
D=$C/porte-610m
rm -rf "$D/kext-5patches" "$D/patches" "$D/setup" "$D/tools-fzmacinstall"
mkdir -p "$D/kext-5patches"
cp -R ~/fzdrv/out/RembrandtGfx.kext ~/fzdrv/out/RembrandtGfx.sha256 "$D/kext-5patches/"
cp -R "$P/patches" "$P/setup" "$P/tools-fzmacinstall" "$D/"
mkdir -p "$C/wifi"
cd "$C/wifi"
api=https://api.github.com/repos/chris1111/D-LinkUtility-Package/releases/tags/V11
for u in $(curl -fsSL "$api" | awk -F'"' '/browser_download_url/{print $4}'); do
  echo "downloading $u"
  curl -fsSLO "$u"
done
ls -la "$C/wifi" "$D/kext-5patches"
df -h /Volumes/CATREC | tail -1
