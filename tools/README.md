<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# tools/ — measurement and test cycle

| File | What it does | Usage |
|---|---|---|
| `metal-bench.swift` | Metal compute load that measures the GPU by timing: each element does chained FMAs over one million floats, and the GPU time of each dispatch is reported. It is the source of the GFLOPS figure in the README. | build with `swiftc tools/metal-bench.swift -o metal-bench`, then `./metal-bench [repetitions=20] [iterations per element=2048]` |
| `fz-ciclo.sh` ("cycle") | One hands-free cycle of the video experiment on the development machine: checks the EFI, arms one boot through the experiment instance `EFI/OCX`, reboots, and the capture service stores the log and returns to the normal boot. Writes nothing to `EFI/OC` or `EFI/OCX`. Carries that machine's constants (`~/fzdrv`, the UUID of its EFI partition); the `sudo` password comes from `FZPW`. | `FZPW=... bash fz-ciclo.sh [seconds to wait, default 180] [--reiniciar\|--sem-reiniciar] [--sem-captura]` |

`--reiniciar` is "reboot", `--sem-reiniciar` "do not reboot" and `--sem-captura` "no capture".
