<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# Installing the Radeon 610M driver

This guide adds the driver (`RembrandtGfx.kext`) to a macOS Sequoia that **already boots through OpenCore** and adds graphics acceleration to it. An installer does the technical work: it detects the GPU, builds the video BIOS in the format Apple's driver expects, copies the kext and edits `config.plist`. Before writing anything, it backs up the EFI.

No macOS on the computer yet? Install it first with [fzmacinstall](https://github.com/RLuf/fzmacinstall), which prepares a disk with Apple's recovery and an OpenCore EFI generated for your hardware.

> [!WARNING]
> This is an experimental kernel-level GPU driver. Do **Step 1** (rescue USB stick) before installing. Without it, a failed boot leaves you with no easy way back.

---

## Before you start

| Requirement | How to check |
|---|---|
| Laptop with an **AMD Radeon 610M** (`1002:1506`: Ryzen 5 7520U, Ryzen 3 7320U and other Mendocino chips) | `System Information` > `Graphics/Displays` shows `Device ID: 0x1506` |
| **macOS Sequoia 15.8.1 or 15.8.5** (it has also run on 15.8.3 and 15.8.4) installed and booting through **OpenCore** | `sw_vers -productVersion` prints the version |
| **Lilu** in the EFI (if missing, the installer adds the official Lilu 1.7.2) | `EFI/OC/Kexts/Lilu.kext` |
| Apple's command line tools (for `python3`) | Nothing to do: if they are missing, the installer asks macOS for them, Apple's window opens, you click **Install** and accept the license, and the installer waits and continues by itself |
| Internet access (to download the driver, unless you have the release `.zip`) | — |

**Reference machine:** Lenovo IdeaPad 1 `82X5` (Ryzen 5 7520U), BIOS set to 2048 MB of video memory. Tell us how it went on your machine in an [issue](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/issues).

**Do not use together:** WhateverGreen and NootedRed. The installer disables both in `config.plist`, because they compete with this driver for the GPU.

---

## Step 1 — Rescue USB stick

Keep the USB stick you installed macOS with: it has an EFI that boots the system **without** this driver. If you no longer have it, copy your current EFI to a USB stick formatted as FAT32 (GUID scheme), into an `EFI` folder at its root.

Test it first: restart, pick the USB stick in the BIOS boot menu (on the Lenovo, usually `F12`) and check that macOS boots from it.

## Step 2 — Download

If the [latest release](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/releases/latest) has a `Radeon610M-<version>.zip` file, download it: it carries the driver, the installer and this guide (go into the `installer` folder inside it). If not, on the repository page click **Code** > **Download ZIP** and unzip it.

Open **Terminal** and go to the installer folder, for example:

```bash
cd ~/Downloads/hackintosh-radeon-610m-sequoia-main/installer
```

With `Radeon610M-<version>.zip`, the installer uses the driver that comes with it. With the code ZIP, it downloads the driver from the latest release and checks it against the release's `SHA256SUMS`.

## Step 3 — Check (writes nothing)

```bash
bash install-610m.sh
```

The installer shows, in this order:

1. the macOS version and build;
2. the **graphics cards** it found, each one marked supported or not, and whether this macOS build is on record for the 610M (the list is `installer/gpus.json`);
3. the **GPU path** (on the Lenovo 82X5: `PciRoot(0x1)/Pci(0x8,0x1)/Pci(0x0,0x0)`);
4. the **VFCT table** (the video BIOS stored by the motherboard firmware); when macOS does not publish it, the copy the installer found and the maker's name written in it;
5. the generated ROM (46,592 bytes on the Lenovo 82X5);
6. the downloaded and verified driver;
7. the EFI partition OpenCore booted from (it asks for your password to mount it); when OpenCore does not say which one, the EFI partition of this Mac that holds `EFI/OC/config.plist`;
8. the exact list of changes to `config.plist`.

If any item fails, it stops and says why. A computer with no Radeon 610M (`1002:1506`) is refused here, before anything is written. See [Common problems](#common-problems).

Prefer to follow every command with its expected answer, including the search for the EFI partition, a second copy of the EFI and the way back through Linux? See [Installing the driver by hand](MANUAL-INSTALL.md).

## Step 4 — Install

```bash
bash install-610m.sh --apply
```

This one command does the whole installation. It repeats the check, shows what it will do and continues only if you type `YES`. Then it:

1. copies the **whole EFI** to `~/Radeon610M-backup/<date-time>/`;
2. copies `EFI/OC` again to `EFI/OC-backup-610m`, inside the EFI partition, when there is room (this copy can be put back from any system);
3. copies `RembrandtGfx.kext` (and `Lilu.kext`, if it was missing) to `EFI/OC/Kexts`;
4. writes `config.plist` with:
   - `RembrandtGfx.kext` in `Kernel > Add`, right after Lilu;
   - in the GPU's `DeviceProperties`: `device-id` `FF730000`, `ATY,bin_image` (the generated ROM), `CFG_NO_BOOT_PWDN`, `CFG_USE_AGDC` and `model`;
   - the boot-args `rmbstage=3 -rmbfbstubs -rmbirqauto -rmbgopfb -rmbpcalloc7e -rmbagdc -rmbgopflip -rmbgoplinear` (the ones you already had, like `-v`, stay);
5. keeps in `~/Radeon610M-backup/` the VFCT table it used and, in `~/Radeon610M-backup/tool/`, a copy of the installer, so the check and the way back do not depend on the folder you ran it from;
6. leaves the check ready to run by itself at the first login after the restart;
7. asks `Restart now?`: `YES` restarts the Mac, Enter leaves it for later.

Run from a root shell (`sudo -s`), the backups and the check go to the home folder of the person logged in at the Mac, not to root's.

## Step 5 — Restart and check

Restart (or answer `YES` to the question above) and log in. About a minute later a report opens on the screen saying whether the driver came up; it is saved as `~/Radeon610M-backup/after-restart-<date-time>.txt`. The check runs once. To run it again at any time:

```bash
bash ~/Radeon610M-backup/tool/install-610m.sh --check
```

These are the same checks as `bash check-610m.sh`. `--apply --no-auto-check` installs without leaving the check to run by itself. If every check passes, macOS is using the GPU. To exercise Metal, use an app like Geekbench (Metal GPU test) or pick the animated *Sequoia* wallpaper in `System Settings` > `Wallpaper`.

## If it does not boot

1. Boot from the **rescue USB stick** (Step 1).
2. In Terminal, in the installer folder (on the macOS where you installed, a copy is in `~/Radeon610M-backup/tool/`):

   ```bash
   bash install-610m.sh --undo
   ```

   It restores `EFI/OC` as it was before the driver (asks for `YES`). On a macOS that has no `~/Radeon610M-backup/`, it uses the copy `EFI/OC-backup-610m` from the EFI partition.

   From Linux, Windows or the UEFI shell there is no script to run: in the EFI partition, rename `EFI/OC` to `EFI/OC-with-610m` and `EFI/OC-backup-610m` to `EFI/OC`.
3. Restart normally. Open an [issue](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/issues) with the laptop model, the Step 3 output and, if it exists, the file `/private/var/log/rmb-msgbuf.log`.

---

## Common problems

Trouble installing macOS itself, such as `PKDownloadError error 8` or a long freeze on the installer's first boot? See [Hackintosh troubleshooting](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/blob/main/docs/TROUBLESHOOTING.md).

**"VFCT table: NOT published by macOS"**
The installer then looks for a copy of the table by itself, in this order: `~/Radeon610M-backup/VFCT.bin` (kept by an earlier installation), a file `VFCT*.bin` or `VFCT*.aml` next to the installer, in `Downloads` or on the Desktop, the tables OpenCore dumps to the EFI partition (`SysReport/ACPI/VFCT*.aml`), `EFI/OC` and the root of the EFI partition, and the root of every mounted disk. It uses the first file that holds the video BIOS of the `1002:1506` and shows which one, with the maker's name written in the table.

When it finds none, get the table once, on this same computer, from Linux booted from a USB stick (any live USB, such as Ubuntu):

```bash
sudo cat /sys/firmware/acpi/tables/VFCT > VFCT.bin
```

Put `VFCT.bin` in the `Downloads` folder of macOS, or leave the USB stick that has it plugged in, and run the same command again. `--vfct FILE` names a file anywhere else. The table has to come from the same computer: another model carries another video BIOS. Details in [Hackintosh troubleshooting](TROUBLESHOOTING.md#vfct-table-not-published-by-macos-in-the-driver-installer).

**"could not build the GPU path"**
Use acidanthera's [gfxutil](https://github.com/acidanthera/gfxutil/releases): run `./gfxutil` and look for the line with `1002:1506`. The text after `=` is the path. Then run `bash install-610m.sh --gpu-path 'PciRoot(0x1)/Pci(0x8,0x1)/Pci(0x0,0x0)'`, using yours.

**Video memory other than 2048 MB**
The installer uses 2048 MB, the Lenovo 82X5 BIOS value. If your BIOS reserves another size (option *UMA Frame Buffer Size*, or `sudo dmesg | grep -i "VRAM:"` on Linux), pass it, e.g. `--vram-mb 1024`.

**CPU power module (optional, `--power`)**
`bash install-610m.sh --power --apply` also installs `MendocinoPowerManagement.kext`, which lets the processor rest (C1, and C2 with the boot-arg `-rmbpmidle-c2`) when idle. It only runs on the Ryzen 5 7520U (family 23, model 160) and on macOS 15.6 to 15.8; on any other processor the installer stops before writing. `--undo` takes it out together with the rest.

**"more than one EFI partition has OpenCore"**
OpenCore names the partition it started from only when its configuration exposes the `boot-path` variable. Without it the installer opens every EFI partition of the Mac and takes the one that holds `EFI/OC/config.plist`; with more than one, the one on the disk macOS runs from. When that does not settle it, it lists them and stops: run the command again with the right one, e.g. `--efi disk0s1`.

**macOS is not 15.8.1**
The driver adapts Apple binaries measured on 15.8.1 (24H32). On the same Lenovo 82X5 it runs Metal and the GPU-composited desktop on 15.8.5 (24H350), and it has run on 15.8.3 (24H241) and 15.8.4 (24H326). On another version it may not boot. The installer warns but lets you continue; the way back is the same as [If it does not boot](#if-it-does-not-boot).

**`check-610m.sh` says "macOS does not report Metal support" and the desktop is accelerated**
This is the check of releases up to `v0044`, not the driver. It looked for the line `Metal Support:` in `system_profiler`, and macOS 15.8.5 writes `Metal: Supported`. The text of that line changes between macOS versions. From `v0045` on, the check reads the name of the Metal driver the accelerator declares in its own registry entry, which does not go through the text of `system_profiler`, and fails when `system_profiler` reports Metal as not supported:

```bash
ioreg -r -c IOAccelerator -d 1 -w0 | grep '"MetalPluginName" = '
```

With the driver up it shows `"MetalPluginName" = "AMDRadeonX6000MTLDriver"`, the Metal driver the accelerator declares.

---

## Optional features

Three features of the driver are off by default. Each one is turned on by adding one word to `boot-args` in `EFI/OC/config.plist` (`NVRAM` > `Add` > `7C436110-AB2A-4BBB-A880-FE41995C9F82`) and turned off by taking it out and restarting. None of them is needed for Metal, OpenGL or the GPU-composited desktop.

| Boot-arg | Since | What it does | In the driver log |
|---|---|---|---|
| `-rmbvcn` | `v0053` | Hardware video (VCN): the kext serves the VCN 3.1.1 firmware, sets the MMHUB table for this chip and powers the VCN and JPEG blocks up through the SMU. From `v0058` the H.264 and HEVC codecs are published by themselves, after the checks below. | lines starting with `vcn:` |
| `-rmbvblsync` | `v0054` | The display tick follows the vertical blank of the panel instead of a timer. Measured on the Lenovo 82X5 (macOS 15.8.5): 60.00 ticks per second, against 61.75 with the timer on a 60.00 Hz panel. | `gopfb: tick follows OTG0 V_BLANK_START (-rmbvblsync)` |
| `-rmbsensors` | `v0056` | Every 2 s, read-only, the kext reads the die temperature and the GFX and fabric clocks and publishes them as the `RMBSensors` dictionary of the accelerator. Read with `ioreg -rc AMDRadeonX6000_AMDNavi23GraphicsAccelerator -k RMBSensors`. Measured on the Lenovo 82X5 (macOS 15.8.5): 53.75 C at rest to 98.0 C under the test run, GFX clock 400 to 1900 MHz, fabric clock 1200 MHz. From `v0059` the raw `THM_TCON_CUR_TMP` is a 64-bit number. | `RMBSensors` on `AMDRadeonX6000_AMDNavi23GraphicsAccelerator` |

`docs/porte-610m/setup/test-vcn.sh` and `test-vblsync.sh` in the repository add the boot-arg after copying the whole `EFI` folder twice, and put the copy back with `--undo`.

### Hardware video from `v0055`

`v0053` leaves the codec properties of the accelerator in place from the start of the boot. From `v0055`, with `-rmbvcn` they stay hidden at boot and the kext publishes them on request, with the machine running:

```bash
sudo nvram rmb-vcn=1      # publish the H.264 and HEVC codecs (read every second)
sudo nvram -d rmb-vcn     # hide them again
```

The kext publishes them only while every step of the bring-up has answered: firmware served, 214 MMHUB registers moved, `PowerUpVcn` and `PowerUpJpeg` answered 1 by the SMU, and the MMHUB acknowledging a flush within 100 ms (`vcn: self-test:` in the log). A firmware-loaded wait that returns an error hides them until the next boot. A `rmb-vcn` that is already in NVRAM when the boot starts is ignored in that boot; the boot-arg `-rmbvcnshow` asks for the codecs from the boot-args instead.

From `v0058`, `-rmbvcn` alone is enough: the kext publishes the codecs by itself 20 s after the accelerator is up, after the same checks. `-rmbvcn -rmbvcnask` keeps the request above, and `sudo nvram rmb-vcn-off=1` hides the codecs in both ways until `sudo nvram -d rmb-vcn-off`. Measured on the same machine with the kext of the series `0001` to `0058` and `-rmbvcn` in the boot-args: the eight properties published 21 s after the accelerator with no NVRAM step, Hackintosh Video Tools 20 of 20 (H.264 decode 627.1 frames per second, HEVC decode 553.0, H.264 encode 190.7, HEVC encode 127.0).

Measured on the Lenovo 82X5 (Ryzen 5 7520U, macOS 15.8.5) on 2026-12-24 with Hackintosh Video Tools, hardware against software: H.264 decode 626.9 frames per second against 164.9, HEVC decode 548.0 against 422.6, H.264 encode 187.8 against 48.2, HEVC encode 156.4 against 1.6. 150 frames of an H.264 stream and 150 of an HEVC stream decoded by hardware and by software came out equal, difference 0 in every frame.

`docs/porte-610m/setup/test-vcn.sh` runs this in stages (`kext`, `arm`, `show`, `hide`, `status`, `keep`, `--undo`): `arm` turns `-rmbvcn` on for one boot with a guard that writes the previous `config.plist` back as its first act and restarts the machine when the boot is not confirmed in 3 minutes.

If the screen stays still after a boot with `-rmbvcn`, take `-rmbvcn` out of `config.plist` from another system (the rescue USB stick of Step 1 or Linux) and restart.

### OpenGL from `v0057`

`-rmbpcalloc7e`, already in the installer's boot-args, also reaches the OpenGL driver (`AMDRadeonX6000GLDriver`) from `v0057`: each OpenGL context gets `GE_PC_ALLOC` `0x7e` in place of `0x3ff`. Log line when the first OpenGL program loads the driver: `umd: InitGfxHwRegs (OpenGL driver: GE_PC_ALLOC 0x3ff -> 0x7e ...)`. Measured on the Lenovo 82X5 (macOS 15.8.5) with SuperTuxKart 1.5 on OpenGL 4.1: four 60 s profile runs at 115.7 to 118.2 frames per second with no `GPU hang occurred`. `-rmbnoglpcalloc` keeps Apple's value in the OpenGL driver.

## What works

Measured on the Lenovo IdeaPad 1 82X5 (details in the [README](../README.md) and [CHANGELOG](../CHANGELOG.md)):

- **Metal 3D** and **OpenGL** acceleration, GPU compute;
- internal panel composited by the GPU (WindowServer from ~49% to ~3% CPU);
- dynamic GPU clock, up to 1900 MHz under load;
- H.264 and HEVC hardware video with `-rmbvcn`: Hackintosh Video Tools 20 of 20;
- die temperature and GPU clocks in the I/O Registry with `-rmbsensors`;
- display tick at 60.00 per second with `-rmbvblsync`.

## Uninstall

`bash install-610m.sh --undo` restores the `EFI/OC` from before the installation. Backups stay in `~/Radeon610M-backup/` and in `EFI/OC-backup-610m`; delete them when you no longer need them.

---

Radeon 610M macOS port by **Roger Luft** ([@RLuf](https://github.com/RLuf)) · [GPL-2.0](../LICENSE) · credits and origins in [CREDITS.md](../CREDITS.md) · source: <https://github.com/RLuf/hackintosh-radeon-610m-sequoia>
