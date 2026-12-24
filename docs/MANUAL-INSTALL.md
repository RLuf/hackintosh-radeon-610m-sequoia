<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# Installing the Radeon 610M driver by hand, command by command

The same installation as the [installation guide](INSTALL.md), written as the exact commands to type in **Terminal**, one at a time, with what each one answers. Steps 1 to 4 show the commands and the answers of the installation on the reference machine, a Lenovo IdeaPad 1 `82X5` (Ryzen 5 7520U) with macOS Sequoia 15.8.5 (24H350) and driver v0044, on December 23, 2026.

Replace three things with yours wherever they appear:

| In this guide | Yours |
|---|---|
| `Radeon610M-<version>` | the folder unzipped from the [latest release](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/releases/latest), e.g. `Radeon610M-v0054` |
| `disk0s1` | the EFI partition found in [Step 2](#step-2--find-the-efi-partition) |
| `/Volumes/USBSTICK` | a USB stick or partition formatted as FAT32 or exFAT, used in [Step 5](#step-5--second-copy-of-the-efi-outside-the-macos-disk) |

---

## Step 1 — Open Terminal as your own user

Open **Terminal** (Spotlight: `Cmd+Space`, type `Terminal`). Check who you are:

```bash
whoami
```

It must print your user name. If it prints `root` (the prompt ends with `#`), leave the root shell:

```bash
exit
```

The installer saves the EFI backup in the home folder of the user who runs it (`~/Radeon610M-backup`) and asks for the administrator password itself when it needs it. Do not start it with `sudo`.

## Step 2 — Find the EFI partition

```bash
diskutil list internal
```

In the disk that holds macOS, look for the line whose `TYPE` is `EFI`. Its `IDENTIFIER`, at the end of the line, is what the next steps use. The lines look like this:

```text
/dev/disk0 (internal, physical):
   #:                       TYPE NAME                    SIZE       IDENTIFIER
   0:      GUID_partition_scheme                        *500.1 GB   disk0
   1:                        EFI NO NAME                 1.1 GB     disk0s1
```

Here it is `disk0s1`, the one used on the reference machine.

## Step 3 — Rehearsal (writes nothing)

```bash
bash ~/Downloads/Radeon610M-<version>/installer/install-610m.sh --efi disk0s1
```

The installer detects the GPU, builds the video BIOS, mounts the EFI partition (it asks for your password) and lists every change it would make to `config.plist`. It ends with:

```text
Check finished. Nothing was written to the EFI.
To install, run the same command adding --apply.
```

If it stops at `VFCT table: NOT published by macOS`, get the table as described in [Hackintosh troubleshooting](TROUBLESHOOTING.md#vfct-table-not-published-by-macos-in-the-driver-installer) and repeat this step adding `--vfct ~/Downloads/VFCT.bin`. For any other stop, see [Common problems](INSTALL.md#common-problems).

## Step 4 — Install

The same command, with `--apply` at the end (keep `--vfct ~/Downloads/VFCT.bin` if Step 3 needed it):

```bash
bash ~/Downloads/Radeon610M-<version>/installer/install-610m.sh --efi disk0s1 --apply
```

It repeats the rehearsal, then asks:

```text
== Installation
   1. back up the whole EFI to /Users/you/Radeon610M-backup/20261223-163631
   2. copy RembrandtGfx.kext to EFI/OC/Kexts
   3. write config.plist with the changes above
   Type YES to continue:
```

Type `YES` (capital letters) and press Enter. The answer on the reference machine:

```text
   ok  backup in /Users/you/Radeon610M-backup/20261223-163631
   ok  RembrandtGfx.kext installed
   ok  config.plist written

Done. Restart the computer.
```

Write down the backup folder name (`20261223-163631` above): it is the EFI from before the driver. **Do not restart yet.**

## Step 5 — Second copy of the EFI, outside the macOS disk

The backup of Step 4 is inside macOS. If macOS does not start, it is out of reach. Copy it to a USB stick or partition formatted as **FAT32 or exFAT**, which Linux and Windows can also read:

```bash
ditto ~/Radeon610M-backup /Volumes/USBSTICK/Radeon610M-backup
```

Check the copy:

```bash
diff -r -x '._*' ~/Radeon610M-backup /Volumes/USBSTICK/Radeon610M-backup
```

No output, or only lines with names that start with `._`, means the copy is equal. Any other line: repeat the `ditto`.

## Step 6 — Restart

```bash
sudo shutdown -r now
```

## Step 7 — Check

Back in macOS, in Terminal:

```bash
bash ~/Downloads/Radeon610M-<version>/installer/check-610m.sh
```

Every line with `ok` means macOS is using the GPU.

---

## The way back

**With the rescue USB stick** (the stick macOS was installed from, or any other EFI that boots macOS): boot from it and run

```bash
bash ~/Downloads/Radeon610M-<version>/installer/install-610m.sh --undo
```

It puts back the `EFI/OC` of the newest backup, after you type `YES`.

**Through Linux**, on the same computer (installed beside macOS, or a live USB such as Ubuntu), with the second copy of Step 5. Find the two partitions:

```bash
lsblk -o NAME,SIZE,FSTYPE,LABEL
```

The EFI partition is the `vfat` one at the start of the macOS disk (`nvme0n1p1` on the reference machine). The other is the partition or USB stick that received the copy. Then, replacing the two device names and the backup folder name with yours:

```bash
sudo mkdir -p /mnt/efi /mnt/copy
sudo mount /dev/nvme0n1p1 /mnt/efi
sudo mount /dev/sdb1 /mnt/copy
sudo mv /mnt/efi/EFI/OC /mnt/efi/EFI/OC-610m
sudo cp -r /mnt/copy/Radeon610M-backup/20261223-163631/EFI/OC /mnt/efi/EFI/
sync
sudo umount /mnt/efi /mnt/copy
```

The fourth line keeps the `EFI/OC` with the driver under the name `OC-610m`; the fifth puts back the one from before the driver. Restart: OpenCore starts with the `EFI/OC` from before the installation.

---

Radeon 610M macOS port by **Roger Luft** ([@RLuf](https://github.com/RLuf)) · [GPL-2.0](../LICENSE) · credits and origins in [CREDITS.md](../CREDITS.md) · source: <https://github.com/RLuf/hackintosh-radeon-610m-sequoia>
