#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# Checks whether the system's AuxiliaryKernelExtensions.kc is intact. Read only on the system file:
# the new copy is generated in /tmp and compared. Short output, to fit in the read through the bridge.
F=/Library/KernelCollections/AuxiliaryKernelExtensions.kc
N=/tmp/aux-novo.kc
echo "== system file"
stat -f '%Sm | %z bytes' "$F"
shasum -a 256 "$F" | cut -c1-64
echo "== can the system read the collection?"
kmutil inspect -A "$F" 2>&1 | grep -i -E 'highpoint|error|invalid|fail' | head -6 | cut -c1-170
echo "== new collection generated from /Library/Extensions"
rm -f "$N"
kmutil create -n aux -a x86_64 -A "$N" -r /Library/Extensions \
  -B /System/Library/KernelCollections/BootKernelExtensions.kc \
  -S /System/Library/KernelCollections/SystemKernelExtensions.kc 2>&1 | tail -3 | cut -c1-200
if [ -f "$N" ]; then
  stat -f '%z bytes' "$N"
  shasum -a 256 "$N" | cut -c1-64
  cmp -l "$F" "$N" 2>/dev/null | wc -l | awk '{print "differing bytes: " $1}'
  cmp -l "$F" "$N" 2>/dev/null | head -1 | awk '{printf "first difference at position %d\n", $1}'
  cmp -l "$F" "$N" 2>/dev/null | tail -1 | awk '{printf "last difference at position %d\n", $1}'
fi
echo "== is this collection loaded now?"
kmutil showloaded 2>/dev/null | grep -i -c highpoint
echo "== what the system logged about it"
log show --last 16h --style compact --predicate 'process == "kernelmanagerd"' 2>/dev/null | grep -i -E 'aux' | tail -4 | cut -c1-190
