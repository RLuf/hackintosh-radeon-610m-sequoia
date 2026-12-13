#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
# Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
# The sgdisk 1.0.9 of Deepin 25 fails with libpopt 1.19: it loses the disk name and aborts with
# "Unable to open device '' for writing". This shortcut uses the sgdisk 1.0.10 of the Ubuntu environment
# in /mnt/dados/fzwork/build-root (apt-get install gdisk inside it).
# Installation: copy to /mnt/dados/fzwork/bin/sgdisk, chmod +x, and put that folder at the front of PATH.
R=/mnt/dados/fzwork/build-root
for m in proc sys dev; do mountpoint -q $R/$m || mount --bind /$m $R/$m; done
exec chroot $R /usr/sbin/sgdisk "$@"
