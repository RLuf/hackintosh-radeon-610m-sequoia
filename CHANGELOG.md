<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# Changelog

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Demonstrations on the main page (2026-12-24)

- New `docs/media/`: captures of SuperTuxKart 1.5 on Metal (87.8 frames per second at 1024 x 576 on the Lenovo 82X5, macOS 15.8.5) and of Hackintosh Video Tools, and two short videos in English and Portuguese with narration and captions.
- `docs/media/`: two animations of SuperTuxKart 1.5 racing on Metal (lighthouse and snow mountain tracks), cut from screen recordings on the 82X5, shown in the "Demonstrations" section.
- `README.md`: new section "Demonstrations", with the animated preview, the captures, the videos and the presentation of [Hackintosh Video Tools](https://github.com/RLuf/hackintosh-video-tools), the app that tests video acceleration on any hackintosh.
- `docs/media/video-tools-checklist.jpg` and `video-tools-stress.jpg`: replaced by captures made on the 82X5 (Radeon 610M, macOS 15.8.5); the earlier ones came from a virtual machine.

## [v0054] - 2026-12-24

### Display tick on the vertical blank behind the boot-arg `-rmbvblsync` (2026-12-24)

Optional, off by default. Without `-rmbvblsync` in the boot-args the video driver behaves as in `v0053` (kext log label still `0043`). To turn it on, add `-rmbvblsync` to `boot-args` in `EFI/OC/config.plist`; to go back, take it out and restart.

- Patch `0054`, in `src/RembrandtGfx/display.cpp`. Measured on the Lenovo 82X5 with macOS 15.8.5 (24H350): the tick thread that delivers the vertical blank interrupt and polls the flip ran at 61.75 Hz (36000 ticks in 583.0 s on two boots of 2026-12-23), while OTG0 scans the 1366 x 768 panel at 60.00 Hz (pixel clock 76224960 Hz, total 1592 x 798).
- With `-rmbvblsync` the tick sleeps until OTG0 reaches `OTG_V_BLANK_START`, reading the line counter `OTG_STATUS_POSITION` on every turn. With OTG0 off or the counter out of range the turn lasts one frame. No register is written. The log reads `gopfb: tick follows OTG0 V_BLANK_START (-rmbvblsync)` and, at tick 600 and every 36000 ticks, `gopfb: vblsync tick N: A on OTG0 blank, B on the frame period`.
- Measured with `-rmbvblsync` on the Lenovo 82X5 (Ryzen 5 7520U, macOS 15.8.5), kext built from patches `0001` to `0052` plus `0054`, 12 minutes after boot: ticks 600 to 36000 in 589.961 s, 60.00 ticks per second (61.75 before, panel at 60.00 Hz); 35828 ticks on the OTG0 blank and 0 on the fixed period; a 60 s stress run with 0 errors.
- A model of the wait over 600 s of simulated time gives 60.000 ticks per second with every tick on the blank, against 61.5 with the timer.
- New `docs/porte-610m/setup/test-vblsync.sh`: one command that builds the kext, copies the `EFI` folder twice (home folder and `CATREC`), compares the copies, swaps `RembrandtGfx.kext` and adds `-rmbvblsync` to the boot-args, leaving every other key of `config.plist` as it is; `--check` reads the tick rate of the current boot from the driver log (61.79 ticks per second on the log of 2026-12-23); `--undo` restores the copy.

### Documentation for v0052 to v0054 (2026-12-24)

- `docs/INSTALL.md`: new section "Optional features", with the boot-args `-rmbvcn` and `-rmbvblsync`, what each does, its log line and the way back.
- `docs/TROUBLESHOOTING.md` and the README table: the OpenCore menu that waits for a key with `Misc` > `Boot` > `Timeout` at `0`, and a game on OpenGL that freezes the screen while its Metal renderer runs (SuperTuxKart), both seen on the Lenovo 82X5.
- `README.md`: release numbering from `v0052` and the two optional boot-args.

### Release workflow: runner and commit chosen at dispatch (2026-12-24)

- `.github/workflows/release.yml` takes two more inputs: `runner` (`macos-15`, arm64, or `macos-15-intel`, x64) and `ref`, the commit to build and tag. The release of a version can be built from its own commit on the runner type that has capacity.

## [v0053] - 2026-12-24

### Hardware video (VCN) behind the boot-arg `-rmbvcn` (2026-12-24)

Optional, off by default. Without `-rmbvcn` in the boot-args the video driver behaves as in `v0052` (kext log label still `0043`). To turn it on, add `-rmbvcn` to `boot-args` in `EFI/OC/config.plist`; to go back, including after a boot that stops on a still screen, take `-rmbvcn` out of `config.plist` (from another system or the OpenCore picker tools) and restart.

- Patch `0053`, new file `src/RembrandtGfx/vcn.cpp`. Measured on the Lenovo 82X5 with macOS 15.8.5 (24H350): VideoToolbox lists no hardware codec (`-12908` on H.264 and HEVC encode, `-12906` on H.264 decode), the boot log carries `Firmware ativvaxy_vcn3_1.dat not found in directory`, and IP discovery reports VCN 3.1.1 and MMHUB 2.4.0.
- With `-rmbvcn` the kext answers that firmware request with the Yellow Carp VCN image (`yellow_carp_vcn.bin`, the file Linux loads for VCN 3.1.1), moves the 214 registers of the accelerator's MMHUB table from the MMHUB 2.0 layout to the MMHUB 2.3 layout at base `0x1A000`, sends `PowerUpVcn` and `PowerUpJpeg` to the SMU in `smu_hw_init`, and leaves the `IOGVA*` properties in place. Its log lines start with `vcn:`.
- `scripts/fw-extract.py` (inside the patch) adds the `vcn` slot, so `docs/porte-610m/setup/build-mac.sh` downloads `yellow_carp_vcn.bin` with the rest of the firmware set. The kext grows by the size of that image, 574800 bytes.
- New `docs/porte-610m/setup/test-vcn.sh`: one command that builds the kext, copies the `EFI` folder twice (home folder and `CATREC`), compares the copies, swaps `RembrandtGfx.kext` and adds `-rmbvcn` to the boot-args, leaving every other key of `config.plist` as it is; `--undo` restores the copy.
- The comparison of the EFI copy in `test-vcn.sh`, `instala-usbmap-xhc0-ocx.sh` and `docs/MANUAL-INSTALL.md` leaves out the `._*` files: macOS keeps file attributes in them on the FAT EFI partition, and on an APFS copy they are attributes, so `diff -r` reported a difference between equal copies.

## [v0052] - 2026-12-24

The release number is now the number of the last patch in the series. `v0052` follows `v0045`; patches `0046` to `0051` were already in `v0045`.

### RembrandtGfx: pipeBankXor 0 applied at rmbstage=3 (2026-12-19, issue #8, patch 0052)

- `docs/porte-610m/patches/0052-*.patch`, `umdRoute()`: the `HwlComputePipeBankXor` -> 0 patch, on by default in upstream RembrandtGfx with `-rmbnoxor0` as opt-out, runs at `rmbstage=3`. Patches `0001` and `0002` had left it out in every probe stage (1, 2 and 3), so the log said `pipeBankXor 0 off` and textures outside the display (swizzle modes 22 and 27) came out block-scrambled in Finder folders, icons, Dock menus, emoji and Chrome. Stages 1 and 2 still leave it out; `-rmbnoxor0` still turns it off. Kext log label stays `0043`.
- Thanks to @curlee22 for finding and measuring it on the Ryzen 3 7320U (macOS 15.8.4).

### MendocinoPowerManagement: CPPC bounds read from each CPU (2026-12-19, issue #6)

- `Sources/MendocinoCppcEpp.cpp`: `--cppc-profile` and `--cppc-epp` compare the CPPC request with the lowest and highest performance this CPU reports in `CPPC_CAP1`, the same bounds `--cppc-initialize` writes. The fixed `0x0010A6` (16..166, Ryzen 5 7520U) refused every thread of the Ryzen 3 7320U, whose lowest is 17, with `request-changed-externally`.
- `Shared/CppcAutomaticPolicy.h`: the automatic policy checks that `CPPC_CAP1` is ordered (lowest <= nonlinear <= nominal <= highest) and that an enabled request carries those same bounds, in place of the 7520U values `0xa66a2a10` and `0x10a6`.
- Thanks to @curlee22 for the report and the analysis on the Ryzen 3 7320U.

### VFCT table in the troubleshooting guide and installation by hand (2026-12-23)

The video driver is unchanged.

- `docs/TROUBLESHOOTING.md` and the README table: `VFCT table: NOT published by macOS` in the driver installer, seen on macOS 15.8.5 (24H350) with v0044 on the Lenovo 82X5. The table is copied from Linux on the same computer and passed with `--vfct`; each computer needs its own.
- New `docs/MANUAL-INSTALL.md`: the installation command by command, as run on the reference machine: `diskutil list internal` to find the EFI partition, rehearsal, `--apply`, second copy of the EFI on a FAT32/exFAT volume, restart, `check-610m.sh`, and the way back through the rescue USB stick or Linux.

### Installer: the whole installation in one command (2026-12-23)

- `installer/install-610m.sh --apply` runs the installation from start to end: after the `YES` it backs up, installs, leaves the check to run by itself at the first login after the restart and asks `Restart now?` (`YES` restarts through System Events, or `shutdown -r` when that is refused).
- New `installer/after-restart.sh`, called by the LaunchAgent `io.github.rluf.radeon610m.check`: at the first login after a restart it runs `check-610m.sh`, saves the report as `~/Radeon610M-backup/after-restart-<date-time>.txt`, opens it on the screen, records the result and removes the LaunchAgent. A login with no restart leaves it for the next start. `--no-auto-check` installs without it; a check by hand after the restart and `--undo` cancel it.
- `--apply` keeps a copy of the installer in `~/Radeon610M-backup/tool/`: the check and `--undo` run from there when the folder it was run from is gone.
- EFI partition: when OpenCore does not expose the `boot-path` variable, the installer opens the EFI partitions of the Mac and takes the one with `EFI/OC/config.plist`; with more than one, the one on the disk macOS runs from, otherwise it lists them and stops. Partitions it opened are closed at the end.
- `VFCT` table: when macOS does not publish it, the installer looks for `VFCT*.bin` / `VFCT*.aml` in `~/Radeon610M-backup`, next to the script, in `Downloads`, on the Desktop, on the EFI partition (`SysReport/ACPI`, `EFI/OC`, root) and at the root of the mounted disks, takes the first that holds the video BIOS of the `1002:1506` and shows it with the maker's name from the table (`radeon610m.py vfct-info`). The table used by `--apply` is kept as `~/Radeon610M-backup/VFCT.bin`.
- Run as root, the backups, the record and the LaunchAgent go to the home folder of the person logged in (`SUDO_USER`, else the owner of `/dev/console`) and are handed to that person.
- Two `--apply` in the same second no longer share a backup folder.
- `tools/test-installer-flow.sh`: 71 checks, with stand-ins for `diskutil list`, `id`, `dscl`, `osascript`, `shutdown` and `open`.
- `docs/INSTALL.md`, `installer/README.md`, `tools/README.md` and `AGENTS.md` describe it.

### Release workflow: notes from the CHANGELOG (2026-12-23)

- `.github/workflows/release.yml` builds the notes of the release with `tools/release-notes.sh`: the opening paragraph, the section of the version in `CHANGELOG.md` and the recommendation text at the end. A run for a release that already exists also rewrites its notes. The run stops before publishing when the CHANGELOG has no section for the tag.

### Installer: Apple's command line tools requested by the installer (2026-12-22)

- `installer/install-610m.sh`: on a macOS without `python3` (a new installation has only the `/usr/bin/python3` stub) the installer no longer stops asking for `xcode-select --install`. It requests Apple's command line tools itself, tells the user to click Install and accept the license in Apple's window, waits (up to 2 hours, `CLT_WAIT_SECONDS`) and continues by itself. The stub is not called while the tools are missing, so only one Apple window opens. Over SSH, where Apple's installer has no window, it stops saying to run on the Mac's own screen.
- `--undo` no longer needs `python3`: the restore of `EFI/OC` runs before that step.
- New `tools/test-installer-python.sh`: 12 checks of that step with stand-ins for `xcode-select` and the stub.
- `docs/INSTALL.md`, `installer/README.md`, `tools/README.md` and `AGENTS.md` describe it.

### Installer: card detection, hooks check, second EFI copy and post-boot check (2026-12-22)

- New `installer/gpus.json`: the cards the installer knows. `1002:1506` is the supported one, with the PCI revisions (C1, C2) and the macOS builds (24H32, 24H241, 24H326, 24H350) on record, each with its source. The Radeon 680M, 780M/760M, the other RDNA and the Vega integrated graphics are listed as unsupported with the reason; Intel and Nvidia have a line per vendor.
- `install-610m.sh` lists the graphics cards of the computer and exits with code 3, before anything is written, when none of them has a driver here; `--gpu-path` does not get around it. A 610M with a PCI revision not on record passes the check with a warning and needs `--unverified-revision` for `--apply`.
- When the macOS build is not on record for the card, the installer runs the hooks check given with `--hooks-check FILE` (default: `confere-ganchos.py` next to the script, when present) and exits with code 3 if it fails.
- `--apply` makes a second copy of `EFI/OC` inside the EFI partition (`EFI/OC-backup-610m`, with a note on how to put it back), when there is room. It can be put back from Linux, Windows or the UEFI shell by renaming two folders. A later `--apply` keeps the copy from before the driver.
- `--undo` restores the newest backup made before the driver went in (a second `--apply` backs up an EFI that already has it), and uses `EFI/OC-backup-610m` when that macOS has no `~/Radeon610M-backup/`.
- `--apply` leaves a record of the boot it ran in. The first run with no options after the restart is the post-boot check, and points to `--undo` if the driver did not come up. `--check` runs it at any time.
- The installed 610M, which OpenCore presents with `device-id` `73FF`, is recognized by its hardware ID or by `ATY,bin_image`.
- `check-610m.sh`: the Metal check reads `MetalPluginName`, the Metal driver the accelerator declares in its own registry entry (`AMDRadeonX6000MTLDriver`; the same key inside dictionaries of other entries is not taken), read without going through the text of `system_profiler`. `system_profiler` is the second source, read in both forms of its line, `Metal Support: Metal 3` and `Metal: Supported`, and a line that reports Metal as not supported fails the check (macOS 15.8.5). The driver log line says the label is the video driver's.
- New `tools/test-installer-flow.sh`: 41 checks of the whole flow with stand-ins for the macOS commands.
- `docs/INSTALL.md`, `installer/README.md`, `tools/README.md` and `AGENTS.md` describe it.

## [v0045] - 2026-12-23

### Version 0045: post-boot check reads the Metal driver from the registry

The video driver is unchanged (kext log label still `0043`).

- `installer/check-610m.sh`: the Metal check reads `MetalPluginName`, the Metal driver the accelerator declares in its own registry entry (`AMDRadeonX6000MTLDriver`; the same key inside dictionaries of other entries is not taken), read without going through the text of `system_profiler`. `system_profiler` is the second source, read in both forms of its line, `Metal Support: Metal 3` and `Metal: Supported`, and a line that reports Metal as not supported fails the check. Up to `v0044` the check looked only for `Metal Support:` and failed on macOS 15.8.5, which writes `Metal: Supported`, with the desktop accelerated.
- The driver log line of the check says the label is the video driver's.
- macOS 15.8.5 (24H350) measured with release `v0044` on the Lenovo 82X5: stage 3 preflight passed, 46592-byte ROM on the device, Metal command buffer completed. `README.md` and `docs/INSTALL.md` name the macOS versions the driver has run on.
- `docs/INSTALL.md`, Common problems: the false Metal failure of the check up to `v0044`.

### Repository documentation: a README in every folder (2026-12-17)

The video driver is unchanged (kext log label still `0043`).

- New `README.md` in `docs/`, `third_party/`, `docs/porte-610m/`, `docs/porte-610m/patches/`, `docs/porte-610m/setup/`, `docs/porte-610m/tools/`, `docs/porte-610m/generated/`, `docs/porte-610m/patches-nuvem-2311/`, `installer/` and `tools/`: what each folder holds, what each script and tool does and how to run it.
- `docs/porte-610m/patches/README.md` indexes the 51 patches with date, subject and the kext log label read from `kern_start.cpp` after each one. The label line exists from patch `0016` on, and patch `0018` keeps label `0017`.
- `docs/porte-610m/tools-fzmacinstall/LEIA-ME.md` is now `README.md`, with a table of the three tools ahead of the text it already had.
- `README.md`: the Repository Map covers every folder, the patch numbering note states where the label starts and points to the patch index, and a Related Repositories section links `RLuf/fzmacinstall` and `RLuf/fzmacscript`.
- `docs/porte-610m/setup/build-marcos.sh`: the check of patches `0001` to `0003` goes by number; it still named the files as they were before 2026-12-13.
- `AGENTS.md`: this repository is the reference; one branch per release version (`release/vNNNN`), with `main` changing only by pull request; a `README.md` per folder; inconsistent information corrected when found. The line asking for reviews from Jules, GitHub Copilot and Gemini Code Assist is gone.
- `.gitignore`: comment in English.

### Hackintosh troubleshooting guide (2026-12-22)

- New `docs/TROUBLESHOOTING.md`, on the installation of macOS Sequoia itself: `PKDownloadError error 8`, which appeared when the computer was touched during the installer countdown, and the long freeze after the first 5 to 10 lines of the installer's first boot, with what to do in each case; how to skip the Apple Account in the setup after the installation; and the white desktop background before the driver is installed, because the animated wallpaper needs graphics acceleration.
- `README.md`: Hackintosh Troubleshooting section with all of them, linked to the guide. `docs/README.md`, `docs/INSTALL.md` and `AGENTS.md` point to it.
- `README.md` (Installation) and `docs/INSTALL.md`: link to `RLuf/fzmacinstall` for computers without macOS yet; until now the link was only under Related Repositories.

## [v0044] - 2026-12-14

### Version 0044: optional CPU power module (MendocinoPowerManagement)

The video driver is unchanged (kext log label still `0043`).

- `third_party/mendocino/`: source of **MendocinoPowerManagement** 0.4.2 (CPU idle C1 MWAIT and opt-in C2 SystemIO for the Ryzen 5 7520U / Mendocino, family 17h model A0h), copied unchanged from [HarveyYasuo/hp-14-em0021la-sequoia](https://github.com/HarveyYasuo/hp-14-em0021la-sequoia) at commit `5a4cae7`, GPL-2.0. The kext driver itself is unchanged.
- `Release` workflow: builds `MendocinoPowerManagement.kext` with the same MacKernelSDK and Lilu 1.7.2 as RembrandtGfx, puts it in the `Radeon610M` package and publishes `MendocinoPowerManagement-<tag>.zip` with its line in `SHA256SUMS`.
- `install-610m.sh --power`: also installs the module, only on family 23 model 160; adds it to `Kernel/Add` right after Lilu with `MinKernel` = `MaxKernel` = `24.6.0` (macOS 15.6 to 15.8), as in the EFI it comes from. Without `--power` nothing changes.

## [v0043] - 2026-12-13

### Version 0043: PCI revision C2 (Ryzen 3 7320U)

- Patch `0051`: revision `C2` of `1002:1506` is presented as `C1`, the revision of the 610M measured with full acceleration on the Lenovo 82X5. In issue #3 (Asus Vivobook Go 14 E1404FA, Ryzen 3 7320U, macOS 15.8.3 `24H241`) the probe read revision `C2` and Apple's TTL rejected the device before `ttlSetDeviceCapabilityEntry` (`ttl_initialize = 1`, `TTL::initialize() Failed! Error code: 0xe00002c7`): the accelerator never attached and macOS reported no Metal. `02` still maps to `C7`, `C1` is kept unless `-rmbrevc7`, other devices and revisions are untouched; `-rmbnorevc2` keeps `C2`. Kext log label `0043`.
- `tests/pci-identity.cpp` covers `C2`; the release workflow now runs `scripts/test-pci-identity.py` after the build.
- `install-610m.sh` names macOS 15.8.3 as the version under validation instead of the generic warning.

## [v0042] - 2026-12-13

### Version 0042

- Patch `0050`: the kext log label is `0042` and the stage 3 boot line names the port author (`kext patch 0042 (Radeon 610M port by Roger Luft)`). Same driver behavior as `0041`.
- Release `v0042` ships the English installer and, inside `Radeon610M-v0042.zip`, `LICENSE`, `LICENSE.amdgpu`, `CREDITS.md` and `AUTHORS.md`.

### English-only repository and authorship notices (2026-12-13)

- The repository is in English. The installer is `installer/install-610m.sh` (`--apply`, `--undo`, confirm with `YES`), `installer/check-610m.sh` and `installer/radeon610m.py` (`detect`, `rom`, `config --dry-run`). The old `--aplicar`/`--desfazer` options are still accepted and `--undo` reads backups written by v0041. The generated ROM and `config.plist` are byte-identical to v0041 (ROM sha256 `d4080aa3…` on the Lenovo 82X5).
- `CREDITOS.md` is now `CREDITS.md`; the Portuguese copies of the README, changelog, credits and install guide were retired.
- Every source file, script and patch carries the copyright notice of the 610M port (`Copyright (C) 2026 Roger Luft`, `SPDX-License-Identifier: GPL-2.0-only`); the 48 patches are authored `Roger Luft` and their messages are in English, with the diffs unchanged.
- Patch `0049` puts the notice inside the driver: `ipdisc.cpp` and every upstream source file the port changed carry it, and the kext `Info.plist` gains `NSHumanReadableCopyright` naming the 680M base driver author and the 610M port author. Comments and one `Info.plist` string only; no code change. New [`AUTHORS.md`](AUTHORS.md).
- The `Radeon610M-<version>.zip` release package now carries `LICENSE`, `LICENSE.amdgpu`, `CREDITS.md` and `AUTHORS.md` next to the driver and the installer.

### GPU-Composited Display (2026-11-26, 23:19)

The internal panel now displays frames composited by `WindowServer` over Metal. `WindowServer` CPU usage dropped from ~49% (software compositing) to ~3%; 0 GPU errors, zero panics. The series reached 47 patch files (`docs/porte-610m/patches/`). Kext log labels from 0040 onward:

| File | Kext label | What it does |
|---|---|---|
| 0040 | 0036 | `-rmbsmuclkwatch`: logs GFXCLK/FCLK every 2 s (measured 1900 MHz under load) |
| 0041 | 0037 | `-rmbagdc`: creates AMD's AGDC service (`createAgdc`), taking `WindowServer` off the software renderer |
| 0042 | 0038 | `-rmbagdc`: answers scaler capability (AGDC `0x711` type `0x10`); `-rmbgopflip`: repoints `HUBP0` on each `'amtr'` |
| 0043 | 0038b | flip accepts only MC addresses inside the physical framebuffer (physical scanout) |
| 0044 | 0038c | re-reads `flip+8` on every tick (compositor cycles surfaces without issuing a new `'amtr'`) |
| 0045 | 0039 | answers `getLinkConfig` (AGDC `0x921`) with live timings from `OTG0`: eliminates "Invalid end point size" and `WindowServer` starts submitting frames |
| 0046 | 0040 | programs `HUBP0` `DCSURF_ADDR_CONFIG`/`TILING_CONFIG` with the flip tiling mode (`hubp3_program_tiling` from Linux) |
| 0047 | 0041 | `-rmbgoplinear`: forces display surfaces (`ADDR2_SURFACE_FLAGS` bit 5, `display`) to linear in `getPreferredSwizzleMode2`, and `HUBP0` scans out using the linear state left by GOP |

Working boot-args: `rmbstage=3 -rmbfbstubs -rmbirqauto -rmbgopfb -rmbpcalloc7e -rmbagdc -rmbgopflip -rmbgoplinear` (plus measurement flags). Restore point: tag `checkpoint-tela-0041`.

Measured image pipeline: `createAgdc` → scaler `0x711` → timing `0x921` (`IODetailedTimingInformationV2` built from `OTG0`: 1366×768, total 1592×798, 60 Hz, 76,224,960 Hz) → `'amtr'` transactions → surface address at `flip+0x08` → `HUBP0` (`0x3aca`/`0x3acb`). With `64KB_R_X` tiling, the panel repeated lines (GOP left request/swath/DET configured for linear); with linear display surfaces, the image renders cleanly.

Method: every fix was cross-checked before rebooting (`auto/fz-trava-ia.sh`) and verified against primary sources and disassembly (e.g., checking Mesa's `addrinterface.h` confirmed `display` is bit 5 rather than bit 8).

#### Active Engineering Time (Roger Luft)

Measured from Roger Luft's message timestamps in local session logs (seven chats, from 2026-11-22 22:33 to 2026-11-26 23:37 BRT). A session span ends after more than 30 minutes without a message; idle time or unattended agent runs are excluded.

| Day | Hours |
|---|---|
| 2026-11-22 | 1.9 |
| 2026-11-24 | 5.4 |
| 2026-11-25 | 3.6 |
| 2026-11-26 | 10.9 |
| **Total** | **21.7** |

Under a stricter 15-minute idle cutoff, the total is 17.5 h. Excluded because they are not stored on that disk: cloud chats (2026-11-23) and sessions prior to 2026-11-22 (macOS installation).

**Effective engineering time recorded by Roger Luft: 23 hours** (actively present throughout; the figures above are timestamp-based estimates).

#### Credits

Origins, licenses, and ported logic per project: [`CREDITS.md`](CREDITS.md).

Cleanup on 2026-11-26 23:55: series expanded to 48 files. Patch 0048 adds only the third-party Radeonized notice comment next to the ported logic; the compiled binary that had accidentally entered patch 0043 was removed. No code changes: the tested kext remains label `0041` (`275f8a66…`).


### Metal 3D Rendering Working (2026-11-26)

The RembrandtGfx patch series for the Radeon 610M reached 39 files. With them, macOS 15.8.1 brings up the GPU, enables Apple's hardware accelerator, uses MSI interrupts, drives the internal panel with `WindowServer`, and **renders 3D via Metal**. Files in `docs/porte-610m/patches/` are numbered `0001` through `0039`. The kext log label (`kext patch 00NN`) matches the filename up to `0028`, and maps as follows from there on:

| Patch file | Kext label |
|---|---|
| 0029, 0030, 0031, 0032 | 0028b, 0028c, 0028d, 0028e |
| 0033, 0034, 0035, 0036 | 0029, 0030, 0031, 0032 |
| 0037, 0038, 0039 | 0033, 0034, 0035 |
