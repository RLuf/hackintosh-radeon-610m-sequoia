<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
<div align="center">

# Hackintosh Radeon 610M — macOS Sequoia

**Metal 3D & GPU-Composited Display Acceleration on AMD Radeon 610M (Mendocino) under macOS Sequoia 15.8.1 and 15.8.5**

[![macOS Sequoia 15.8.1 and 15.8.5](https://img.shields.io/badge/macOS-Sequoia%2015.8.1%20%C2%B7%2015.8.5-000000?style=flat-square&logo=apple&logoColor=white)](https://github.com/RLuf/hackintosh-radeon-610m-sequoia)
[![GPU AMD Radeon 610M](https://img.shields.io/badge/GPU-AMD%20Radeon%20610M%20(1002%3A1506)-ED1C24?style=flat-square&logo=amd&logoColor=white)](https://github.com/RLuf/hackintosh-radeon-610m-sequoia)
[![Architecture RDNA 2 GC 10.3.7](https://img.shields.io/badge/Arch-RDNA%202%20%C2%B7%20GC%2010.3.7%20%C2%B7%202%20CUs-ED1C24?style=flat-square)](https://github.com/RLuf/hackintosh-radeon-610m-sequoia)
[![Acceleration Metal 3D + WindowServer](https://img.shields.io/badge/Accel-Metal%203D%20%2B%20WindowServer-2ea043?style=flat-square)](https://github.com/RLuf/hackintosh-radeon-610m-sequoia)
[![License GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-0969da?style=flat-square)](LICENSE)

**Homologated by Roger Luft, author of the Radeon 610M port, on the Lenovo IdeaPad 1 82X5: macOS Sequoia 15.8.1 (24H32) and 15.8.5 (24H350).**

**macOS Tahoe 26: in testing, awaiting a stable release.**



</div>

---

## Overview

On **November 26, 2026**, full **Metal 3D rendering** and **GPU-composited WindowServer display** ran bare-metal for the first time on the **AMD Radeon 610M (`1002:1506`)** inside a **Lenovo IdeaPad 1 82X5 (Ryzen 5 7520U)** running **macOS Sequoia 15.8.1**.

Out of the box, macOS ships zero support for AMD Mendocino (`GC 10.3.7`): `ioreg -c IOAccelerator` comes up empty, no Apple kext matches `0x1506`, and existing community AMD APU efforts — such as NootedRed (Vega) and Radeonized for the 680M ([`src/common/rb_gpuname.h:57`](https://github.com/FranciumOS-org/Radeonized/blob/a5399fe1f3f0338dce3996c6638e78822c5d942c/src/common/rb_gpuname.h#L57-L58)) — do not support the 610M.

This project applies a **51-patch series** on top of **RembrandtGfx** (a [Lilu](https://github.com/acidanthera/Lilu) kernel plugin) to adapt Apple's **Navi 23** graphics stack (`AMDRadeonX6000`, `AMDRadeonX6000Framebuffer`, `AMDRadeonX6000HWLibs`, and the user-space Metal driver) at runtime to Mendocino's much smaller silicon — discovered boot by boot by cross-checking live hardware measurements against Linux `amdgpu`, Mesa, and Apple binary disassembly.

### Measured Highlights

| Metric | Measured Result |
|---|---|
| **3D & Compute** | **`324.2 GFLOPS`** (`metal-bench` FP32 compute shader), animated 3D *Sequoia* & *Macintosh* wallpapers, OpenGL 3D |
| **GPU Clocks** | **`400–533 MHz`** idle → **`1900 MHz`** peak boost under load (`GFXCLK` via SMU `13.0.8`) |
| **Compositor Efficiency** | `WindowServer` CPU dropped from **~49%** (software rendering) to **~3%** (Metal hardware composition), **`0`** GPU errors, **`0`** kernel panics |
| **Interrupt Latency** | **`~1.8 ms`** Metal command round-trip (`IH` ring / `MSI`) |

---

## Demonstrations

<div align="center">

[![Radeon 610M on macOS Sequoia, short video](docs/media/radeon610m-short.gif)](docs/media/radeon610m-short-en.mp4)

</div>

Recorded on the Lenovo IdeaPad 1 82X5 (Ryzen 5 7520U, Radeon 610M) with macOS Sequoia 15.8.5 (24H350).

| | |
|---|---|
| ![SuperTuxKart on Metal, lighthouse track](docs/media/supertuxkart-metal-lighthouse.gif) | ![SuperTuxKart on Metal, snow mountain track](docs/media/supertuxkart-metal-snow.gif) |
| **SuperTuxKart 1.5 racing on Metal**, lighthouse track, screen recording on the 82X5. | Same game and settings, snow mountain track. |

| | |
|---|---|
| [![SuperTuxKart on Metal](docs/media/supertuxkart-metal-race.jpg)](docs/media/supertuxkart-metal-race.jpg) | [![Hackintosh Video Tools, stress panel](docs/media/video-tools-stress.jpg)](docs/media/video-tools-stress.jpg) |
| **SuperTuxKart 1.5 on Metal** (MoltenVK, `--render-driver=vulkan`): **87.8 frames per second** at 1024 x 576. The overlay reads `IOAccelerator` `PerformanceStatistics` live. | **Hackintosh Video Tools**, stress panel (window of the app). On the 82X5 the four loads together, render, compute, GPU memory fill and H.264 encode, ran for 10 minutes with **0 errors**, frames presented at **59.8 per second**. |

**Videos** (English and Portuguese narration, captions burned in):

| Video | English | Português |
|---|---|---|
| The 610M under macOS Sequoia in 30 seconds | [watch](docs/media/radeon610m-short-en.mp4) | [assistir](docs/media/radeon610m-short-pt.mp4) |
| The display tick: 61.75 per second measured, 60.00 with `-rmbvblsync` | [watch](docs/media/radeon610m-frameclock-en.mp4) | [assistir](docs/media/radeon610m-frameclock-pt.mp4) |
| A 3D game through Metal, with the accelerator read live: 87.8 frames per second | [watch](docs/media/radeon610m-game-metal-en.mp4) | [assistir](docs/media/radeon610m-game-metal-pt.mp4) |
| Five installation stops and the way past each one | [watch](docs/media/radeon610m-install-troubleshooting-en.mp4) | [assistir](docs/media/radeon610m-install-troubleshooting-pt.mp4) |

### Test your own machine: Hackintosh Video Tools

[**Hackintosh Video Tools**](https://github.com/RLuf/hackintosh-video-tools) is a free macOS app (one `.dmg`, Intel and Apple silicon) that tells whether video acceleration really works on a hackintosh, on any GPU: 20 real tests (Metal render and compute, OpenGL, OpenCL, presentation on screen, video encode and decode), each in its own process, a checklist to tick by eye, live graphs of memory, GPU and CPU load, a stress run and a report to attach to an issue. Download: [latest release](https://github.com/RLuf/hackintosh-video-tools/releases/latest).

[![Hackintosh Video Tools, checklist](docs/media/video-tools-checklist.jpg)](https://github.com/RLuf/hackintosh-video-tools)

Artwork credits for the captures are in [`docs/media/README.md`](docs/media/README.md).

---

## Installation

**No macOS on the computer yet?** Start with [**fzmacinstall**](https://github.com/RLuf/fzmacinstall): from Linux, it prepares a disk with Apple's recovery and an OpenCore EFI generated for your hardware. With macOS Sequoia installed, come back here for the graphics driver.

To use the driver on a macOS Sequoia that already boots through OpenCore: **[step-by-step guide](docs/INSTALL.md)**. The driver was developed on 15.8.1 (24H32); on the same Lenovo 82X5 it runs Metal and the GPU-composited desktop on 15.8.5 (24H350), and it has run on 15.8.3 (24H241) and 15.8.4 (24H326). An installer detects the GPU, builds the video BIOS, copies the kext, edits `config.plist` and keeps a backup of the EFI:

```bash
cd installer
bash install-610m.sh            # check only, writes nothing
bash install-610m.sh --apply    # install (with backup)
bash install-610m.sh --undo     # restore the previous EFI
bash install-610m.sh --power --apply   # also install the CPU power module (Ryzen 5 7520U only)
```

From `v0044` the package also carries `MendocinoPowerManagement.kext` (CPU idle C1/C2 for the Ryzen 5 7520U, by HarveyYasuo, GPL-2.0), installed only with `--power`.

From `v0052` the release number is the number of the last patch in the series. Two features are optional and off by default, each turned on by one boot-arg: `-rmbvcn` (`v0053`, hardware video, VCN) and `-rmbvblsync` (`v0054`, display tick on the panel's vertical blank, measured at 60.00 ticks per second on the reference machine). See [Optional features](docs/INSTALL.md#optional-features).

---

## Hackintosh Troubleshooting

Problems seen while installing macOS Sequoia on the reference machine, and what to do:

| Symptom | What to do |
|---|---|
| **`PKDownloadError error 8`** during the macOS installer countdown | Start the installation again and do not touch the mouse, trackpad or keyboard until it restarts. The time shown is very imprecise. [Details](docs/TROUBLESHOOTING.md#pkdownloaderror-error-8-while-installing-macos) |
| **macOS installer freezes** after the first 5 to 10 lines of its first boot | Wait: the boot continues by itself. Possible cause: the search for USB devices. [Details](docs/TROUBLESHOOTING.md#macos-installer-freezes-after-the-first-lines-of-the-first-boot) |
| **Apple Account screen** in the setup after the installation | Skip it, without signing in or creating an account: **Set Up Later**, then **Skip**. [Details](docs/TROUBLESHOOTING.md#skip-the-apple-account-during-the-macos-setup) |
| **White desktop background** after the installation finishes | The animated wallpaper needs graphics acceleration: install the [Radeon 610M driver](docs/INSTALL.md). [Details](docs/TROUBLESHOOTING.md#white-desktop-background-after-installing-macos-sequoia) |
| **`VFCT table: NOT published by macOS`** when the driver installer runs | Copy the table from Linux on the same computer (`/sys/firmware/acpi/tables/VFCT`) and pass it with `--vfct`. Each computer needs its own. [Details](docs/TROUBLESHOOTING.md#vfct-table-not-published-by-macos-in-the-driver-installer) |
| **OpenCore menu waits for a key forever** at every boot | Set `Misc` > `Boot` > `Timeout` to `5` in `config.plist`; with `0` the menu has no countdown. [Details](docs/TROUBLESHOOTING.md#opencore-menu-waits-for-a-key-forever) |
| **A game using OpenGL freezes the screen** (seen with SuperTuxKart) | Run the game with its Metal renderer, which runs. [Details](docs/TROUBLESHOOTING.md#a-game-using-opengl-freezes-the-screen) |
| The graphics driver installer stops, or macOS does not boot after it | [Common problems](docs/INSTALL.md#common-problems) and [If it does not boot](docs/INSTALL.md#if-it-does-not-boot) |

Full guide: **[Hackintosh troubleshooting](docs/TROUBLESHOOTING.md)**. The driver installation command by command, with the way back: **[Installing the driver by hand](docs/MANUAL-INSTALL.md)**.

---

## Hardware & Silicon Profile

| Component | Specification |
|---|---|
| **Host Machine** | Lenovo IdeaPad 1 (`82X5`), AMD Ryzen 5 7520U (Mendocino) |
| **PCI ID & Spoof Target** | `1002:1506` → spoofed as `1002:73ff` (Navi 23 / AMD Radeon RX 6600) |
| **Graphics Core** | **GC 10.3.7** — `1 SE`, `1 SA`, `1 RB`, **`2 Compute Units`** (`TTL: SE=1, SA/SE=1, numActiveRB=1, numActiveCU=2`) |
| **Display Engine** | **DCN 3.1.6** — internal eDP panel BOE `NT156WHM-N44` (`1366×768 @ 60 Hz`) |
| **Firmware** | **PSP & SMU 13.0.8** |
| **Video Memory** | `2048 MB` UMA reserved from system RAM |

---

## Capabilities & Milestone Matrix

> **Patch numbering note:** The kext log label (`kext patch 00NN`) exists from patch `0016` on and follows the patch number up to `0028` (patch `0018` keeps label `0017`); it diverges from `0028b` onward across the **54 patch files** (`0001`–`0054`). `0047` is kext label `0041`; `0049` adds the authorship notice, `0050` sets kext label `0042` and `0051` (PCI revision `C2`, Ryzen 3 7320U) sets kext label `0043`; `0052` (pipeBankXor 0 at `rmbstage=3`) and `0053` (hardware video behind `-rmbvcn`) keep it. See [`docs/porte-610m/patches/README.md`](docs/porte-610m/patches/README.md) for the label after each patch and [`CHANGELOG.md`](CHANGELOG.md) for the history.

| Capability | Status | Kext Label |
|---|---|---|
| GPU Firmware (`PSP`, `RLC`, `TMR`) & Virtual Memory (`GART`, `UTCL2`) | ✅ | `0020–0022` |
| Apple Hardware Accelerator (`powerUpHW`, `GFX` & `SDMA` engines) | ✅ | `0024` |
| MSI Interrupts & IH Ring (~1.8 ms Metal completion, automatic boot init) | ✅ | `0025–0026` |
| Internal eDP Panel via UEFI GOP Mode Inheritance (`1366×768 @ 60 Hz`) | ✅ | `0027–0028e` |
| OpenGL 3D Acceleration (macOS Chess) | ✅ | `0034` |
| **Metal 3D Rendering** (animated *Macintosh* & *Sequoia* wallpapers, 3D/compute shaders) | ✅ | **`0035`** |
| **SMU Dynamic Clock Boost** (`GFXCLK` scaling up to **1900 MHz** under load) | ✅ | `0036` |
| **GPU-Composited Internal Display** (`AGDC`, `OTG0` timings, `HUBP0` linear page-flip; `WindowServer` ~3% CPU) | ✅ | **`0037–0041`** |

---

## Technical Deep Dives

### 1. Solving the 2-CU Metal 3D Hang (`0033` → `0035`)

Animated 3D scenes originally locked up the GPU the exact same way every time: the command processor finished the IB and waited forever for draw completion. Three targeted measurements isolated the root cause:

1. **`0033`**: Confirmed shader binaries in memory were intact and ruled out CPU-to-VRAM `HDP` flush issues.
2. **`0034`**: Sampled live GPU state during the hang — **zero active waves** on the GPU. The `SPI` wave-launch block never even started.
3. **Apple Metal vs. Mesa**: Apple's user-space Metal driver (`amdMtl_GFX10_InitStaticHwRegs`) enables parameter-cache oversubscription (`GE_PC_ALLOC = 0x3ff`) without checking `late_alloc`. With only **2 CUs**, that deadlocks wave launch; Mesa (`radeonsi`) programs `0x7e` on Mendocino.

Patch **`0035`** rewrites **18 bytes** of `amdMtl_GFX10_InitStaticHwRegs` in the `dyld` shared cache at load time to emit `0x7e`, immediately bringing 3D rendering back to life.

*(Technical note: `0x7e` disables oversubscription and reduces cache lines; the earlier `0031` test with 256 lines and oversubscription still enabled via `0x1ff` continued to hang, pointing directly to oversubscription.)*

### 2. GPU-Composited Display Without Apple DAL (`0037` → `0041`)

Getting `WindowServer` off ~49% CPU software compositing required wiring the Apple Graphics Device Control (`AGDC`) and physical display scanout path directly to Mendocino's `DCN 3.1.6` hardware:

```text
createAgdc (-rmbagdc)
 └─ scaler capability 0x711
     └─ getLinkConfig 0x921 (IODetailedTimingInformationV2 built live from OTG0: 1366×768, total 1592×798, 60 Hz, 76,224,960 Hz)
         └─ 'amtr' transactions & flip+0x08 polling (-rmbgopflip)
             └─ HUBP0 (0x3aca / 0x3acb) physical scanout
```

With tiled `64KB_R_X` surfaces, the panel repeated scanlines because UEFI GOP had initialized request/swath/DET state for linear scanout. Patch `0047` (kext label **`0041`**, `-rmbgoplinear`) forces display surfaces (`ADDR2_SURFACE_FLAGS` bit `5`, `display`, verified against Mesa's `addrinterface.h`) to linear mode inside `getPreferredSwizzleMode2`, delivering clean, tear-free Metal composition on the internal panel.

---

## Architecture & Boot Configuration

```text
OpenCore (EFI/OC)
 ├─ DeviceProperties (GPU)
 │   ├─ device-id: 0x73ff (Navi 23)
 │   ├─ model: "AMD Radeon RX 6600"
 │   └─ ATY,bin_image: native Mendocino VBIOS (102-MENDOCINO-006, 46,592 bytes)
 │                     with PCIR header device-id patched to 73ff
 ├─ boot-args: rmbstage=3 -rmbfbstubs -rmbirqauto -rmbgopfb -rmbpcalloc7e -rmbagdc -rmbgopflip -rmbgoplinear
 └─ Lilu + RembrandtGfx (54 patches over upstream 87a01b5)
     ├─ stage 3: GPU firmware, memory & graphics core initialized per Linux amdgpu
     ├─ 4a: framebuffers registered & Apple hardware accelerator enabled
     ├─ gopfb: internal panel inherits UEFI GOP mode without Apple DAL, wired via AGDC + HUBP0 linear flip
     └─ umdpatch: runtime dyld shared-cache fixes for Apple's user-space Metal driver
```

> [!WARNING]
> **Experimental kernel-level GPU modifications.** This driver modifies GPU firmware loading, memory translation, and runtime Metal driver behavior. Although now capable of running as the main `EFI/OC` boot configuration, always keep a clean fallback OpenCore entry (`EFI/OC-NORMAL` or a bootable USB backup) ready when testing or updating patches.

---

## Repository Map

| Path | Contents |
|---|---|
| [`docs/INSTALL.md`](docs/INSTALL.md), [`installer/`](installer/) | Installation guide and the installer (`install-610m.sh`, `check-610m.sh`, `radeon610m.py`); options in [`installer/README.md`](installer/README.md) |
| [`docs/MANUAL-INSTALL.md`](docs/MANUAL-INSTALL.md) | The driver installation command by command, with the second copy of the EFI and the way back through Linux |
| [`docs/media/`](docs/media/) | Demonstrations: screen captures and short videos of the driver running, shown in [Demonstrations](#demonstrations) ([index](docs/media/README.md)) |
| [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) | Hackintosh troubleshooting: problems during the macOS Sequoia installation and what to do |
| [`docs/porte-610m/`](docs/porte-610m/) | The port: patch series, build and lab scripts, research tools and generated tables, with an index in [`docs/porte-610m/README.md`](docs/porte-610m/README.md) |
| [`docs/porte-610m/patches/`](docs/porte-610m/patches/) | All 54 patches in the series, applicable via `git am` onto upstream `87a01b5`; [index](docs/porte-610m/patches/README.md) with date, subject and kext label of each |
| [`docs/porte-610m/setup/build-mac.sh`](docs/porte-610m/setup/build-mac.sh) | Builds the kext natively on macOS 15.8.1 |
| [`docs/porte-610m/setup/`](docs/porte-610m/setup/) | The other build script (milestones M1 to M3 on Linux) and the lab scripts that armed, booted and checked each stage on the development machine ([index](docs/porte-610m/setup/README.md)) |
| [`docs/porte-610m/tools/`](docs/porte-610m/tools/) | Research tools: video BIOS and firmware readers, Linux register header tools, display table generators, the IP discovery parser test and the log cutter ([index](docs/porte-610m/tools/README.md)) |
| [`docs/porte-610m/tools-fzmacinstall/`](docs/porte-610m/tools-fzmacinstall/) | Boot diagnosis, one-boot video experiment and `kc-le.py`, the reader of kexts inside a macOS Kernel Collection ([index](docs/porte-610m/tools-fzmacinstall/README.md)) |
| [`docs/porte-610m/generated/`](docs/porte-610m/generated/) | Generated DCN 3.1.6 tables: register remap from DCN 3.0.2 and the valid PHY register bitmap ([index](docs/porte-610m/generated/README.md)) |
| [`docs/porte-610m/patches-nuvem-2311/`](docs/porte-610m/patches-nuvem-2311/) | Four stand-alone patches of 23 and 24 Nov 2026, kept as a record ([index](docs/porte-610m/patches-nuvem-2311/README.md)) |
| [`tools/`](tools/) | `metal-bench.swift`, the Metal compute benchmark behind the GFLOPS figure, and `fz-ciclo.sh`, the hands-free test cycle ([index](tools/README.md)) |
| [`third_party/mendocino/`](third_party/mendocino/) | Source of MendocinoPowerManagement (CPU idle for the Ryzen 5 7520U, by HarveyYasuo), built by CI and installed with `install-610m.sh --power` |
| [`CHANGELOG.md`](CHANGELOG.md) | Detailed patch-by-patch changelog and kext label mapping |
| [`CREDITS.md`](CREDITS.md) | Full origins, attributions, and license compliance audit |
| [`AGENTS.md`](AGENTS.md) | Rules for AI agents working on the repository |
| [`AUTHORS.md`](AUTHORS.md) | Authorship and copyright of the 610M port, and what a redistribution must keep |

---

## Credits & Licenses

- **MendocinoPowerManagement** (CPU idle for the Ryzen 5 7520U): [HarveyYasuo/hp-14-em0021la-sequoia](https://github.com/HarveyYasuo/hp-14-em0021la-sequoia), GPL-2.0, source in [`third_party/mendocino/`](third_party/mendocino/).
- **RembrandtGfx** (Radeon 680M base driver): [caoshiyuan0211-blip/winmax2-2022-6800u-hackintosh](https://github.com/caoshiyuan0211-blip/winmax2-2022-6800u-hackintosh) ([GPL-2.0](LICENSE)).
- **Radeonized** (680M driver): [FranciumOS-org/Radeonized](https://github.com/FranciumOS-org/Radeonized) (MIT) — ported logic and findings used in the display stage (`OTG0` timings, `AGDC` responses, framebuffer readback, linear surface handling).
- **Lilu** & **OpenCore**: [acidanthera/Lilu](https://github.com/acidanthera/Lilu) & [acidanthera/OpenCorePkg](https://github.com/acidanthera/OpenCorePkg) (BSD-3-Clause).
- **Linux `amdgpu` & Mesa**: Hardware programming reference for Mendocino (`GC 10.3.7`, `DCN 3.1.6`, `GE_PC_ALLOC`, `ADDR2_SURFACE_FLAGS`).
- **610M Port Author**: **Roger Luft** ([about.rogerluft.com.br](https://about.rogerluft.com.br/?lang=en) · [@RLuf](https://github.com/RLuf) · [GitHub Sponsors](https://github.com/sponsors/RLuf)), with `opus-fable`. Full origins and license notices: [`CREDITS.md`](CREDITS.md).

Copyright (C) 2026 Roger Luft. Licensed under the [GPL-2.0](LICENSE): copies, forks and repackagings keep the copyright notices, the license and the credits ([`AUTHORS.md`](AUTHORS.md)).

---

## Related Repositories

- [**RLuf/fzmacinstall**](https://github.com/RLuf/fzmacinstall): installer that prepares a disk with Apple's recovery and an OpenCore EFI generated for the target hardware; it installed macOS on the machine this port was developed on.
- [**RLuf/fzmacscript**](https://github.com/RLuf/fzmacscript): legacy Mac OS X 10.6 on Proxmox VE virtual machines.

---

RECOMMENDATION: To make research, lookups and fast switching between models, programs and agents easier — try building incredible automations with proactive, reactive agents — I use and recommend, as an extension developer and contributor, RAYCAST for Windows/Mac: https://raycast.com/?via=rlufree
