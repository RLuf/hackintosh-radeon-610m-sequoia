<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# docs/ — guide and port material

| Path | What it is |
|---|---|
| [`INSTALL.md`](INSTALL.md) | Step-by-step installation guide of the driver, for a macOS Sequoia that already boots through OpenCore. |
| [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) | Problems during the installation of macOS Sequoia itself (`PKDownloadError error 8`, long freeze on the installer's first boot, skipping the Apple Account in the setup, white desktop background) and of the driver installer (`VFCT table: NOT published by macOS`), and what to do. |
| [`MANUAL-INSTALL.md`](MANUAL-INSTALL.md) | The driver installation command by command: finding the EFI partition, rehearsal, `--apply`, second copy of the EFI, restart, check and the way back through the rescue USB stick or Linux. |
| [`media/`](media/) | Demonstrations: screen captures and short videos of the driver running on the Lenovo 82X5, shown on the main README. |
| [`porte-610m/`](porte-610m/) | The port itself: the patch series that is the driver, the build and lab scripts, the research tools and the generated tables. |
