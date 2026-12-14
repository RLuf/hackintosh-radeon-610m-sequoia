<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# AGENTS.md

Rules for AI agents working on this repository.

## The project

The Radeon 610M (Mendocino, `1002:1506`) port of RembrandtGfx for macOS Sequoia. The driver is not kept as a source tree: it is the upstream RembrandtGfx at `87a01b5` plus the patch series in `docs/porte-610m/patches/`, applied with `git am` in order.

- A driver change is a new numbered patch at the end of the series (`00NN-short-subject.patch`, author Roger Luft). Never rewrite an existing patch.
- A change in behavior moves the kext log label (`kext patch 00NN` in `kern_start.cpp`); record the file-to-label mapping in `CHANGELOG.md`.
- `docs/porte-610m/setup/build-mac.sh docs/porte-610m/patches` builds the kext on macOS; the `Release` workflow builds it on `macos-15` for every pull request and runs `scripts/test-pci-identity.py`.
- `third_party/mendocino/` is HarveyYasuo's MendocinoPowerManagement, kept as copied from his commit `5a4cae7`; the `Release` workflow builds it next to RembrandtGfx and `install-610m.sh --power` installs it. It is not part of the patch series and does not move the kext label.
- `installer/` (`install-610m.sh`, `check-610m.sh`, `radeon610m.py`) runs on the user's macOS: it backs up the EFI before any write and asks for `YES`.

## Git

- Every relevant change updates `AGENTS.md`, `CHANGELOG.md` and `README.md`.
- Pull requests ask for reviews from Jules, GitHub Copilot and Gemini Code Assist.
- Releases are tags `vNNNN` (e.g. `v0044`) created only by the maintainer. A release that changes only `third_party/` or the installer keeps the kext log label.
