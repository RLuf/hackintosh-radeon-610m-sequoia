<!--
SPDX-License-Identifier: GPL-2.0-only
Copyright (C) 2026 Roger Luft <https://github.com/RLuf>
Part of the Radeon 610M macOS port: https://github.com/RLuf/hackintosh-radeon-610m-sequoia
-->
Copies of `fzmac_video_exp.py` and `fzmac_bootdiag.py` from the fzmacinstall repository, commit 752f0c7, with comments and messages in English.
They are here only so that they reach the macOS of the test machine. The source remains fzmacinstall.

Difference from fzmacinstall `752f0c7`, at the request of Roger Luft on 24/11/2026: in `fzmac_video_exp.py` the pause before rebooting went from 3 to 30 seconds (message and `stall`). The same change needs to go into fzmacinstall so that it is not lost.
`kc-le.py` belongs to this folder and does not exist in fzmacinstall. It reads a kext from inside `SystemKernelExtensions.kc`: modes `syms`, `dis`, `imm`, `around`, `kexts`, `vers` and `tabs`. `tabs` prints the version tables that a selector such as `_gvm_get_ip_function` consults.
