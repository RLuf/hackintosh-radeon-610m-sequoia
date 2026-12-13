#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Compiles each RembrandtGfx object with the exact flags of src/RembrandtGfx/Makefile (KFLAGS/CXXFLAGS),
# without linking (linking requires the ld64 from cctools-port). Reads the object list from the OBJS line of the Makefile.
# fw.o is left out: fw.s embeds the firmware pieces from fw/, which are not part of the repository.
#
# Usage: m1_compile_check.sh REPO_ROOT OUT_DIR ["extra flags only for ipdisc.cpp"]
# Dependencies (variables): SDK=.../MacKernelSDK  LILU=.../Lilu-1.7.2/Lilu
set -u
if [ $# -lt 2 ]; then
  sed -n '5,11p' "$0"
  exit 2
fi
SRC="$1/src/RembrandtGfx"
OUT="$2"
EXTRA="${3:-}"
SDK="${SDK:?set SDK=path/to/MacKernelSDK}"
LILU="${LILU:?set LILU=path/to/Lilu-1.7.2/Lilu}"
KFLAGS="-target x86_64-apple-macos10.15 -mkernel -nostdinc -fno-builtin -fno-common -mno-red-zone -O2 -fno-asynchronous-unwind-tables -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT -I$SDK/Headers -I$LILU"
CXXFLAGS="$KFLAGS -std=c++17 -fapple-kext -nostdlib -fno-rtti -fno-exceptions -fno-use-cxa-atexit -mllvm -disable-atexit-based-global-dtor-lowering -DPRODUCT_NAME=RembrandtGfx -DMODULE_VERSION=0.1.0 -Wno-deprecated-declarations"
mkdir -p "$OUT"
rm -f "$OUT"/*.o "$OUT"/*.err
rc=0
objs=$(sed -n 's/^OBJS *:= *//p' "$SRC/Makefile")
for o in $objs; do
  b=${o%.o}
  # shellcheck disable=SC2086  # the flags need to be split into words
  case $b in
    plugin_start) clang++ $CXXFLAGS -c "$LILU/Library/plugin_start.cpp" -o "$OUT/$o" 2>"$OUT/$b.err" ;;
    info)         clang $KFLAGS -c "$SRC/info.c" -o "$OUT/$o" 2>"$OUT/$b.err" ;;
    fw)           echo "SKIPPED fw.o (fw.s needs the firmwares split into fw/)"; continue ;;
    ipdisc)       clang++ $CXXFLAGS $EXTRA -c "$SRC/$b.cpp" -o "$OUT/$o" 2>"$OUT/$b.err" ;;
    *)            clang++ $CXXFLAGS -c "$SRC/$b.cpp" -o "$OUT/$o" 2>"$OUT/$b.err" ;;
  esac
  r=$?
  [ $r -ne 0 ] && rc=1
  printf '%-16s exit %d  warnings %s  errors %s\n' "$o" $r "$(grep -c 'warning:' "$OUT/$b.err")" "$(grep -c 'error:' "$OUT/$b.err")"
done
exit $rc
