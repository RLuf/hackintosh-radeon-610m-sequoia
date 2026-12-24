<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# third_party/ — code from other authors

| Folder | What it is | Origin and license |
|---|---|---|
| [`mendocino/`](mendocino/) | MendocinoPowerManagement, the optional CPU idle module (C1, and C2 on request) for the Ryzen 5 7520U. The `Release` workflow builds it next to RembrandtGfx and `installer/install-610m.sh --power` installs it. | [HarveyYasuo/hp-14-em0021la-sequoia](https://github.com/HarveyYasuo/hp-14-em0021la-sequoia), commit `5a4cae7`, GPL-2.0; its own notices are inside the folder, and the changes made here are listed in its [README](mendocino/README.md) |

Nothing here is part of the patch series, and a change here does not move the kext log label. Credits: [`../CREDITS.md`](../CREDITS.md).
