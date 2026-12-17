<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# installer/ — installer of the Radeon 610M driver

Runs on the user's macOS Sequoia, booted through OpenCore. The step-by-step guide is [`../docs/INSTALL.md`](../docs/INSTALL.md). The release package `Radeon610M-<version>.zip` carries this folder next to the built kext.

| File | What it does |
|---|---|
| `install-610m.sh` | With no options it only checks: detects the GPU, its path, the video BIOS and the OpenCore EFI, assembles everything in a temporary folder and shows what would change. `--apply` backs up `EFI/OC` to `~/Radeon610M-backup/` and installs, after you type `YES`. `--undo` restores `EFI/OC` from the newest backup. |
| `check-610m.sh` | After the restart, checks whether the driver came up. Read-only. |
| `radeon610m.py` | The tools the installer calls: `detect` (finds the GPU and its OpenCore path and saves the ACPI `VFCT` table), `rom` (builds the video BIOS the driver needs from the `VFCT`) and `config` (edits the OpenCore `config.plist`; `--dry-run` only shows). Python 3 standard library only. |

## How to use

```bash
bash install-610m.sh            # check only, writes nothing
bash install-610m.sh --apply    # install, with backup
bash check-610m.sh              # after the restart
bash install-610m.sh --undo     # restore the previous EFI
```

Options of `install-610m.sh`, for when automatic detection is not enough:

| Option | Meaning |
|---|---|
| `--kext FILE` | `RembrandtGfx.kext` or the release `.zip`. Default: the kext next to the script; otherwise it downloads the latest release and verifies `SHA256SUMS`. |
| `--vfct FILE` | Copy of the ACPI `VFCT` table (from `/sys/firmware/acpi/tables/VFCT` on a Linux booted from a USB stick), if macOS does not publish it. |
| `--gpu-path PATH` | GPU path in OpenCore, e.g. `'PciRoot(0x1)/Pci(0x8,0x1)/Pci(0x0,0x0)'`. |
| `--vram-mb N` | Video memory reserved by the BIOS (UMA), in MB. Default `2048`. |
| `--efi DISK` | EFI partition to use, e.g. `disk0s1`. Default: the one OpenCore booted from. |
| `--power` | Also installs `MendocinoPowerManagement.kext` (CPU idle C1/C2 for the Ryzen 5 7520U; macOS 15.6 to 15.8). Source in [`../third_party/mendocino/`](../third_party/mendocino/). |

The options `--aplicar` and `--desfazer` of the releases up to `v0041` are still accepted.
