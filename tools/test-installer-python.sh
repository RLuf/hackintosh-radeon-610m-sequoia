#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
#
# Tests the python3 step of installer/install-610m.sh (Apple's command line tools) with stand-ins
# for uname, sw_vers, xcode-select and the /usr/bin/python3 stub. Runs on Linux or macOS and
# touches nothing outside a temporary folder.
#   bash tools/test-installer-python.sh
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
REAL=$(command -v python3) || { echo "this test needs a python3 to stand in for the installed one"; exit 2; }
mkdir -p "$T/bin" "$T/clt/usr/bin" "$T/home" "$T/installer"
# the installer under test, with the stub path pointed at the stand-in
sed "s|= /usr/bin/python3 |= $T/bin/python3 |" "$ROOT/installer/install-610m.sh" > "$T/installer/install-610m.sh"
cp "$ROOT/installer/radeon610m.py" "$T/installer/"
cat > "$T/bin/uname" <<X
#!/bin/sh
[ "\$1" = -s ] && echo Darwin || /usr/bin/uname "\$@"
X
printf '#!/bin/sh\necho 15.8.5\n' > "$T/bin/sw_vers"
# stub: like macOS's, it is not python until the tools are installed; every call while missing is recorded
cat > "$T/bin/python3" <<X
#!/bin/sh
[ -e "$T/installed" ] && [ ! -e "$T/broken" ] && exec "$REAL" "\$@"
echo called >> "$T/stub-calls"; exit 1
X
cat > "$T/bin/xcode-select" <<X
#!/bin/sh
echo "\$*" >> "$T/xcode-select-calls"
case "\$1" in
  -p) [ -e "$T/installed" ] && echo "$T/clt" || { echo "xcode-select: error: unable to get active developer directory" >&2; exit 2; } ;;
  --install)
    if [ -e "$T/installed" ]; then echo 'xcode-select: note: Command line tools are already installed. Use "Software Update" in System Settings' >&2; exit 1; fi
    case "\$(cat "$T/mode")" in
      window) echo "xcode-select: note: install requested for command line developer tools" >&2
              ( sleep 7; touch "$T/installed" ) >/dev/null 2>&1 & ;;
      never)  echo "xcode-select: note: install requested for command line developer tools" >&2 ;;
      noui)   echo "xcode-select: error: no developer tools were found, and no install could be requested (perhaps no UI is present), please install manually from 'developer.apple.com'." >&2; exit 1 ;;
    esac ;;
esac
X
chmod +x "$T/bin/"*; ln -s "$T/bin/python3" "$T/clt/usr/bin/python3"

PASS=0; FAIL=0
check() { if eval "$2"; then PASS=$((PASS + 1)); echo "   ok    $1"; else FAIL=$((FAIL + 1)); echo "   FAIL  $1"; fi; }
run() { # run MODE STATE [args]: STATE is installed, missing or broken
  local mode=$1 state=$2; shift 2
  rm -f "$T/installed" "$T/broken" "$T/stub-calls" "$T/xcode-select-calls"; echo "$mode" > "$T/mode"
  case $state in installed) touch "$T/installed" ;; broken) touch "$T/installed" "$T/broken" ;; esac
  OUT=$(HOME="$T/home" PATH="$T/bin:$PATH" CLT_WAIT_SECONDS=${LIMIT:-60} bash "$T/installer/install-610m.sh" "$@" 2>&1); RC=$?
}
has() { printf "%s" "$OUT" | grep -q -- "$1"; }

echo "== tools already installed"
run window installed
check "no installation is requested" '! grep -q -- --install "$T/xcode-select-calls" 2>/dev/null'
check "goes on to the machine step" 'has "== Machine"'

echo "== tools missing, the user installs them in Apple's window"
run window missing
check "asks macOS for the tools once" '[ "$(grep -c -- --install "$T/xcode-select-calls")" = 1 ]'
check "tells the user about Apple's window" 'has "click Install and accept the license"'
check "the stub is never called while the tools are missing" '[ ! -e "$T/stub-calls" ]'
check "continues by itself once python3 is there" 'has "ok  python3 .* ready" && has "== Machine"'

echo "== tools missing, no window available (SSH)"
run noui missing
check "stops and says to use the Mac's own screen" '[ $RC = 1 ] && has "STOPPED: Apple.s installer needs a window"'
check "does not reach the machine step" '! has "== Machine"'

echo "== tools installed but python3 does not run"
run window broken
check "stops with what to look at" '[ $RC = 1 ] && has "python3 does not run"'

echo "== the installer window is never answered"
LIMIT=10 run never missing
check "stops after the limit and says to run again" '[ $RC = 1 ] && has "run this script again"'

echo "== --undo without python3"
run window missing --undo
check "does not ask for the tools" '! grep -q -- --install "$T/xcode-select-calls" 2>/dev/null'
check "goes on to look for the backup, without python3" 'has "looking at the EFI partitions of this Mac"'

echo; echo "$PASS passed, $FAIL failed"; [ $FAIL -eq 0 ]
