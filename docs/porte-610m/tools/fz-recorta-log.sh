#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Cuts the LAST boot out of the cumulative RembrandtGfx log, stores it in ~/fzdrv with the stage, patch
# and kext sha in the name, and shows the lines that decide stage 3. Read-only on the system.
# Usage: bash fz-recorta-log.sh [log file, default /private/var/log/rmb-msgbuf.log]
# Depends on: grep, tail, cut, awk, shasum (all from macOS). Runs on bash 3.2.
set -euo pipefail

SRC=${1:-/private/var/log/rmb-msgbuf.log}
FZ="$HOME/fzdrv"
[ -r "$SRC" ] || { echo "cannot read $SRC" >&2; exit 1; }

# The log is cumulative. A new boot starts where the kernel clock goes backwards (the stamp
# "[  ss.ffffff]:" drops by more than 20 s). Do not use "Boot args:": that line repeats in the middle of the boot
# and used to cut off the start of stage 3 (seen in the boot of 24/11 18:26).
INICIO=$(LC_ALL=C /usr/bin/awk '
  match($0, /^\[ *[0-9]+\.[0-9]+\]:/) {
    t = substr($0, 2, RLENGTH - 3) + 0
    if (visto && t + 20 < anterior) inicio = NR
    anterior = t; visto = 1
  }
  END { print (inicio ? inicio : 1) }' "$SRC" || true)
INICIO=${INICIO:-1}

TMP=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/fzrecorta.XXXXXX")
trap 'rm -rf -- "$TMP"' EXIT
/usr/bin/tail -n "+$INICIO" -- "$SRC" > "$TMP/boot.log"

ESTAGIO=$(/usr/bin/grep -a -o -E 'rmbstage=[0-9]+' "$TMP/boot.log" | /usr/bin/head -1 | /usr/bin/cut -d= -f2 || true)
PATCH=$(/usr/bin/grep -a -o -E 'kext patch [0-9]+' "$TMP/boot.log" | /usr/bin/head -1 | /usr/bin/awk '{print $3}' || true)
# The sha from ~/fzdrv/out only applies to the boot if the log carries the "kext patch" line (patch 0016
# onwards). Without it, the kext that ran is older and cannot be identified: do not put a misleading sha.
SHA=""
[ -n "$PATCH" ] && SHA=$(/usr/bin/cut -c1-8 "$FZ/out/RembrandtGfx.sha256" 2>/dev/null || true)
DATA=$(/bin/date +%Y%m%d-%H%M%S)
DEST="$FZ/rmb-boot-$DATA-estagio${ESTAGIO:-x}-patch${PATCH:-sem}-kext${SHA:-x}.log"

# Writes to a temporary file and moves it, so that a half-written cut is never left behind.
cp -- "$TMP/boot.log" "$DEST.tmp"
mv -- "$DEST.tmp" "$DEST"
chmod 600 "$DEST"

echo "cut: $DEST"
echo "boot lines: $(/usr/bin/wc -l < "$DEST" | /usr/bin/tr -d ' ') (from line $INICIO of $SRC)"
echo "sha256 of the built kext: $(cat "$FZ/out/RembrandtGfx.sha256" 2>/dev/null || echo unknown)"
echo
echo "== deciding lines"
/usr/bin/grep -a -E 'RembrandtGfx: (stage 3: (kext patch|[0-9] of|preflight passed|ttl_hw_init BLOCKED)|s3 |psp: |gc: 610M|golden: after gc_golden|gc_check_ucode_loaded: (exit|late wait|autoload complete|Mendocino)|psp-km: |fw: SETUP_TMR|<< ttl_hw_init|<< psp_hw_init|<< ttl_initialize|failed to route)' "$DEST" \
  | /usr/bin/sed -E 's/^.*RembrandtGfx: //' | /usr/bin/cut -c1-420 || true

# At which PSP command the chip stops being free: first psp-km line with CP_STAT other than 0.
echo
echo "== first PSP command with the command processor busy"
/usr/bin/grep -a -o -E 'psp-km: .*CP_STAT=[0-9a-f]+ GRBM=[0-9a-f]+' "$DEST" \
  | /usr/bin/awk '!/CP_STAT=0 / { print "  " $0; achou = 1; exit } END { if (!achou) print "  none: CP_STAT=0 on every command" }' || true
MAPA="$FZ/mapa-codigos-hwlibs-15.8.1.md"

# Translation through the code map: each long wait (callback +X) and each GC/GVM event index
# becomes the name of Apple's function. Without the map, this part is skipped with a notice.
traduz() {  # traduz FIXED-TEXT [maximum lines]
  /usr/bin/grep -a -F -- "$1" "$MAPA" | /usr/bin/head -"${2:-2}" | /usr/bin/cut -c1-210 | /usr/bin/sed 's/^/      map: /' || true
}
echo
echo "== long waits, with the function name (from the map)"
if [ -r "$MAPA" ]; then
  /usr/bin/grep -a -o -E 's3 wait: callback \+[0-9a-f]+ caller \+[0-9a-f]+ timeout [0-9]+ ms took [0-9]+ ms ret [0-9a-f]+' "$DEST" \
    | /usr/bin/awk '!visto[$0]++' | while IFS= read -r linha; do
        echo "  $linha"
        cb=$(echo "$linha" | /usr/bin/awk '{print $4}' | /usr/bin/tr -d '+')
        traduz "| +0x$cb |" 2
      done || true
  echo
  echo "== recorded event indices (from the map)"
  /usr/bin/grep -a -o -E 's3 (gc|gvm) amdlog: index 0x[0-9a-f]+' "$DEST" | /usr/bin/awk '!visto[$0]++' | while IFS= read -r linha; do
        echo "  $linha"
        ip=$(echo "$linha" | /usr/bin/awk '{print $2}'); idx=$(echo "$linha" | /usr/bin/awk '{print $5}')
        # the same numbering exists in more than one table: show only the lines with a function of the right family
        /usr/bin/grep -a -F -- "| $idx | 0x" "$MAPA" | /usr/bin/grep -a -F -- "\`_${ip}_" | /usr/bin/head -2 | /usr/bin/cut -c1-210 | /usr/bin/sed 's/^/      map: /' || true
      done || true
else
  echo "  (map not found at $MAPA; run without translation)"
fi

echo
echo "== all messages from Apple's driver in this boot (distinct, without time or pointer)"
/usr/bin/grep -a -o -E '(AMD Error|AMD TTL [A-Z]+|AMD TTL COS: ASSERT [A-Z]+):.*' "$DEST" \
  | /usr/bin/sed -E 's/<ptr>//g; s/\{?[0-9]{9,}:/T:/g; s/[[:space:]]+$//' | /usr/bin/cut -c1-170 \
  | /usr/bin/sort | /usr/bin/uniq -c | /usr/bin/sort -rn | /usr/bin/head -60 || true

echo
echo "== errors from Apple's driver in this boot"
# The prefix varies ("AMD Error:" or "AMD TTL AMDLOG:"), so it matches starting at "[n:n:n]".
/usr/bin/grep -a -o -E '(\[[0-9]+:[0-9]+:[0-9]+\] (Error [A-Za-z_]+: event_id=0x[0-9a-f]+ event_info:type=[0-9]+ hw_id=[0-9]+ event_specific_tag=0x[0-9a-f]+|TTL Event[^}]{0,150})|ASSERT REASON: +.*|RSMU Timeout Events Recorded: [0-9]+|SlaveError=0x[0-9a-f]+|RESTORE MISMATCH.*|panic\(.*)' "$DEST" \
  | /usr/bin/cut -c1-200 | /usr/bin/awk '!visto[$0]++' > "$TMP/erros.txt" || true
cat "$TMP/erros.txt"

if [ -r "$MAPA" ]; then
  echo
  echo "== what each code means (from the map)"
  /usr/bin/grep -a -o -E 'event_id=0x[0-9a-f]+' "$TMP/erros.txt" | /usr/bin/cut -d= -f2 | /usr/bin/awk '!visto[$0]++' | while IFS= read -r id; do
    echo "  $id"
    traduz "| $id |" 3
    traduz "| **$id** |" 3
  done || true
fi
