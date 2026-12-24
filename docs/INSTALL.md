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
| **macOS Sequoia 15.8.1** installed and booting through **OpenCore** | `sw_vers -productVersion` prints `15.8.1` |
| **Lilu** in the EFI (if missing, the installer adds the official Lilu 1.7.2) | `EFI/OC/Kexts/Lilu.kext` |
| Apple's command line tools (for `python3`) | `python3 --version`. If missing: `xcode-select --install` |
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

1. the macOS version;
2. the **GPU path** (on the Lenovo 82X5: `PciRoot(0x1)/Pci(0x8,0x1)/Pci(0x0,0x0)`);
3. the **VFCT table** (the video BIOS stored by the motherboard firmware);
4. the generated ROM (46,592 bytes on the Lenovo 82X5);
5. the downloaded and verified driver;
6. the EFI partition OpenCore booted from (it asks for your password to mount it);
7. the exact list of changes to `config.plist`.

If any item fails, it stops and says why. See [Common problems](#common-problems).

Prefer to follow every command with its expected answer, including the search for the EFI partition, a second copy of the EFI and the way back through Linux? See [Installing the driver by hand](MANUAL-INSTALL.md).

## Step 4 — Install

```bash
bash install-610m.sh --apply
```

It repeats the check, shows what it will do and continues only if you type `YES`. Then it:

1. copies the **whole EFI** to `~/Radeon610M-backup/<date-time>/`;
2. copies `RembrandtGfx.kext` (and `Lilu.kext`, if it was missing) to `EFI/OC/Kexts`;
3. writes `config.plist` with:
   - `RembrandtGfx.kext` in `Kernel > Add`, right after Lilu;
   - in the GPU's `DeviceProperties`: `device-id` `FF730000`, `ATY,bin_image` (the generated ROM), `CFG_NO_BOOT_PWDN`, `CFG_USE_AGDC` and `model`;
   - the boot-args `rmbstage=3 -rmbfbstubs -rmbirqauto -rmbgopfb -rmbpcalloc7e -rmbagdc -rmbgopflip -rmbgoplinear` (the ones you already had, like `-v`, stay).

## Step 5 — Restart and check

Restart and, back in macOS, run in Terminal:

```bash
bash check-610m.sh
```

If every check passes, macOS is using the GPU. To exercise Metal, use an app like Geekbench (Metal GPU test) or pick the animated *Sequoia* wallpaper in `System Settings` > `Wallpaper`.

## If it does not boot

1. Boot from the **rescue USB stick** (Step 1).
2. In Terminal, in the installer folder:

   ```bash
   bash install-610m.sh --undo
   ```

   It restores `EFI/OC` from the newest backup (asks for `YES`).
3. Restart normally. Open an [issue](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/issues) with the laptop model, the Step 3 output and, if it exists, the file `/private/var/log/rmb-msgbuf.log`.

---

## Common problems

Trouble installing macOS itself, such as `PKDownloadError error 8` or a long freeze on the installer's first boot? See [Hackintosh troubleshooting](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/blob/main/docs/TROUBLESHOOTING.md).

**"VFCT table: NOT published by macOS"**
Get the table from Linux booted from a USB stick (any live USB, such as Ubuntu):

```bash
sudo cp /sys/firmware/acpi/tables/VFCT ~/VFCT.bin
```

Copy `VFCT.bin` to macOS and run `bash install-610m.sh --vfct ~/VFCT.bin`. Use the table of the same computer: each machine has its own. Seen on macOS 15.8.5 (24H350); details in [Hackintosh troubleshooting](TROUBLESHOOTING.md#vfct-table-not-published-by-macos-in-the-driver-installer).

**"could not build the GPU path"**
Use acidanthera's [gfxutil](https://github.com/acidanthera/gfxutil/releases): run `./gfxutil` and look for the line with `1002:1506`. The text after `=` is the path. Then run `bash install-610m.sh --gpu-path 'PciRoot(0x1)/Pci(0x8,0x1)/Pci(0x0,0x0)'`, using yours.

**Video memory other than 2048 MB**
The installer uses 2048 MB, the Lenovo 82X5 BIOS value. If your BIOS reserves another size (option *UMA Frame Buffer Size*, or `sudo dmesg | grep -i "VRAM:"` on Linux), pass it, e.g. `--vram-mb 1024`.

**CPU power module (optional, `--power`)**
`bash install-610m.sh --power --apply` also installs `MendocinoPowerManagement.kext`, which lets the processor rest (C1, and C2 with the boot-arg `-rmbpmidle-c2`) when idle. It only runs on the Ryzen 5 7520U (family 23, model 160) and on macOS 15.6 to 15.8; on any other processor the installer stops before writing. `--undo` takes it out together with the rest.

**"could not find the partition OpenCore booted from"**
List partitions with `diskutil list`, find the `EFI` partition of the disk with OpenCore and pass it: `--efi disk0s1`.

**macOS is not 15.8.1**
The driver adapts Apple binaries measured on 15.8.1 (24H32). On the same Lenovo 82X5 it runs Metal and the GPU-composited desktop on 15.8.5 (24H350), and it has run on 15.8.3 (24H241) and 15.8.4 (24H326). On another version it may not boot. The installer warns but lets you continue; the way back is the same as [If it does not boot](#if-it-does-not-boot).

**`check-610m.sh` says "macOS does not report Metal support" and the desktop is accelerated**
This is the check of releases up to `v0044`, not the driver. It looked for the line `Metal Support:` in `system_profiler`, and macOS 15.8.5 writes `Metal: Supported`. The text of that line changes between macOS versions. From `v0045` on, the check reads the name of the Metal driver the accelerator declares in its own registry entry, which does not go through the text of `system_profiler`, and fails when `system_profiler` reports Metal as not supported:

```bash
ioreg -r -c IOAccelerator -d 1 -w0 | grep '"MetalPluginName" = '
```

With the driver up it shows `"MetalPluginName" = "AMDRadeonX6000MTLDriver"`, the Metal driver the accelerator declares.

---

## What works

Measured on the Lenovo IdeaPad 1 82X5 (details in the [README](../README.md) and [CHANGELOG](../CHANGELOG.md)):

- **Metal 3D** and **OpenGL** acceleration, GPU compute;
- internal panel composited by the GPU (WindowServer from ~49% to ~3% CPU);
- dynamic GPU clock, up to 1900 MHz under load.

## Uninstall

`bash install-610m.sh --undo` restores the `EFI/OC` from before the installation. Backups stay in `~/Radeon610M-backup/`; delete them when you no longer need them.

---

Radeon 610M macOS port by **Roger Luft** ([@RLuf](https://github.com/RLuf)) · [GPL-2.0](../LICENSE) · credits and origins in [CREDITS.md](../CREDITS.md) · source: <https://github.com/RLuf/hackintosh-radeon-610m-sequoia>
