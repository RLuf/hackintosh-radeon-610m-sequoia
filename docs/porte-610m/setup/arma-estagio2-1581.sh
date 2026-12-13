#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Arms stage 2 in the experiment (EFI/OCX): fake identity 73ff, augmented video BIOS and rmbstage=2.
# The three things go in together: fake identity with rmbstage=1 is the worst combination (M2-NOTAS, section 7).
# Keeps a copy of the experiment's config.plist first. The normal EFI/OC is not touched.
# Usage: FZPW=... bash arma-estagio2-1581.sh          arms stage 2
#        FZPW=... bash arma-estagio2-1581.sh voltar   puts back the saved config.plist (stage 1)
set -u
: "${FZPW:?set FZPW to the sudo password}"
EFIUUID=A664EFC6-4915-4FD7-9704-3FE79ADAED97
ROM=/Volumes/CATREC/fzmac/porte-610m/roms/610m-73ff-aug.rom
ROMSUM=d4080aa35f9fd4dfbc70a5e52d4498f8ff121d5ca8f7fac20d8008137c4fdb5c
GUARDA="$HOME/fzdrv/ocx-config-estagio1.plist"
echo "$FZPW" | sudo -S diskutil mount "$EFIUUID" 2>&1 | tail -1
CFG=/Volumes/EFI/EFI/OCX/config.plist
if [ "${1:-}" = "voltar" ]; then
  [ -f "$GUARDA" ] || { echo "no saved copy in $GUARDA"; sudo diskutil unmount /Volumes/EFI | tail -1; exit 1; }
  sudo cp "$GUARDA" "$CFG" && echo "stage 1 config.plist put back"
else
  S=$(shasum -a 256 "$ROM" 2>/dev/null | cut -c1-64)
  if [ "$S" != "$ROMSUM" ]; then
    echo "video BIOS does not match: $S"; sudo diskutil unmount /Volumes/EFI | tail -1; exit 1
  fi
  [ -f "$GUARDA" ] || cp "$CFG" "$GUARDA"
  cp "$CFG" "$HOME/fzdrv/ocx-config-antes-$(date +%Y%m%d-%H%M).plist"
  cp "$CFG" /tmp/ocx-config.plist
  python3 - "$ROM" <<'PY'
import plistlib, sys
p = '/tmp/ocx-config.plist'
c = plistlib.load(open(p, 'rb'))
d = c['DeviceProperties']['Add'].setdefault('PciRoot(0x1)/Pci(0x8,0x1)/Pci(0x0,0x0)', {})
d['device-id'] = bytes.fromhex('FF730000')
d['ATY,bin_image'] = open(sys.argv[1], 'rb').read()
d['CFG_NO_BOOT_PWDN'] = bytes.fromhex('0100000000000000')
d['CFG_USE_AGDC'] = bytes(8)
d['model'] = 'AMD Radeon RX 6600'
nv = c['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82']
args = [a for a in nv['boot-args'].split() if not a.startswith('rmbstage=')]
args.append('rmbstage=2')
nv['boot-args'] = ' '.join(args)
plistlib.dump(c, open(p, 'wb'))
PY
  plutil -lint /tmp/ocx-config.plist && sudo cp /tmp/ocx-config.plist "$CFG"
fi
python3 - "$CFG" <<'PY'
import plistlib, sys
c = plistlib.load(open(sys.argv[1], 'rb'))
d = c['DeviceProperties']['Add'].get('PciRoot(0x1)/Pci(0x8,0x1)/Pci(0x0,0x0)', {})
print('device-id:', d.get('device-id', b'').hex() or 'absent', '| video BIOS:', len(d.get('ATY,bin_image', b'')), 'bytes | model:', d.get('model', 'absent'))
print('boot-args:', c['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82']['boot-args'])
k = [e['BundlePath'] for e in c['Kernel']['Add'] if e.get('Enabled')]
print('kexts:', ' '.join(k))
PY
echo "experiment kext: $(shasum -a 256 /Volumes/EFI/EFI/OCX/Kexts/RembrandtGfx.kext/Contents/MacOS/RembrandtGfx | cut -c1-64)"
sudo diskutil unmount /Volumes/EFI 2>&1 | tail -1
