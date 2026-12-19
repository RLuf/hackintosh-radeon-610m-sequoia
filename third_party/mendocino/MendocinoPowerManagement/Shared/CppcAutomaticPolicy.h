#ifndef MPM_CPPC_AUTOMATIC_POLICY_H
#define MPM_CPPC_AUTOMATIC_POLICY_H
#include "IdleProtocol.h"
enum mpm_auto_decision { MPM_AUTO_REJECT, MPM_AUTO_INITIALIZE, MPM_AUTO_KEEP };
static enum mpm_auto_decision mpmAutoDecision(const struct mpm_cppc_snapshot *s) {
    if (s->magic != MPM_CPPC_MAGIC || s->version != MPM_CPPC_VERSION ||
        s->size != sizeof(*s) || s->result != MPM_CPPC_RESULT_OK ||
        s->symbols_mask != 15 || !s->write_enabled || s->online_cpus != 8 ||
        s->expected_cpus != 8 || s->seen_mask != 255) return MPM_AUTO_REJECT;
    unsigned enabled = 0;
    for (unsigned i=0; i<8; ++i) {
        const struct mpm_cppc_cpu *c = &s->cpu[i];
        if (!c->seen || c->logical_cpu != i || c->apic_id != i || !c->cpuid_cppc ||
            (c->result != MPM_CPPC_CPU_OK && c->result != MPM_CPPC_CPU_DISABLED) ||
            c->enable > 1) return MPM_AUTO_REJECT;
        // CPPC_CAP1 bounds of this CPU: 16/42/106/166 on the 7520U, lowest 17 on the 7320U.
        const unsigned long long low = c->cap1 & 0xffULL, nonlin = (c->cap1 >> 8) & 0xffULL;
        const unsigned long long nominal = (c->cap1 >> 16) & 0xffULL, high = (c->cap1 >> 24) & 0xffULL;
        if (!low || low > nonlin || nonlin > nominal || nominal > high) return MPM_AUTO_REJECT;
        enabled += (unsigned)c->enable;
        if (c->enable == 1 && (c->request & 0xffffffULL) != (high | (low << 8))) return MPM_AUTO_REJECT;
        // Only the disabled request actually observed on this HP is accepted.
        if (c->enable == 0 && (c->request & 0xffffffffULL) != 0xfff0ULL) return MPM_AUTO_REJECT;
    }
    if (enabled == 8) return MPM_AUTO_KEEP; // retain ANY EPP, including per-thread differences
    return enabled == 0 ? MPM_AUTO_INITIALIZE : MPM_AUTO_REJECT;
}
#endif
