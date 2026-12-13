#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Builds the RembrandtGfx ported to the Radeon 610M on macOS itself, with Apple's command line
# tools (clang and ld). Does not need the Ubuntu environment of the Deepin install.
# Usage: bash build-mac.sh PATCHES_DIR
# Output: ~/fzdrv/out/RembrandtGfx.kext and ~/fzdrv/out/RembrandtGfx.sha256
# The kext comes out of the tree with all the patches. The stage is chosen at boot with rmbstage=1, 2 or 3.
set -eu
P=$(cd "$1" && pwd)
W=~/fzdrv/src
mkdir -p "$W" ~/fzdrv/out
cd "$W"
[ -d rembrandt ] || git clone -q https://github.com/caoshiyuan0211-blip/winmax2-2022-6800u-hackintosh rembrandt
[ -d MacKernelSDK ] || git clone -q https://github.com/acidanthera/MacKernelSDK MacKernelSDK
[ -d Lilu-1.7.2 ] || git clone -q --depth 1 --branch 1.7.2 https://github.com/acidanthera/Lilu Lilu-1.7.2
(cd MacKernelSDK && git checkout -q 3f75008)
rm -rf mendocino
git clone -q rembrandt mendocino
cd mendocino
git checkout -q -B porte 87a01b5
ln -s "$W/MacKernelSDK" src/MacKernelSDK
ln -s "$W/Lilu-1.7.2" src/Lilu-1.7.2
for p in "$P"/[0-9][0-9][0-9][0-9]-*.patch; do
  git -c user.name="Roger Luft" -c user.email=74881309+RLuf@users.noreply.github.com am -q "$p"
done
echo "== tree"; git log --oneline | head -5
# AMD firmware: it does not come in the repository. Downloads from linux-firmware only the files the set asks for.
mkdir -p "$W/fw-host"
for b in $(python3 scripts/fw-extract.py --set mendocino --list); do
  [ -s "$W/fw-host/$b" ] || curl -fsSL -o "$W/fw-host/$b" \
    "https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/amdgpu/$b"
done
echo "== firmware"; ls "$W/fw-host" | tr '\n' ' '; echo
make -C src/RembrandtGfx clean >/dev/null 2>&1 || true
if ! make -C src/RembrandtGfx LD=ld FWSRC="$W/fw-host" > "$W/build.log" 2>&1; then
  echo "BUILD FAILED"; tail -30 "$W/build.log"; exit 1
fi
file src/RembrandtGfx/RembrandtGfx | cut -c1-100
rm -rf ~/fzdrv/out/RembrandtGfx.kext
cp -R src/RembrandtGfx/RembrandtGfx.kext ~/fzdrv/out/
shasum -a 256 ~/fzdrv/out/RembrandtGfx.kext/Contents/MacOS/RembrandtGfx | cut -c1-64 | tee ~/fzdrv/out/RembrandtGfx.sha256
echo "== done: ~/fzdrv/out/RembrandtGfx.kext"
