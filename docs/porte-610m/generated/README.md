<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
# docs/porte-610m/generated/ — generated tables for DCN 3.1.6

Output of the generators in [`../tools/`](../tools/), kept so the numbers the port was built on can be checked without the Linux headers at hand.

| File | What it is | Generator |
|---|---|---|
| `dcnremap-302-to-316.hpp` | Display register remap from DCN 3.0.2 to DCN 3.1.6 (Linux v6.12): for each register whose absolute dword address differs, the address in each version and the name. | `dcn_remap_gen.py` |
| `phyvalid-316.txt` | The bitmap of valid PHY register offsets for DCN 3.1.6, in two variants with the words that differ from upstream RembrandtGfx: A, built from every name in the headers (the file marks it as not to be used without measuring), and B, without the reserved `DCIO_UNIPHY0/5_UNIPHY_MACRO_CNTL` names that the 3.1.6 header adds. | `phyvalid_gen.py` |
