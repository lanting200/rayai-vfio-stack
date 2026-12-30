# ul_detect 全量 72 项 × 9 轮 逐项状态矩阵（P=Pass / W=Warn / E=Exposed）

数据源：tasks/11/i2957、i2977、i3067、i3078 报告的 findings（`?` = R3-only 30 项跑不含该 Ring-0 项）。

| item | max | base 63.59 | rdtscp 75.17 | clampfix 92.13 | clampfix 92.50 | R3-only 84.29 | xsave 95.65 | xsave 95.65b | EBX8 92.50 | EBX8 shot 91.20 |
|---|---:|---|---|---|---|---|---|---|---|---|
| `cpuid_40000001_anomaly` | 2.1 | P | P | P | P | P | P | P | P | P |
| `cpuid_cet_stripped` | 2.1 | P | P | P | P | P | P | P | P | P |
| `cpuid_underlens_leaves` | 2.8 | P | P | P | P | P | P | P | P | P |
| `seh_and_antidebug` | 0.81 | W | W | W | W | W | P | P | W | W |
| `cpuid_vmi_timing_channel` | 0.93 | P | P | P | P | P | P | P | P | P |
| `rdtscp_cpuid_latency` | 3.06 | E | P | P | P | P | P | P | P | P |
| `cpuid_uncached_0d_0b_ratio` | 0.62 | P | P | P | P | P | P | P | P | P |
| `cpuid_cold_leaf_sweep` | 0.62 | P | P | P | P | P | P | P | P | P |
| `cpuid_hv_extended_latency` | 0.62 | W | P | P | P | P | P | P | P | P |
| `korkin_10x_cpuid_stats` | 1.85 | E | P | P | P | P | P | P | P | P |
| `smp_dual_core_counter` | 1.85 | E | E | E | E | E | E | E | E | E |
| `microarch_tlb_rsb` | 0.84 | P | P | P | P | P | P | P | P | P |
| `r3_tf_singlestep_cpuid` | 1.21 | P | P | P | P | P | P | P | P | P |
| `r3_movss_shadow_cpuid` | 0.81 | P | P | P | P | P | P | P | P | P |
| `r3_hw_bp_cpuid` | 0.81 | P | P | P | P | P | P | P | P | P |
| `r3_prefix_and_umip` | 0.81 | P | P | P | P | P | P | P | P | P |
| `r3_multicore_cpuid_coherency` | 0.81 | P | P | P | P | P | P | P | P | P |
| `r3_cpuid_prefix_edge` | 0.81 | E | E | E | E | E | P | P | E | E |
| `r3_multicore_cpuid_contention` | 0.92 | P | E | W | P | E | P | P | P | W |
| `r3_kuser_clock_audit` | 0.62 | P | P | P | P | P | P | P | P | P |
| `r3_active_vmi_canary` | 0.84 | E | P | P | P | P | P | P | P | P |
| `multiclock_consistency` | 0.62 | P | P | P | P | P | P | P | P | P |
| `smbios_vm_strings` | 0.81 | P | P | P | P | P | P | P | P | P |
| `mac_oui_vm` | 0.32 | P | P | P | P | P | P | P | P | P |
| `r3_smbios_ram_gap` | 1.22 | P | P | P | P | P | P | P | P | P |
| `hardware_profile` | 0.81 | P | P | P | P | P | P | P | P | P |
| `r3_vanguard_platform_audit` | 2.84 | W | W | W | W | W | W | W | W | W |
| `os_security_state` | 0.32 | P | P | P | P | P | P | P | P | P |
| `underlens_process_scan` | 2.0 | P | P | P | P | P | P | P | P | P |
| `underlens_usb_media_scan` | 3.0 | P | P | P | P | P | P | P | P | P |
| `r0_vmx_msr_fingerprint` | 1.47 | P | P | P | P | ? | P | P | P | P |
| `r0_msr_intercept_timing` | 0.93 | E | E | P | P | ? | P | P | P | P |
| `r0_cr_shadow_writeback` | 0.93 | E | P | P | P | ? | P | P | P | P |
| `r0_priv_insn_semantics` | 1.21 | E | E | E | E | ? | P | P | E | E |
| `r0_vmcall_timing` | 1.85 | P | P | P | P | ? | P | P | P | P |
| `r0_cli_cpuid_timing` | 1.85 | E | P | P | P | ? | P | P | P | P |
| `r0_aperf_mperf_ratio` | 0.62 | P | P | P | P | ? | P | P | P | P |
| `r0_modules_and_acpi` | 0.41 | P | P | P | P | ? | P | P | P | P |
| `r0_wbinvd_tlb_timing` | 0.62 | E | E | P | P | ? | P | P | P | P |
| `r0_xcore_tsc_skew` | 0.62 | E | E | E | E | ? | E | E | E | E |
| `r0_pmu_inst_retired` | 0.92 | P | P | P | P | ? | P | P | P | P |
| `r0_ept_ad_write_trap` | 0.84 | P | P | P | P | ? | P | P | P | P |
| `r0_debugctl_dr7_cr8_pat` | 0.62 | E | E | P | P | ? | P | P | P | P |
| `r0_phys_mem_ranges` | 0.81 | P | P | P | P | ? | P | P | P | P |
| `r0_lbr_leak` | 1.21 | P | P | P | P | ? | P | P | P | P |
| `r0_dr_db_fidelity` | 0.81 | E | E | P | P | ? | P | P | P | P |
| `r0_syscall_msr_swapgs` | 0.62 | E | E | P | P | ? | P | P | P | P |
| `r0_ept_split_jitter` | 0.84 | P | E | P | P | ? | P | P | P | P |
| `r0_apic_timer_jitter` | 1.85 | E | E | P | P | ? | P | P | P | P |
| `r0_self_ratio_vmcall_cpuid` | 2.31 | P | P | P | P | ? | P | P | P | P |
| `r0_diff_wrmsr_antifastpath` | 2.77 | E | E | P | P | ? | P | P | P | P |
| `r0_reserved_msr_gp_matrix` | 1.21 | P | P | P | P | ? | P | P | P | P |
| `r0_vmx_boundary_xcore_cpuid` | 0.81 | E | E | E | E | ? | P | P | E | E |
| `r0_aperf_uncached_exit` | 0.62 | P | P | P | P | ? | P | P | P | P |
| `r0_pmu_root_freeze_channel` | 3.26 | P | P | P | P | ? | P | P | P | P |
| `r0_l1d_cache_eviction` | 1.68 | P | P | P | P | ? | P | P | P | P |
| `r0_ipi_and_nmi_audit` | 0.92 | W | W | W | W | ? | W | W | W | W |
| `r0_multicore_exit_contention` | 1.66 | P | P | P | P | ? | P | P | P | P |
| `r0_ept_split_tlb_xom` | 1.85 | E | P | P | P | ? | P | P | P | P |
| `r0_hw_timers_pm_hpet` | 0.93 | E | E | P | P | ? | P | P | P | E |
| `r0_mtrr_top_ram_edge` | 1.46 | E | E | P | P | ? | P | P | P | P |
| `r0_priv_gp_boundary_matrix` | 1.21 | P | P | P | P | ? | P | P | P | P |
| `r0_stlb_btb_eviction` | 1.26 | P | P | P | P | ? | P | P | P | P |
| `r0_active_vmi_stress` | 1.85 | E | E | P | P | ? | P | P | P | P |
| `r0_nmi_delivery_audit` | 1.39 | P | P | P | P | ? | P | P | P | P |
| `r0_valid_vmcall_antifastpath` | 2.55 | P | P | P | P | ? | P | P | P | P |
| `r0_x2apic_and_cstar_antifastpath` | 2.55 | E | E | P | P | ? | P | P | P | P |
| `r0_below4g_arena_and_pmu_p7` | 0.93 | W | E | W | W | ? | W | W | W | W |
| `r0_p8_cold_vmcall_cliff` | 2.9 | P | P | P | P | ? | P | P | P | P |
| `r0_p8_wrmsr_if1_3val` | 3.27 | E | P | P | P | ? | P | P | P | P |
| `r0_p8_hvcall_matrix` | 2.9 | P | P | P | P | ? | P | P | P | P |
| `r0_p8_x2apic_cachebust` | 2.9 | P | P | P | P | ? | P | P | P | P |

## 图例/合计

- base 63.59：P44 / W5 / E23（i2957 修前基线）
- rdtscp 75.17：P50 / W3 / E19（i2957 RDTSCP clamp）
- clampfix 92.13 / 92.50：P62/W5/E5 与 P63/W4/E5（i2977 三轮 88.67/92.13/92.50）
- R3-only 84.29：P25 / W2 / E3（30 项，非管理员只跑 Ring-3）
- xsave 95.65 / 95.65b：P67/W3/E2（i3067 五轮 90.91/95.65/95.65/94.73/94.72）
- EBX8 92.50 / shot 91.20：P63/W4/E5 与 P61/W5/E6（i3078 三轮 87.37/92.50/91.58 + 截图轮 91.20；无 xsave）
