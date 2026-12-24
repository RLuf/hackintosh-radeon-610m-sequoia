# MendocinoPowerManagement v0.4.2 (English translation)

English translation of [`MendocinoPowerManagement/README.md`](MendocinoPowerManagement/README.md), written in Spanish by HarveyYasuo ([origin](https://github.com/HarveyYasuo/hp-14-em0021la-sequoia), GPL-2.0). The original is the reference. The files in `docs/` and `evidence/` it mentions are in the origin repository. The CPPC bounds described below are those of the Ryzen 5 7520U; the copy in this repository reads them from each CPU (see [`README.md`](README.md)).

---

Manual provider for the Ryzen 5 7520U/Mendocino, compatible with the `pmDispatch` ABI of XNU 11417.140.69 (`PM_DISPATCH_VERSION=102`). It keeps the default HLT and the opt-in C1 MWAIT/C2 SystemIO modes validated up to v93.2. This version does not include C3.

## Idle v93.2

C1 checks MONITOR/MWAIT and keeps the XNU wakeup mechanism. C2 reads `0x414` only from `MachineIdle`, with ARAT, XNU callbacks, deadline, interrupts and wakeup sequence verified; if a condition is not met it falls back to C1 and then to HLT. The durations are those of the callback path, not physical residency of the silicon. It does not change P-states or frequencies. See `docs/v932-MENDOCINO-ACPI-IDLE-C2.md`.

## Manual opt-in CPPC/EPP

With `-rmbcppc-epp`, `mendocino-pmctl --cppc-status` reads, for each logical CPU, CPPC_CAP1, CPPC_ENABLE, CPPC_REQ and, if it answers, CPPC_STATUS. It uses XNU's fault-safe primitives and `mp_cpus_call`; it neither reads nor writes MSRs during boot.

The profiles `performance` (`0x00`), `balanced` (`0x80`) and `efficiency` (`0xFF`) change only CPPC_REQ.EPP. They require a Mendocino CPU, CPPC in CPUID on every thread, unique 8/8 coverage, CPPC_ENABLE already active on all of them and a saved CPPC state with no external changes. The EPP profiles do not enable CPPC or set limits; v94.1 offers a separate manual initialization operation.

The first use must be `sudo mendocino-pmctl --cppc-status`. `--cppc-restore` restores the original EPP per CPU/APIC only while the current value is still the one this kext manages. If the firmware already restored the original EPP on resume, the command recognizes that state without writing; any other external change is rejected. There is no automatic profile policy at boot or on resume. The saved state lives in memory and is lost on unload or restart. The effect of EPP under macOS does not have physical validation yet.

## Build and license

`make clean check` builds the native kext and CLI, and checks the plists, the architecture and the private symbols resolved through Lilu. `LICENSE.SMCAMDProcessor` is kept for the reused idle infrastructure; the frequency management code of that project is not included.

## Functional reference v94.1

Manual CPPC activation, physically validated: ENABLE=1, minimum=16, maximum=166, desired=0 and EPP=128 on all eight threads. The later consolidation query keeps those values and confirms C2 with C1 fallback. `--cppc-initialize` is a separate operation, and for ENABLE it cannot be reversed while running; do not repeat it when ENABLE is already 1. `--cppc-restore` restores only EPP. There is no automatic initialization at boot. Full efficiency/performance, other profiles and sleep/wake remain pending. See `evidence/v94.1/physical-validation.md` at the root of the repository.

## v94.1.1: custom EPP

`--cppc-epp <0-255>` accepts only a decimal integer within the range. `--cppc-profile balanced-efficiency` selects 192. Both use the existing APPLY_PROFILE operation; the kernel validates the range again. CPPC protocol v2: use the CLI shipped with the kext; a version that does not match is rejected. The idle protocol does not change. Minimum 16, maximum 166 and desired 0 are required before changing EPP; any difference is rejected, not repaired. EPP 128 is still the default of the manual initialization. No automation is enabled. Procedure and evidence: `docs/v9411-CUSTOM-EPP.md` in the origin repository.
