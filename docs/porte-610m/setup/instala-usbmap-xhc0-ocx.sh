#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Takes Roger Luft's USBMap-XHC0.kext to EFI/OCX as well (video experiment boot).
# Roger Luft's script (~/fzdrv/usbmap/instala-usbmap-xhc0.sh) installs the map only in EFI/OC. Without the map,
# the experiment boot is left with the Realtek Bluetooth 0bda:c123 on XHC0 PRT2 and bluetoothd/BlueTool
# restarts in a loop. This script repeats in EFI/OCX the same installation: same kext, same entry in
# Kernel > Add. It does not touch EFI/OC, EFI/BOOT or EFI/FZAUTO, and checks that EFI/OC did not change.
#
# Usage:
#   FZPW=... bash instala-usbmap-xhc0-ocx.sh          installs in EFI/OCX
#   FZPW=... bash instala-usbmap-xhc0-ocx.sh voltar   removes the map from EFI/OCX
# Test without a real EFI: FZ_EFI_TESTE=/dir/EFI FZ_BASE=/dir bash instala-usbmap-xhc0-ocx.sh
set -u
FZ="${FZ_BASE:-$HOME/fzdrv}"
KEXT_SRC="$FZ/usbmap/USBMap-XHC0.kext"
EFIUUID=A664EFC6-4915-4FD7-9704-3FE79ADAED97
NOME=USBMap-XHC0.kext

if [ -n "${FZ_EFI_TESTE:-}" ]; then
  E="$FZ_EFI_TESTE"
  R=""
  monta() { :; }
  desmonta() { :; }
else
  : "${FZPW:?set FZPW to the sudo password}"
  E=/Volumes/EFI/EFI
  R=sudo
  echo "$FZPW" | sudo -S -v 2>/dev/null || { echo "ERROR: sudo refused the password"; exit 1; }
  monta() { sudo diskutil mount "$EFIUUID" | tail -1; }
  desmonta() { sudo diskutil unmount /Volumes/EFI 2>&1 | tail -1; }
fi

lint() {
  python3 -I -c 'import plistlib,sys; plistlib.load(open(sys.argv[1],"rb"))' "$1" 2>/dev/null || return 1
  if command -v plutil >/dev/null 2>&1; then plutil -lint "$1" >/dev/null || return 1; fi
}
falha() { echo "ERROR: $*"; desmonta; exit 1; }

monta
[ -r "$E/OCX/config.plist" ] || falha "could not read $E/OCX/config.plist"
[ -r "$E/OC/config.plist" ] || falha "could not read $E/OC/config.plist"
OCSUM=$(shasum -a 256 "$E/OC/config.plist" | cut -c1-64)
TS=$(date +%Y%m%d-%H%M%S)

if [ "${1:-}" = "voltar" ]; then
  cp "$E/OCX/config.plist" "$FZ/ocx-config-antes-tirar-usbmap-$TS.plist" || falha "config copy"
  TMP=$(mktemp /tmp/ocx-usbmap-XXXXXX)
  cp "$E/OCX/config.plist" "$TMP"
  python3 -I - "$TMP" "$NOME" <<'PY' || falha "config edit"
import plistlib, sys
p, nome = sys.argv[1], sys.argv[2]
c = plistlib.load(open(p, "rb"))
antes = len(c["Kernel"]["Add"])
c["Kernel"]["Add"] = [e for e in c["Kernel"]["Add"] if e.get("BundlePath") != nome]
print("  entries removed:", antes - len(c["Kernel"]["Add"]))
plistlib.dump(c, open(p, "wb"), sort_keys=False)
PY
  lint "$TMP" || falha "generated config invalid"
  $R cp "$TMP" "$E/OCX/config.plist" || falha "config write"
  $R rm -rf "$E/OCX/Kexts/$NOME"
  rm -f "$TMP"
  lint "$E/OCX/config.plist" || falha "config on the EFI invalid"
  desmonta
  echo "OK: EFI/OCX without the USB map. Copy of the previous config: $FZ/ocx-config-antes-tirar-usbmap-$TS.plist"
  exit 0
fi

[ -f "$KEXT_SRC/Contents/Info.plist" ] || falha "$KEXT_SRC/Contents/Info.plist missing"
lint "$KEXT_SRC/Contents/Info.plist" || falha "map Info.plist invalid"

echo "== 1. State of EFI/OC (read only)"
python3 -I - "$E/OC/config.plist" "$E/OCX/config.plist" "$NOME" <<'PY' || falha "reading the configs"
import plistlib, sys
oc, ocx, nome = plistlib.load(open(sys.argv[1], "rb")), plistlib.load(open(sys.argv[2], "rb")), sys.argv[3]
def modelo(c): return c["PlatformInfo"]["Generic"].get("SystemProductName")
def mapa(c): return [bool(e.get("Enabled")) for e in c["Kernel"]["Add"] if e.get("BundlePath") == nome]
print("  model in OC:", modelo(oc), "| in OCX:", modelo(ocx))
print("  map in OC > Kernel > Add:", mapa(oc) or "absent", "| in OCX:", mapa(ocx) or "absent")
assert modelo(oc) == modelo(ocx), "OC and OCX use different models: the map matches by board-id"
PY
[ -d "$E/OC/Kexts/$NOME" ] && echo "  kext in EFI/OC/Kexts: present" || echo "  kext in EFI/OC/Kexts: MISSING"

echo "== 2. Copy of EFI/OCX"
BK="$FZ/ocx-inteira-antes-usbmap-$TS"
cp -R "$E/OCX" "$BK" || falha "copy of EFI/OCX"
diff -rq -x '._*' "$E/OCX" "$BK" >/dev/null || falha "the copy in $BK differs from EFI/OCX. Nothing was changed."
echo "  ok: $BK"

restaura() {
  echo "RESTORING EFI/OCX from $BK"
  $R cp "$BK/config.plist" "$E/OCX/config.plist"
  [ -d "$BK/Kexts/$NOME" ] || $R rm -rf "$E/OCX/Kexts/$NOME"
  falha "$*"
}

echo "== 3. Installing in EFI/OCX"
TMP=$(mktemp /tmp/ocx-usbmap-XXXXXX)
cp "$E/OCX/config.plist" "$TMP" || falha "config copy"
python3 -I - "$TMP" "$NOME" <<'PY' || falha "config edit"
import plistlib, sys
p, nome = sys.argv[1], sys.argv[2]
c = plistlib.load(open(p, "rb"))
kadd = c["Kernel"]["Add"]
entry = {
    "Arch": "Any",
    "BundlePath": nome,
    "Comment": "Desabilita XHC0 PRT2 (BT Realtek 0bda:c123) sem tocar no XHC1/hub USB externo",
    "Enabled": True,
    "ExecutablePath": "",
    "MaxKernel": "",
    "MinKernel": "",
    "PlistPath": "Contents/Info.plist",
}
idx = next((i for i, e in enumerate(kadd) if e.get("BundlePath") == nome), None)
if idx is None:
    kadd.append(entry)
    print("  entry added in Kernel > Add")
else:
    kadd[idx] = entry
    print("  entry updated in Kernel > Add")
plistlib.dump(c, open(p, "wb"), sort_keys=False)
PY
lint "$TMP" || falha "generated config invalid"
$R rm -rf "$E/OCX/Kexts/$NOME"
$R cp -R "$KEXT_SRC" "$E/OCX/Kexts/$NOME" || restaura "kext copy"
$R find "$E/OCX/Kexts/$NOME" -name '._*' -delete
$R cp "$TMP" "$E/OCX/config.plist" || restaura "config write"
rm -f "$TMP"

echo "== 4. Check on the EFI"
lint "$E/OCX/config.plist" || restaura "config on the EFI invalid"
lint "$E/OCX/Kexts/$NOME/Contents/Info.plist" || restaura "map Info.plist on the EFI invalid"
python3 -I - "$BK/config.plist" "$E/OCX/config.plist" "$E/OCX/Kexts/$NOME/Contents/Info.plist" "$NOME" <<'PY' || restaura "check"
import plistlib, sys
antes, depois = plistlib.load(open(sys.argv[1], "rb")), plistlib.load(open(sys.argv[2], "rb"))
kp, nome = plistlib.load(open(sys.argv[3], "rb")), sys.argv[4]
semmapa = lambda c: [e for e in c["Kernel"]["Add"] if e.get("BundlePath") != nome]
assert semmapa(antes) == semmapa(depois), "other Kernel > Add entries changed"
a2, d2 = dict(antes), dict(depois)
ka, kd = dict(a2.pop("Kernel")), dict(d2.pop("Kernel"))
ka.pop("Add"); kd.pop("Add")
assert a2 == d2 and ka == kd, "something outside Kernel > Add changed"
m = [e for e in depois["Kernel"]["Add"] if e.get("BundlePath") == nome]
assert len(m) == 1 and m[0]["Enabled"] is True and m[0]["ExecutablePath"] == "" and m[0]["PlistPath"] == "Contents/Info.plist", m
args = depois["NVRAM"]["Add"]["7C436110-AB2A-4BBB-A880-FE41995C9F82"].get("boot-args", "")
pers = kp["IOKitPersonalities"]
assert list(pers.keys()) == ["iMacPro1,1-XHC0"], list(pers.keys())
p0 = pers["iMacPro1,1-XHC0"]
assert p0["IONameMatch"] == "XHC0" and p0["board-id"] == "Mac-7BA5B2D9E42DDD94"
ports = sorted(p0["IOProviderMergeProperties"]["ports"].keys())
assert ports == ["PRT1", "PRT3"], ports
print("  ok: only the map entry changed | ports:", ports)
print("  EFI/OCX arguments:", args)
print("  EFI/OCX Kernel > Add:", ", ".join(("" if e.get("Enabled") else "(disabled) ") + e.get("BundlePath", "?") for e in depois["Kernel"]["Add"]))
PY
[ "$(shasum -a 256 "$E/OC/config.plist" | cut -c1-64)" = "$OCSUM" ] || restaura "EFI/OC/config.plist changed"
echo "  ok: EFI/OC/config.plist did not change"
desmonta
echo "OK: USB map installed in EFI/OCX. To remove it: FZPW=... bash $0 voltar"
