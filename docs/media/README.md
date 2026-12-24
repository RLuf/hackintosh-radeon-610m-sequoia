<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# docs/media/ — demonstrations

Screen captures and short videos of the driver running on the Lenovo IdeaPad 1 82X5 (Ryzen 5 7520U, Radeon 610M, macOS Sequoia 15.8.5, build 24H350). They are shown in the [main README](../../README.md#demonstrations).

| File | What it shows |
|---|---|
| `radeon610m-short.gif` | Animated preview of the first short video. |
| `radeon610m-short-en.mp4`, `radeon610m-short-pt.mp4` | Short video (27 s and 33 s), English and Portuguese narration with burned-in captions: the 610M under macOS Sequoia, SuperTuxKart racing on Metal, the measured figures. |
| `radeon610m-frameclock-en.mp4`, `radeon610m-frameclock-pt.mp4` | Short video (24 s and 26 s), English and Portuguese: the display tick measured at 61.75 per second and at 60.00 with `-rmbvblsync`. |
| `radeon610m-game-metal-en.mp4`, `radeon610m-game-metal-pt.mp4` | Video (51 s and 60 s), English and Portuguese narration with captions: SuperTuxKart 1.5 racing through Metal on the 82X5 with the live accelerator overlay, 87.8 frames per second at 1024 x 576, and the Hackintosh Video Tools stress panel. |
| `radeon610m-install-troubleshooting-en.mp4`, `radeon610m-install-troubleshooting-pt.mp4` | Video (94 s and 104 s), English and Portuguese narration with captions: five stops of the installation from [`docs/TROUBLESHOOTING.md`](../TROUBLESHOOTING.md), each with its message and the way past it. |
| `radeon610m-short-poster.jpg`, `radeon610m-frameclock-poster.jpg` | Still frame of each video, used as its link image. |
| `supertuxkart-metal-race.jpg`, `supertuxkart-metal-start.jpg` | SuperTuxKart 1.5 through Metal (MoltenVK, `--render-driver=vulkan`), 87.8 frames per second at 1024 x 576, with the overlay that reads `IOAccelerator` `PerformanceStatistics` live. |
| `supertuxkart-metal-lighthouse.gif`, `supertuxkart-metal-snow.gif` | Six seconds each of SuperTuxKart 1.5 racing through Metal, cut from screen recordings made on the 82X5 (lighthouse and snow mountain tracks). |
| `video-tools-checklist.jpg`, `video-tools-stress.jpg` | [Hackintosh Video Tools](https://github.com/RLuf/hackintosh-video-tools) windows of the app (acceleration checklist and stress panel), captured on the Lenovo IdeaPad 1 82X5 (Radeon 610M), macOS 15.8.5: frames presented on screen at 59.8 per second, Metal render benchmark 1920x1080 at 68.9 frames per second. |

## Credits

SuperTuxKart is free software (GPL-3.0-or-later); its artwork, seen in the captures and videos, is by the SuperTuxKart team and contributors under CC BY-SA and compatible licenses: <https://supertuxkart.net>. The captures, narration and editing are by Roger Luft and are distributed under CC BY-SA 4.0.
