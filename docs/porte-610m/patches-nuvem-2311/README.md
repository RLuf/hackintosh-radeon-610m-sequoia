<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# docs/porte-610m/patches-nuvem-2311/ — stand-alone patches of 23 and 24 Nov 2026

Four patches written against `src/RembrandtGfx/kern_start.cpp` on 23 and 24 Nov 2026, each with the measurement that motivated it in its message. They are kept as a record of that line of work. The build does not read this folder: the driver is the series in [`../patches/`](../patches/).

| Patch | What it does | Relation to the series |
|---|---|---|
| `0007-fix-stage-2-zeroes-createfbstubs-in-headless-mode-to.patch` | Stage 2 passes a zero count to `createFbStubs()` in headless mode, so the `AmdTtlServices` handshake completes. | Same change as patch `0007` of the series. |
| `0008-fix-present-pcie-6-0-1-as-6-0-0-and-smuio-13-0-9-as.patch` | Presents PCIE 6.0.1 as 6.0.0 and SMUIO 13.0.9 as 13.0.1 to HWLibs. | Not in the series: the numbers `0008` to `0010` of the series are other patches. |
| `0009-fix-gvm-selector-uses-the-closest-row-when-the-mendo.patch` | Makes the GVM selector use the closest table row when the Mendocino block version has no row. | Not in the series. |
| `0010-fix-present-gc-10-3-7-as-10-3-3-to-mes-and-log-the-r.patch` | Presents GC 10.3.7 as 10.3.3 to MES and logs the return of `mes_sw_init`. | Not in the series. |

"nuvem-2311" is Portuguese for "cloud, 23 Nov".
