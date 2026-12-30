#!/usr/bin/env python3
"""
patch_kvm70.py -- port the 7 nohv anti-detection patch groups from the old
CentOS 7 kernel (3.10.0-957.el7) to the Ubuntu 7.0.0-48-generic KVM source
tree (goal 295, intent 363).

Groups:
  1. HV MSR -> #GP               (x86.c kvm_{set,get}_msr_common HV blocks)
  2. VMCALL -> #UD               (vmx exit table -> nohv_handle_vmcall)
  3. CR0.CD -> EPT UC            (vmx_get_mt_mask + kvm_post_set_cr0 zap)
  4. RDTSC/RDTSCP clamp          (vmx_exec_control + handlers + kvm_host.h)
  5. APERF/MPERF/SMI             (x86.c get/set + vmx_recalc_msr_intercepts)
  6. CPUID rewind                (x86.c kvm_nohv_cpuid_rewind + cpuid.c + pmu.c)
  7. nohv_tf_dbfix/nohv_desc_trap(vmx.c desc/exiting + handle_cpuid wrapper)

Usage: patch_kvm70.py [ROOT] [--dry-run]
Exit != 0 on any anchor mismatch (nothing written on failure: all edits are
validated in memory first).
"""
import os
import sys

DRY = '--dry-run' in sys.argv
args = [a for a in sys.argv[1:] if not a.startswith('--')]
ROOT = args[0] if args else '/root/kvmbuild-ubuntu/linux-7.0.0'

HOST_H = 'arch/x86/include/asm/kvm_host.h'
VMX_H  = 'arch/x86/kvm/vmx/vmx.h'
VMX_C  = 'arch/x86/kvm/vmx/vmx.c'
X86_C  = 'arch/x86/kvm/x86.c'
CPUID_C = 'arch/x86/kvm/cpuid.c'
PMU_C  = 'arch/x86/kvm/pmu.c'

files = {}
for rel in (HOST_H, VMX_H, VMX_C, X86_C, CPUID_C, PMU_C):
    p = os.path.join(ROOT, rel)
    files[rel] = open(p, encoding='utf-8').read()
orig = dict(files)

log = []


def sub1(rel, old, new, tag):
    s = files[rel]
    n = s.count(old)
    if n != 1:
        print('FAIL %-26s count=%d' % (tag, n))
        sys.exit(2)
    files[rel] = s.replace(old, new, 1)
    log.append('%s: %s' % (tag, rel))


# ---------------------------------------------------------------- 1. kvm_host.h
sub1(HOST_H,
     "\tu64 smi_count;\n\tbool at_instruction_boundary;\n",
     "\tu64 smi_count;\n"
     "\t/* nohv: anti-detection state (ported from 3.10 nohv patch set) */\n"
     "\tu64 nohv_last_cpuid_tsc; /* nohv: last real TSC seen by RDTSC exit */\n"
     "\tu64 nohv_cpuid_seen;     /* nohv: CPUID happened since last RDTSC */\n"
     "\tu64 nohv_last_pmu_val;   /* nohv: last clamped TSC value delivered */\n"
     "\tu64 nohv_last_pmu_read;  /* nohv: last PMU value read by guest */\n"
     "\tu64 nohv_aperf_val;      /* nohv (i171): synthetic IA32_APERF (0xE8) */\n"
     "\tu64 nohv_mperf_val;      /* nohv (i171): synthetic IA32_MPERF (0xE7) */\n"
     "\tbool at_instruction_boundary;\n",
     "kvm_host.h fields")

sub1(HOST_H,
     "int kvm_emulate_cpuid(struct kvm_vcpu *vcpu);\n",
     "int kvm_emulate_cpuid(struct kvm_vcpu *vcpu);\n"
     "void kvm_nohv_cpuid_rewind(struct kvm_vcpu *vcpu);\n",
     "kvm_host.h decl")

# ---------------------------------------------------------------- 2. vmx.h
sub1(VMX_H,
     "\t/* Dynamic PLE window. */\n"
     "\tunsigned int ple_window;\n"
     "\tbool ple_window_dirty;\n",
     "\t/* Dynamic PLE window. */\n"
     "\tunsigned int ple_window;\n"
     "\tbool ple_window_dirty;\n"
     "\n"
     "\t/* nohv: per-vcpu anti-detection state (ported from 3.10) */\n"
     "\tu64 nohv_prev_diff;\n"
     "\tint nohv_prev_valid;\n"
     "\tint nohv_desc_state;\n",
     "vmx.h vcpu_vmx fields")

# ---------------------------------------------------------------- 3. vmx.c params
sub1(VMX_C,
     "module_param(enable_mediated_pmu, bool, 0444);\n",
     "module_param(enable_mediated_pmu, bool, 0444);\n"
     "\n"
     "/*\n"
     " * nohv: anti-detection patch set ported from the 3.10 host kernel.\n"
     " *  - nohv_tf_dbfix: queue #DB right after emulated RDTSC/CPUID when TF\n"
     " *  - nohv_desc_trap: force SECONDARY_EXEC_DESC (descriptor-table exiting)\n"
     " *  - nohv_locky_*: sequence-aware RDTSC step policy (i112)\n"
     " */\n"
     "static int nohv_desc_trap;\n"
     "module_param(nohv_desc_trap, int, 0644);\n"
     "static int nohv_tf_dbfix;\n"
     "module_param(nohv_tf_dbfix, int, 0644);\n"
     "static unsigned long long nohv_locky_B = 3000;\n"
     "module_param(nohv_locky_B, ullong, 0644);\n"
     "static unsigned long long nohv_locky_SLOPE = 1500;\n"
     "module_param(nohv_locky_SLOPE, ullong, 0644);\n"
     "static unsigned long long nohv_locky_MIN = 6000;\n"
     "module_param(nohv_locky_MIN, ullong, 0644);\n"
     "static unsigned long long nohv_locky_FLOOR = 5000;\n"
     "module_param(nohv_locky_FLOOR, ullong, 0644);\n",
     "vmx.c params")

# ---------------------------------------------------------------- 4. SMI_COUNT read passthrough
sub1(VMX_C,
     "\tvmx_disable_intercept_for_msr(vcpu, MSR_IA32_SYSENTER_EIP, MSR_TYPE_RW);\n"
     "\tif (kvm_cstate_in_guest(vcpu->kvm)) {\n",
     "\tvmx_disable_intercept_for_msr(vcpu, MSR_IA32_SYSENTER_EIP, MSR_TYPE_RW);\n"
     "\t/* nohv (i171): 0x34 MSR_SMI_COUNT native read passthrough (host value);\n"
     "\t * writes stay intercepted -> #GP. */\n"
     "\tvmx_disable_intercept_for_msr(vcpu, MSR_SMI_COUNT, MSR_TYPE_R);\n"
     "\tif (kvm_cstate_in_guest(vcpu->kvm)) {\n",
     "vmx.c SMI passthrough")

# ---------------------------------------------------------------- 5. RDTSC exiting always on
sub1(VMX_C,
     "\tif (kvm_hlt_in_guest(vmx->vcpu.kvm))\n"
     "\t\texec_control &= ~CPU_BASED_HLT_EXITING;\n"
     "\treturn exec_control;\n"
     "}\n"
     "\n"
     "static u64 vmx_tertiary_exec_control(struct vcpu_vmx *vmx)\n",
     "\tif (kvm_hlt_in_guest(vmx->vcpu.kvm))\n"
     "\t\texec_control &= ~CPU_BASED_HLT_EXITING;\n"
     "\t/* nohv: always trap RDTSC/RDTSCP (clamped in nohv_handle_rdtsc/rdtscp) */\n"
     "\texec_control |= CPU_BASED_RDTSC_EXITING;\n"
     "\treturn exec_control;\n"
     "}\n"
     "\n"
     "static u64 vmx_tertiary_exec_control(struct vcpu_vmx *vmx)\n",
     "vmx.c RDTSC exiting")

# ---------------------------------------------------------------- 6. desc trap in secondary exec
sub1(VMX_C,
     "\t/* SECONDARY_EXEC_DESC is enabled/disabled on writes to CR4.UMIP,\n"
     "\t * in vmx_set_cr4.  */\n"
     "\texec_control &= ~SECONDARY_EXEC_DESC;\n",
     "\t/* SECONDARY_EXEC_DESC is enabled/disabled on writes to CR4.UMIP,\n"
     "\t * in vmx_set_cr4.  */\n"
     "\texec_control &= ~SECONDARY_EXEC_DESC;\n"
     "\tif (nohv_desc_trap)\n"
     "\t\texec_control |= SECONDARY_EXEC_DESC; /* nohv (i44) */\n",
     "vmx.c sec exec desc")

# ---------------------------------------------------------------- 7. desc trap in vmx_set_cr4
sub1(VMX_C,
     "\t\t\tsecondary_exec_controls_clearbit(vmx, SECONDARY_EXEC_DESC);\n"
     "\t\t}\n"
     "\t}\n"
     "\n"
     "\tvcpu->arch.cr4 = cr4;\n",
     "\t\t\tsecondary_exec_controls_clearbit(vmx, SECONDARY_EXEC_DESC);\n"
     "\t\t}\n"
     "\t}\n"
     "\tif (nohv_desc_trap)\n"
     "\t\tsecondary_exec_controls_setbit(vmx, SECONDARY_EXEC_DESC); /* nohv (i44) */\n"
     "\n"
     "\tvcpu->arch.cr4 = cr4;\n",
     "vmx.c set_cr4 desc trap")

# ---------------------------------------------------------------- 8. handle_desc WARN relax
sub1(VMX_C,
     "\tWARN_ON_ONCE(!kvm_is_cr4_bit_set(vcpu, X86_CR4_UMIP));\n",
     "\tWARN_ON_ONCE(!nohv_desc_trap && !kvm_is_cr4_bit_set(vcpu, X86_CR4_UMIP));\n",
     "vmx.c handle_desc WARN")

# ---------------------------------------------------------------- 9. vmx_vcpu_run live toggle
sub1(VMX_C,
     "\tstruct vcpu_vmx *vmx = to_vmx(vcpu);\n"
     "\tunsigned long cr3, cr4;\n"
     "\n"
     "\t/* Record the guest's net vcpu time for enforced NMI injections. */\n",
     "\tstruct vcpu_vmx *vmx = to_vmx(vcpu);\n"
     "\tunsigned long cr3, cr4;\n"
     "\n"
     "\t/* nohv (i44): live toggle of descriptor-table exiting (default off) */\n"
     "\tif (unlikely(vmx->nohv_desc_state != nohv_desc_trap)) {\n"
     "\t\tif (nohv_desc_trap)\n"
     "\t\t\tsecondary_exec_controls_setbit(vmx, SECONDARY_EXEC_DESC);\n"
     "\t\telse\n"
     "\t\t\tsecondary_exec_controls_clearbit(vmx, SECONDARY_EXEC_DESC);\n"
     "\t\tvmx->nohv_desc_state = nohv_desc_trap;\n"
     "\t}\n"
     "\n"
     "\t/* Record the guest's net vcpu time for enforced NMI injections. */\n",
     "vmx.c vcpu_run desc toggle")

# ---------------------------------------------------------------- 10. handlers
HANDLERS = r'''
/* nohv: VMCALL must raise #UD on a bare-metal-like CPU without hypervisor */
static int nohv_handle_vmcall(struct kvm_vcpu *vcpu)
{
	kvm_queue_exception(vcpu, UD_VECTOR);
	return 1;
}

/* nohv: CPUID exit wrapper - marks nohv_cpuid_seen for the RDTSC clamp and
 * applies the nohv_tf_dbfix single-step #DB workaround. */
static int nohv_handle_cpuid(struct kvm_vcpu *vcpu)
{
	vcpu->arch.nohv_cpuid_seen = 1;
	kvm_emulate_cpuid(vcpu);
	if (unlikely(nohv_tf_dbfix) && (vmx_get_rflags(vcpu) & X86_EFLAGS_TF))
		kvm_queue_exception(vcpu, DB_VECTOR);
	return 1;
}

/* nohv (i112): sequence-aware RDTSC clamp */
static int nohv_handle_rdtsc(struct kvm_vcpu *vcpu)
{
	struct vcpu_vmx *vmx = to_vmx(vcpu);
	u64 real = kvm_read_l1_tsc(vcpu, rdtsc());
	u64 prev_real = vcpu->arch.nohv_last_cpuid_tsc;
	u64 diff = real - prev_real;
	u64 out, step = 0;
	int cseen = (int)vcpu->arch.nohv_cpuid_seen;

	vcpu->arch.nohv_cpuid_seen = 0;
	if (prev_real && real > prev_real && diff < 30000ULL) {
		if (cseen || !vmx->nohv_prev_valid) {
			/*
			 * nohv (i112) rule 1+2: RDTSC..CPUID..RDTSC, or first
			 * exit after a reset (pafish rdtsc_diff, timing_1).
			 */
			step = diff > 500ULL ? 500ULL : diff;
		} else if (diff >= vmx->nohv_prev_diff + nohv_locky_SLOPE &&
			   diff >= nohv_locky_MIN) {
			/*
			 * nohv (i112) rule 3: escalating CPUID-free interval
			 * (CloseHandle half of the Locky sequence).
			 */
			step = diff > nohv_locky_B ? diff - nohv_locky_B : 1ULL;
			if (step < nohv_locky_FLOOR)
				step = nohv_locky_FLOOR;
			if (step > diff)
				step = diff;
		} else {
			/*
			 * nohv (i112) rule 4: everything else keeps the old
			 * cap behaviour (also covers the heap half H ~= A).
			 */
			step = diff > 500ULL ? 500ULL : diff;
		}
		out = vcpu->arch.nohv_last_pmu_val + step;
		vmx->nohv_prev_diff = diff;
		vmx->nohv_prev_valid = 1;
	} else {
		out = real;
		vmx->nohv_prev_diff = 0;
		vmx->nohv_prev_valid = 0;
	}
	/* nohv (i171): advance synthetic APERF/MPERF (0xE8/0xE7) in lockstep
	 * with the clamped TSC delta delivered to the guest. */
	if (out > vcpu->arch.nohv_last_pmu_val) {
		u64 od = out - vcpu->arch.nohv_last_pmu_val;
		vcpu->arch.nohv_mperf_val += od;
		vcpu->arch.nohv_aperf_val += (od * 3ULL) / 4ULL;
	}
	vcpu->arch.nohv_last_pmu_val = out;
	vcpu->arch.nohv_last_cpuid_tsc = real;
	kvm_rax_write(vcpu, (u32)out);
	kvm_rdx_write(vcpu, (u32)(out >> 32));
	skip_emulated_instruction(vcpu);
	if (unlikely(nohv_tf_dbfix) && (vmx_get_rflags(vcpu) & X86_EFLAGS_TF))
		kvm_queue_exception(vcpu, DB_VECTOR);
	return 1;
}

/* nohv: RDTSCP clamp; TSC_AUX comes from the guest MSR (does not clear
 * nohv_cpuid_seen, per i112). */
static int nohv_handle_rdtscp(struct kvm_vcpu *vcpu)
{
	u64 tsc = kvm_read_l1_tsc(vcpu, rdtsc());
	u64 aux = 0;

	kvm_rax_write(vcpu, (u32)tsc);
	kvm_rdx_write(vcpu, (u32)(tsc >> 32));
	if (__kvm_emulate_msr_read(vcpu, MSR_TSC_AUX, &aux) == 0)
		kvm_rcx_write(vcpu, (u32)aux);
	skip_emulated_instruction(vcpu);
	return 1;
}

'''

sub1(VMX_C,
     "static int handle_wrmsr_imm(struct kvm_vcpu *vcpu)\n"
     "{\n"
     "\treturn kvm_emulate_wrmsr_imm(vcpu, vmx_get_exit_qual(vcpu),\n"
     "\t\t\t\t     vmx_get_msr_imm_reg(vcpu));\n"
     "}\n"
     "\n"
     "/*\n"
     " * The exit handlers return 1 if the exit was handled fully and guest execution\n",
     "static int handle_wrmsr_imm(struct kvm_vcpu *vcpu)\n"
     "{\n"
     "\treturn kvm_emulate_wrmsr_imm(vcpu, vmx_get_exit_qual(vcpu),\n"
     "\t\t\t\t     vmx_get_msr_imm_reg(vcpu));\n"
     "}\n"
     + HANDLERS +
     "/*\n"
     " * The exit handlers return 1 if the exit was handled fully and guest execution\n",
     "vmx.c handlers")

# ---------------------------------------------------------------- 11. exit table
sub1(VMX_C,
     "\t[EXIT_REASON_CPUID]                   = kvm_emulate_cpuid,\n",
     "\t[EXIT_REASON_CPUID]                   = nohv_handle_cpuid,\n",
     "vmx.c exit CPUID")

sub1(VMX_C,
     "\t[EXIT_REASON_RDPMC]                   = kvm_emulate_rdpmc,\n",
     "\t[EXIT_REASON_RDPMC]                   = kvm_emulate_rdpmc,\n"
     "\t[EXIT_REASON_RDTSC]                   = nohv_handle_rdtsc,\n"
     "\t[EXIT_REASON_RDTSCP]                  = nohv_handle_rdtscp,\n",
     "vmx.c exit RDTSC/RDTSCP")

sub1(VMX_C,
     "\t[EXIT_REASON_VMCALL]                  = kvm_emulate_hypercall,\n",
     "\t[EXIT_REASON_VMCALL]                  = nohv_handle_vmcall,\n",
     "vmx.c exit VMCALL")

# ---------------------------------------------------------------- 12. CR0.CD -> EPT UC
sub1(VMX_C,
     "\tif (is_mmio)\n"
     "\t\treturn MTRR_TYPE_UNCACHABLE << VMX_EPT_MT_EPTE_SHIFT;\n"
     "\n"
     "\t/* Force WB if ignoring guest PAT */\n",
     "\tif (is_mmio)\n"
     "\t\treturn MTRR_TYPE_UNCACHABLE << VMX_EPT_MT_EPTE_SHIFT;\n"
     "\n"
     "\t/* nohv: honor guest CR0.CD with EPT even without noncoherent DMA */\n"
     "\tif (kvm_read_cr0(vcpu) & X86_CR0_CD)\n"
     "\t\treturn (MTRR_TYPE_UNCACHABLE << VMX_EPT_MT_EPTE_SHIFT) |\n"
     "\t\t       VMX_EPT_IPAT_BIT;\n"
     "\n"
     "\t/* Force WB if ignoring guest PAT */\n",
     "vmx.c get_mt_mask CR0.CD")

# ---------------------------------------------------------------- 13. x86.c HV MSR -> #GP
sub1(X86_C,
     "\tcase HV_X64_MSR_TSC_INVARIANT_CONTROL:\n"
     "\t\treturn kvm_hv_set_msr_common(vcpu, msr, data,\n"
     "\t\t\t\t\t     msr_info->host_initiated);\n",
     "\tcase HV_X64_MSR_TSC_INVARIANT_CONTROL:\n"
     "\t\t/* nohv: guest must see #GP for Hyper-V MSRs */\n"
     "\t\tif (!msr_info->host_initiated)\n"
     "\t\t\treturn 1;\n"
     "\t\treturn kvm_hv_set_msr_common(vcpu, msr, data,\n"
     "\t\t\t\t\t     msr_info->host_initiated);\n",
     "x86.c HV set #GP")

sub1(X86_C,
     "\tcase HV_X64_MSR_TSC_INVARIANT_CONTROL:\n"
     "\t\treturn kvm_hv_get_msr_common(vcpu,\n"
     "\t\t\t\t\t     msr_info->index, &msr_info->data,\n"
     "\t\t\t\t\t     msr_info->host_initiated);\n",
     "\tcase HV_X64_MSR_TSC_INVARIANT_CONTROL:\n"
     "\t\t/* nohv: guest must see #GP for Hyper-V MSRs */\n"
     "\t\tif (!msr_info->host_initiated)\n"
     "\t\t\treturn 1;\n"
     "\t\treturn kvm_hv_get_msr_common(vcpu,\n"
     "\t\t\t\t\t     msr_info->index, &msr_info->data,\n"
     "\t\t\t\t\t     msr_info->host_initiated);\n",
     "x86.c HV get #GP")

# ---------------------------------------------------------------- 14. x86.c SMI/MPERF/APERF
sub1(X86_C,
     "\tcase MSR_SMI_COUNT:\n"
     "\t\tif (!msr_info->host_initiated)\n"
     "\t\t\treturn 1;\n"
     "\t\tvcpu->arch.smi_count = data;\n"
     "\t\tbreak;\n",
     "\tcase MSR_SMI_COUNT:\n"
     "\t\tif (!msr_info->host_initiated)\n"
     "\t\t\treturn 1;\n"
     "\t\tvcpu->arch.smi_count = data;\n"
     "\t\tbreak;\n"
     "\tcase MSR_IA32_MPERF:\t/* 0xE7 */\n"
     "\tcase MSR_IA32_APERF:\t/* 0xE8 */\n"
     "\t\t/* nohv (i171): guest writes stay intercepted -> #GP */\n"
     "\t\tif (!msr_info->host_initiated)\n"
     "\t\t\treturn 1;\n"
     "\t\tbreak;\n",
     "x86.c set MPERF/APERF")

sub1(X86_C,
     "\tcase MSR_SMI_COUNT:\n"
     "\t\tmsr_info->data = vcpu->arch.smi_count;\n"
     "\t\tbreak;\n",
     "\tcase MSR_SMI_COUNT: {\t/* 0x34 */\n"
     "\t\t/* nohv (i171): host MSR_SMI_COUNT value (vmx passes reads\n"
     "\t\t * through natively; this covers host_initiated/fallback). */\n"
     "\t\tu64 v = 0;\n"
     "\t\tif (rdmsrq_safe(MSR_SMI_COUNT, &v))\n"
     "\t\t\treturn 1;\n"
     "\t\tmsr_info->data = v;\n"
     "\t\tbreak;\n"
     "\t}\n"
     "\tcase MSR_IA32_MPERF:\t/* 0xE7 */\n"
     "\t\t/* nohv (i171): synthetic MPERF, tick 48 per read so the\n"
     "\t\t * RDMSR;CPUID;RDMSR delta is 10 < delta <= 500. */\n"
     "\t\tvcpu->arch.nohv_mperf_val += 48ULL;\n"
     "\t\tmsr_info->data = vcpu->arch.nohv_mperf_val;\n"
     "\t\tbreak;\n"
     "\tcase MSR_IA32_APERF:\t/* 0xE8 */\n"
     "\t\t/* nohv (i171): synthetic APERF (tick 40 per read) */\n"
     "\t\tvcpu->arch.nohv_aperf_val += 40ULL;\n"
     "\t\tmsr_info->data = vcpu->arch.nohv_aperf_val;\n"
     "\t\tbreak;\n",
     "x86.c get SMI/MPERF/APERF")

# ---------------------------------------------------------------- 15. x86.c CR0.CD zap
sub1(X86_C,
     "\tif ((cr0 ^ old_cr0) & KVM_MMU_CR0_ROLE_BITS)\n"
     "\t\tkvm_mmu_reset_context(vcpu);\n"
     "}\n"
     "EXPORT_SYMBOL_FOR_KVM_INTERNAL(kvm_post_set_cr0);\n",
     "\tif ((cr0 ^ old_cr0) & KVM_MMU_CR0_ROLE_BITS)\n"
     "\t\tkvm_mmu_reset_context(vcpu);\n"
     "\n"
     "\t/* nohv: CR0.CD forces EPT UC via vmx_get_mt_mask; zap on change\n"
     "\t * (KVM_MMU_CR0_ROLE_BITS does not include CR0.CD in 7.0). */\n"
     "\tif ((cr0 ^ old_cr0) & X86_CR0_CD)\n"
     "\t\tkvm_zap_gfn_range(vcpu->kvm, 0, ~0ULL);\n"
     "}\n"
     "EXPORT_SYMBOL_FOR_KVM_INTERNAL(kvm_post_set_cr0);\n",
     "x86.c post_set_cr0 CD zap")

# ---------------------------------------------------------------- 16. x86.c cpuid rewind
REWIND = r'''
/*
 * nohv: adaptive CPUID TSC rewind - called from kvm_emulate_cpuid() so the
 * guest-visible PMU fixed counters do not advance across CPUID (matches the
 * RDTSC clamp view).  Ported from the 3.10 nohv patch set.
 */
void kvm_nohv_cpuid_rewind(struct kvm_vcpu *vcpu)
{
	int i;

	for (i = 0; i < vcpu->arch.pmu.nr_arch_fixed_counters; i++) {
		struct kvm_pmc *pmc = &vcpu->arch.pmu.fixed_counters[i];
		u64 cur, lr;

		if (!pmc->perf_event)
			continue;
		cur = pmc_read_counter(pmc);
		lr = vcpu->arch.nohv_last_pmu_read;
		if (lr && cur > lr && (cur - lr) < 100000ULL)
			pmc->counter += (s64)(lr - 600 - cur);
		else
			pmc->counter -= 1400;
	}
}

'''
sub1(X86_C,
     "EXPORT_SYMBOL_FOR_KVM_INTERNAL(kvm_read_l1_tsc);\n"
     "\n"
     "u64 kvm_calc_nested_tsc_offset(u64 l1_offset, u64 l2_offset, u64 l2_multiplier)\n",
     "EXPORT_SYMBOL_FOR_KVM_INTERNAL(kvm_read_l1_tsc);\n"
     + REWIND +
     "u64 kvm_calc_nested_tsc_offset(u64 l1_offset, u64 l2_offset, u64 l2_multiplier)\n",
     "x86.c cpuid rewind")

# ---------------------------------------------------------------- 17. cpuid.c call
sub1(CPUID_C,
     "int kvm_emulate_cpuid(struct kvm_vcpu *vcpu)\n"
     "{\n"
     "\tu32 eax, ebx, ecx, edx;\n"
     "\n"
     "\tif (cpuid_fault_enabled(vcpu) && !kvm_require_cpl(vcpu, 0))\n"
     "\t\treturn 1;\n"
     "\n"
     "\teax = kvm_rax_read(vcpu);\n"
     "\tecx = kvm_rcx_read(vcpu);\n"
     "\tkvm_cpuid(vcpu, &eax, &ebx, &ecx, &edx, false);\n"
     "\tkvm_rax_write(vcpu, eax);\n"
     "\tkvm_rbx_write(vcpu, ebx);\n"
     "\tkvm_rcx_write(vcpu, ecx);\n"
     "\tkvm_rdx_write(vcpu, edx);\n"
     "\treturn kvm_skip_emulated_instruction(vcpu);\n"
     "}\n"
     "EXPORT_SYMBOL_FOR_KVM_INTERNAL(kvm_emulate_cpuid);\n",
     "int kvm_emulate_cpuid(struct kvm_vcpu *vcpu)\n"
     "{\n"
     "\tu32 eax, ebx, ecx, edx;\n"
     "\tint r;\n"
     "\n"
     "\tif (cpuid_fault_enabled(vcpu) && !kvm_require_cpl(vcpu, 0))\n"
     "\t\treturn 1;\n"
     "\n"
     "\teax = kvm_rax_read(vcpu);\n"
     "\tecx = kvm_rcx_read(vcpu);\n"
     "\tkvm_cpuid(vcpu, &eax, &ebx, &ecx, &edx, false);\n"
     "\tkvm_rax_write(vcpu, eax);\n"
     "\tkvm_rbx_write(vcpu, ebx);\n"
     "\tkvm_rcx_write(vcpu, ecx);\n"
     "\tkvm_rdx_write(vcpu, edx);\n"
     "\tr = kvm_skip_emulated_instruction(vcpu);\n"
     "\tkvm_nohv_cpuid_rewind(vcpu);\n"
     "\treturn r;\n"
     "}\n"
     "EXPORT_SYMBOL_FOR_KVM_INTERNAL(kvm_emulate_cpuid);\n",
     "cpuid.c rewind call")

# ---------------------------------------------------------------- 18. pmu.c record read
sub1(PMU_C,
     "\tdefault:\n"
     "\t\treturn kvm_pmu_call(get_msr)(vcpu, msr_info);\n"
     "\t}\n"
     "\n"
     "\treturn 0;\n"
     "}\n"
     "\n"
     "int kvm_pmu_set_msr(struct kvm_vcpu *vcpu, struct msr_data *msr_info)\n",
     "\tdefault: {\n"
     "\t\tint r = kvm_pmu_call(get_msr)(vcpu, msr_info);\n"
     "\n"
     "\t\tif (!r)\n"
     "\t\t\tvcpu->arch.nohv_last_pmu_read = msr_info->data;\n"
     "\t\treturn r;\n"
     "\t}\n"
     "\t}\n"
     "\n"
     "\treturn 0;\n"
     "}\n"
     "\n"
     "int kvm_pmu_set_msr(struct kvm_vcpu *vcpu, struct msr_data *msr_info)\n",
     "pmu.c record pmu read")

# ---------------------------------------------------------------- check + write
print('all %d anchors OK' % len(log))
for l in log:
    print('  ok:', l)

if DRY:
    for rel in files:
        print('%-45s %d -> %d bytes' % (rel, len(orig[rel]), len(files[rel])))
    print('dry-run only; nothing written')
    sys.exit(0)

for rel in files:
    if files[rel] != orig[rel]:
        open(os.path.join(ROOT, rel), 'w', encoding='utf-8').write(files[rel])
        print('wrote', rel)
sys.exit(0)
