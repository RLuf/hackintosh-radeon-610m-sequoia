<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# docs/porte-610m/tools-fzmacinstall/ — boot diagnosis, video experiment and Kernel Collection reader

| Tool | What it does | Usage |
|---|---|---|
| `fzmac_bootdiag.py` | OpenCore boot diagnosis: `logs` reads the OpenCore DEBUG logs and, if present, the macOS `system.log`, and tells which boot passed, which one hung and whether the hang follows the `slide` value; `ajustar` ("adjust") changes in a written `config.plist` only what affects the handoff to the kernel. | `python3 fzmac_bootdiag.py logs --oc EFI_ROOT` |
| `fzmac_video_exp.py` | Video experiment in a second OpenCore instance (`EFI/OCX`) that is valid for one boot and returns to `EFI/OC` by itself: `make`, `arm`, `remove`. | `python3 fzmac_video_exp.py make --efi DIR --gpu-path PATH --device-id HEX` |
| `kc-le.py` ("read KC") | Reads a kext from inside a macOS Kernel Collection (`MH_FILESET`), read-only: `syms`, `dis`, `imm`, `around`, `kexts`, `vers` and `tabs`. | `python3 kc-le.py [--kc FILE] [--kext NAME] syms REGEX` |

## Origin

Copies of `fzmac_video_exp.py` and `fzmac_bootdiag.py` from the fzmacinstall repository, commit 752f0c7, with comments and messages in English.
They are here only so that they reach the macOS of the test machine. The source remains fzmacinstall.

Difference from fzmacinstall `752f0c7`, at the request of Roger Luft on 24/11/2026: in `fzmac_video_exp.py` the pause before rebooting went from 3 to 30 seconds (message and `stall`). The same change needs to go into fzmacinstall so that it is not lost.
`kc-le.py` belongs to this folder and does not exist in fzmacinstall. It reads a kext from inside `SystemKernelExtensions.kc`: modes `syms`, `dis`, `imm`, `around`, `kexts`, `vers` and `tabs`. `tabs` prints the version tables that a selector such as `_gvm_get_ip_function` consults.
