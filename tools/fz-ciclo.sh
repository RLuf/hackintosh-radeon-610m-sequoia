#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# One hands-free cycle of the 610M video experiment:
#   checks the EFI -> arms ONE boot through EFI/OCX -> reboots -> the capture service stores the log and returns to the normal boot.
# Writes nothing to EFI/OC or EFI/OCX. The experiment boot is valid for one boot only.
# Usage: FZPW=<sudo password> bash fz-ciclo.sh [seconds to wait, default 180] [--reiniciar|--sem-reiniciar] [--sem-captura]
set -u
: "${FZPW:?set FZPW to the sudo password}"
FZ=/Users/rluft/fzdrv
A=$FZ/auto
ESPERA=${1:-180}
REINICIAR=1; [ "${2:-}" = "--sem-reiniciar" ] && REINICIAR=0
OCG=4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102
EFIUUID=A664EFC6-4915-4FD7-9704-3FE79ADAED97
s() { echo "$FZPW" | sudo -S "$@" 2>&1 | sed 's/^Password://'; }
desarma() { s nvram -d "$OCG:OCBtNext" >/dev/null; rm -f "$A/captura.armada" "$A/retomar.armada"; }

echo "== 1. EFI check"
s diskutil mount "$EFIUUID" | tail -1
MP=$(diskutil info "$EFIUUID" | sed -n 's/^ *Mount Point: *//p')
[ "$MP" = /Volumes/EFI ] || { echo "ABORTED: EFI $EFIUUID mounted at '$MP', not at /Volumes/EFI (another EFI with the same name?)"; [ -n "$MP" ] && s diskutil unmount "$EFIUUID" | tail -1; exit 1; }
python3 -I - /Volumes/EFI/EFI "$A" <<'PY'
import hashlib, plistlib, sys, os
efi, a = sys.argv[1], sys.argv[2]
ok = True
def falha(m):
    global ok; ok = False; print('  FAIL:', m)
def sha(p): return hashlib.sha256(open(p, 'rb').read()).hexdigest()
esperado = {
    'FZAUTO/OpenShell.efi': '6ea28271b19d610e77fe9f7717479a4daff1d26ffdd33cfbc8995a3a9c3bca58',
    'FZAUTO/OpenControl.efi': 'eef3c7a091fd1f635e6c736835ea97f87ec51470815f1842f188af3ecc3d45d7',
    'FZAUTO/startup.nsh': hashlib.sha256(open(os.path.join(a, 'fzauto-startup.nsh'), 'rb').read().replace(b'\r\n', b'\n').replace(b'\n', b'\r\n')).hexdigest(),
}
for rel, h in esperado.items():
    p = os.path.join(efi, rel)
    if not os.path.isfile(p): falha(rel + ' missing')
    elif sha(p) != h: falha(rel + ' has a different hash')
    else: print('  ok', rel)
GPU = 'PciRoot(0x1)/Pci(0x8,0x1)/Pci(0x0,0x0)'
def le(nome):
    c = plistlib.load(open(os.path.join(efi, nome, 'config.plist'), 'rb'))
    args = c['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82'].get('boot-args', '').split()
    gpu = c['DeviceProperties']['Add'].get(GPU, {})
    kexts = [e['BundlePath'] for e in c['Kernel']['Add'] if e.get('Enabled')]
    return args, gpu, kexts
def limpa(nome):
    args, gpu, kexts = le(nome)
    if any('rmb' in x for x in args): falha('EFI/' + nome + ' has an rmb argument: ' + ' '.join(args))
    if 'device-id' in gpu or 'ATY,bin_image' in gpu: falha('EFI/' + nome + ' has a fake identity on the GPU')
    if 'RembrandtGfx.kext' in kexts: falha('EFI/' + nome + ' has RembrandtGfx')
    if ok: print('  ok EFI/' + nome + ' clean')
def comdriver(nome):
    args, gpu, kexts = le(nome)
    est = [x for x in args if x.startswith('rmbstage')]
    print('  EFI/' + nome + ':', ' '.join(est) or 'no rmbstage', '| device-id', gpu.get('device-id', b'').hex() or 'absent', '| ROM', len(gpu.get('ATY,bin_image', b'')), 'bytes')
    if '-rmbnoprobe' in args: falha('EFI/' + nome + ' has -rmbnoprobe')
    if 'RembrandtGfx.kext' not in kexts: falha('EFI/' + nome + ' without RembrandtGfx')
    tem_id = 'device-id' in gpu
    if tem_id and est not in (['rmbstage=2'], ['rmbstage=3']): falha('fake identity without exactly rmbstage=2 or 3')
    if not tem_id and est not in ([], ['rmbstage=1']): falha('rmbstage above 1 without a fake identity')
# Since 26/11 23:53 (request of Roger Luft) the driver is the default boot: EFI/OC has the driver and the old
# normal boot is in EFI/OC-NORMAL. In this mode OC goes through the OCX guards and OC-NORMAL has to be clean.
if os.path.isdir(os.path.join(efi, 'OC-NORMAL')):
    print('  permanent driver mode (EFI/OC-NORMAL exists)')
    comdriver('OC'); limpa('OC-NORMAL')
else:
    limpa('OC')
comdriver('OCX')
sys.exit(0 if ok else 1)
PY
RC=$?
s diskutil unmount /Volumes/EFI | tail -1
[ $RC -eq 0 ] || { echo "ABORTED: the EFI is not in the expected state. Nothing was armed."; exit 1; }

echo "== 2. services"
CAPTURA=0
if [ -f /Library/LaunchDaemons/com.fz.expcaptura.plist ] && [ -x /usr/local/fz/fz-exp-captura.sh ]; then
  cmp -s "$A/fz-exp-captura.sh" /usr/local/fz/fz-exp-captura.sh || { echo "ABORTED: the installed capture script differs from the one in $A."; exit 1; }
  CAPTURA=1; echo "  ok capture installed: the experiment stores the log and returns to the normal boot by itself"
else
  echo "  WARNING: capture service NOT installed (only Roger Luft installs it). The experiment boot will stay on, with no screen,"
  echo "         until someone reboots over SSH (ssh rluft@<ip> and sudo shutdown -r now) or with the power button."
  [ "${3:-}" = "--sem-captura" ] || { echo "ABORTED: to go ahead anyway, pass --sem-captura as the third argument."; exit 1; }
fi

echo "== 3. single-use boot option"
ESPERADO=$(python3 -I - <<'PY'
import struct
def ucs2(s): return s.encode('utf-16le') + b'\x00\x00'
hd = bytes.fromhex('04012A00' '01000000' '0008000000000000' '0060090000000000' 'C6EF64A61549D74F97043FE79ADAED97' '0202')
p = ucs2('\\EFI\\FZAUTO\\OpenShell.efi')
dp = hd + bytes([4, 4]) + struct.pack('<H', 4 + len(p)) + p + bytes.fromhex('7FFF0400')
print((struct.pack('<IH', 1, len(dp)) + ucs2('fzauto experimento de video') + dp).hex())
PY
)
ENC=$(echo "$ESPERADO" | sed 's/../%&/g')
[ $CAPTURA -eq 1 ] && echo "$ESPERA" > "$A/captura.armada"
[ -f "$HOME/Library/LaunchAgents/com.fz.retomar.plist" ] && : > "$A/retomar.armada"
s nvram "$OCG:OCBt0F2B=$ENC"
s nvram "$OCG:OCBtNext=%2b%0f"

echo "== 4. reading back what was written"
LIDO_OPT=$(nvram "$OCG:OCBt0F2B" 2>/dev/null | cut -f2-)
LIDO_NEXT=$(nvram "$OCG:OCBtNext" 2>/dev/null | cut -f2-)
python3 -I - "$ESPERADO" "$LIDO_OPT" "$LIDO_NEXT" <<'PY'
import sys
def dec(s):
    out = bytearray(); i = 0
    while i < len(s):
        if s[i] == '%': out.append(int(s[i+1:i+3], 16)); i += 3
        else: out.append(ord(s[i])); i += 1
    return bytes(out)
a = dec(sys.argv[2]) == bytes.fromhex(sys.argv[1])
b = dec(sys.argv[3]) == b'\x2b\x0f'
print('  OCBt0F2B matches:', a, '| OCBtNext = 0F2B:', b)
sys.exit(0 if a and b else 1)
PY
if [ $? -ne 0 ]; then desarma; echo "ABORTED: what was read back does not match what was written. Disarmed."; exit 1; fi

if [ $REINICIAR -eq 0 ]; then echo "Armed, without rebooting. To disarm: sudo nvram -d $OCG:OCBtNext"; exit 0; fi
echo "== 5. rebooting in 10 seconds. Expected sequence: OpenCore menu (10 s) -> fzauto shell -> reboot -> EFI/OCX menu (10 s) -> seq1581 in the experiment -> capture -> reboot -> normal boot."
sleep 10
s shutdown -r now
