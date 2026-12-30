# screenshots MANIFEST (i3085 screenshot evidence)

- generated_at: 2026-12-30T21:38:41
- directory: `screenshots`
- report search dirs: `screenshots`, `screenshots`, `screenshots/win`
- counts: screenshots=9 paired_with_report=9 unpaired=0 reports_found=9

## 1. 截图总表 (summary)

| # | 文件 | 字节 | 尺寸 | sha256 (full) | 方式 | 轮次/label | total | grade | 配对 JSON | 配对 MD |
|---|---|---:|---|---|---|---|---:|---|---|---|
| 1 | `ul_final_20261230_200507.png` | 65141 | 1280x800 | `f8c6bb1873935863e656aa2aad28afa87c6c56b5927daaba85d7d890a9f74939` | way_a_guest_copyfromscreen | `i3119_combo_2` | 95.28 | S | `ul_report_i3119_combo_2.json` | `ul_report_i3119_combo_2.md` |
| 2 | `ul_final_20261230_175436.png` | 528962 | 1280x800 | `e1a7e928855936107536424d8492b312a361a185d8848a67da068b9e8a2cf1fa` | way_a_guest_copyfromscreen | `i3078_shot` | 91.2 | S | `ul_report_i3078_shot.json` | `ul_report_i3078_shot.md` |
| 3 | `ul_final_20261230_200456.png` | 66117 | 1280x800 | `5201989d234107be6c70b47cfe469906d7cc20c39d2aab6d028d9d2f04e6793c` | WayA_CopyFromScreen | `i3119_combo_1` | 90.53 | S | `ul_report_i3119_combo_1.json` | `ul_report_i3119_combo_1.md` |
| 4 | `ul_final_20261230_200517.png` | 66194 | 1280x800 | `b4f8c893e488d14ae112bdcd9a12d2af330c95d35f6686718332f8299e2c2150` | WayA_CopyFromScreen | `i3119_combo_3` | 94.35 | S | `ul_report_i3119_combo_3.json` | `ul_report_i3119_combo_3.md` |
| 5 | `ul_final_20261230_200700.png` | 65223 | 1280x800 | `0d2ed393a106f8e6c37974e0833aa23b5516f5d5a9129088ba2fe7bca6c7cfae` | WayA_CopyFromScreen | `i3119_combo_4` | 94.72 | S | `ul_report_i3119_combo_4.json` | `ul_report_i3119_combo_4.md` |
| 6 | `ul_final_20261230_200710.png` | 79998 | 1280x800 | `0781c305628602451e2f35ee9864629ab74bda4d3594332ccd820f51b097220b` | WayA_CopyFromScreen | `i3119_combo_5` | 95.28 | S | `ul_report_i3119_combo_5.json` | `ul_report_i3119_combo_5.md` |
| 7 | `ul_final_20261230_211141.png` | 63069 | 1280x800 | `05753d64f4f722d1c6f6b0641824222b005e6e29373619df41468c9db0f35d90` | WayA_CopyFromScreen | `i3164_combo_1` | 95.65 | S | `ul_report_i3164_combo_1.json` | `ul_report_i3164_combo_1.md` |
| 8 | `ul_final_20261230_211152.png` | 65116 | 1280x800 | `95a61d6cb6d1c45bc6ca7fb1bcf306f97cd88b8b1be9ceaa52a141508d001c9a` | WayA_CopyFromScreen | `i3164_combo_2` | 94.73 | S | `ul_report_i3164_combo_2.json` | `ul_report_i3164_combo_2.md` |
| 9 | `ul_final_20261230_211202.png` | 65107 | 1280x800 | `a1ee4027ebd7742b04724d84d4089b8f89ff4ec8ef63194e0602d8d7be98cc68` | WayA_CopyFromScreen | `i3164_combo_3` | 95.28 | S | `ul_report_i3164_combo_3.json` | `ul_report_i3164_combo_3.md` |

## 2. 各截图明细（≥8 项扣分/差异 + 报告配对）

### 2.1 `ul_final_20261230_200507.png`

- file: `ul_final_20261230_200507.png` bytes=65141 dim=1280x800 sha256=`f8c6bb1873935863e656aa2aad28afa87c6c56b5927daaba85d7d890a9f74939`
- capture: method=way_a_guest_copyfromscreen mode=- captured_at=- qemu_pid=- qemu_exe_sha256=-
- round: label=`i3119_combo_2` report_timestamp=`2026-12-30T20:05:08` total=**95.28** grade=**S** findings=72 (PASS=66 WARN=4 EXPOSED=2)
- paired json: `ul_report_i3119_combo_2.json` bytes=24841 sha256=`29d6354801c0287db28806b68818343810bb0f8c6a91c29ff3a27f7460100a4d`
- paired md:   `ul_report_i3119_combo_2.md` bytes=26787 sha256=`d753d3df74a353a7824dce937ca6035fd969b22e120af399c9cf21bce2805577`
- 扣分/最低分项 (8 项；全部非 PASS 优先，不足 8 项以最低分 PASS 补齐):

  | id | severity | score / max | 扣分 | detail |
  |---|---|---:|---:|---|
  | `smp_dual_core_counter` | EXPOSED | 0.00 / 1.85 | -1.85 | cpuid_ticks=140326 nop_ticks=93 ratio=1508.88 |
  | `r3_vanguard_platform_audit` | WARN | 1.70 / 2.84 | -1.14 | ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager) |
  | `r0_xcore_tsc_skew` | EXPOSED | 0.00 / 0.62 | -0.62 | cpus=36 ipi_skew=2049239992 backward=28 hop_min=69500403 hop_max=1756458880 |
  | `r0_below4g_arena_and_pmu_p7` | WARN | 0.56 / 0.93 | -0.37 | b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.026[1.00x]) |
  | `r0_ipi_and_nmi_audit` | WARN | 0.55 / 0.92 | -0.37 | ipi_rtt(min/p50/p95/max)=241945/270287/547919/1392625 nmi_reg=1 hal_send_nmi=1 nmi_obs=0 |
  | `r3_multicore_cpuid_contention` | WARN | 0.55 / 0.92 | -0.37 | threads=8 solo=3215 contend_p50=3051 contend_max=9798 max/solo=3.05x |
  | `cpuid_40000001_anomaly` | PASS | 2.10 / 2.10 | +0.00 | hv_present=0 hv_vendor=none leaf_40000001_eax=0x00000003 |
  | `cpuid_cet_stripped` | PASS | 2.10 / 2.10 | +0.00 | family=6 model=0x2c cet_ss=0 cet_ibt=0 cet_sss=0 xsave_cet_u=0 xsave_cet_s=0 waitpkg=0 |

- 与上一轮差异 (prev=`i3119_combo_1` total=90.53 grade=S → cur=`i3119_combo_2` total=95.28 grade=S): 3 项变化

  | id | prev (sev, score) | cur (sev, score) |
  |---|---|---|
  | `r0_below4g_arena_and_pmu_p7` | ('EXPOSED', 0.0) | ('WARN', 0.56) |
  | `r0_hw_timers_pm_hpet` | ('EXPOSED', 0.0) | ('PASS', 0.93) |
  | `r0_pmu_root_freeze_channel` | ('EXPOSED', 0.0) | ('PASS', 3.26) |

### 2.2 `ul_final_20261230_175436.png`

- file: `ul_final_20261230_175436.png` bytes=528962 dim=1280x800 sha256=`e1a7e928855936107536424d8492b312a361a185d8848a67da068b9e8a2cf1fa`
- capture: method=way_a_guest_copyfromscreen mode=guest_scheduled_task_rayai_i3078_shot (pid=6592 sess=1, user=DESKTOP-7K2M4Q\rayai) captured_at=2026-12-30T17:54:36+08:00 qemu_pid=3007250 qemu_exe_sha256=0cbd02babb83cc4674e6adcfe27fd0c16d24a3da15eba8d5bf3031f2ed950c0c
- round: label=`i3078_shot` report_timestamp=`2026-12-30T17:54:36` total=**91.2** grade=**S** findings=72 (PASS=61 WARN=5 EXPOSED=6)
- paired json: `ul_report_i3078_shot.json` bytes=24856 sha256=`4da32da498ec7f9e0aed0c49aed50e87192e95639a3ddf8cd78e2ab06a865e21`
- paired md:   `ul_report_i3078_shot.md` bytes=27932 sha256=`ae4be58368e7fe80d6b879004bfe377c119026aab571725ff4780d7ca288a656`
- 扣分/最低分项 (11 项；全部非 PASS 优先，不足 8 项以最低分 PASS 补齐):

  | id | severity | score / max | 扣分 | detail |
  |---|---|---:|---:|---|
  | `smp_dual_core_counter` | EXPOSED | 0.00 / 1.85 | -1.85 | cpuid_ticks=147527 nop_ticks=99 ratio=1490.17 |
  | `r0_priv_insn_semantics` | EXPOSED | 0.00 / 1.21 | -1.21 | getsec=0xc000001d(200) vmxon=0xc000001d(200) xsetbv=0xc000001d r0_diag=0x00000001 r0_vmi=0x00000001 |
  | `r3_vanguard_platform_audit` | WARN | 1.70 / 2.84 | -1.14 | ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager) |
  | `r0_hw_timers_pm_hpet` | EXPOSED | 0.00 / 0.93 | -0.93 | pm(port=0x608 rd=200 khz=182145 err=0.33%) hpet(ok=1 rd=200 khz=2585656 err=1314.85%) qpc_khz=182751 |
  | `r0_vmx_boundary_xcore_cpuid` | EXPOSED | 0.00 / 0.81 | -0.81 | vmrd=0xc000001d vmwr=0xc000001d vmclr=0xc000001d invept=0xc000001d lock_cpuid=0xc000001d xcore_apic=8/8(mis=0) xcr0_sz=0/0 |
  | `r3_cpuid_prefix_edge` | EXPOSED | 0.00 / 0.81 | -0.81 | rep_cpuid_exc=0x0 match=1 xgetbv2_exc=0xc000001d |
  | `r0_xcore_tsc_skew` | EXPOSED | 0.00 / 0.62 | -0.62 | cpus=36 ipi_skew=3218793533 backward=34 hop_min=1161537032 hop_max=2846662182 |
  | `r0_below4g_arena_and_pmu_p7` | WARN | 0.56 / 0.93 | -0.37 | b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.004[1.00x]) |
  | `r0_ipi_and_nmi_audit` | WARN | 0.55 / 0.92 | -0.37 | ipi_rtt(min/p50/p95/max)=185120/258014/555325/1572089 nmi_reg=1 hal_send_nmi=1 nmi_obs=0 |
  | `r3_multicore_cpuid_contention` | WARN | 0.55 / 0.92 | -0.37 | threads=8 solo=2635 contend_p50=6067 contend_max=9520 max/solo=3.61x |
  | `seh_and_antidebug` | WARN | 0.49 / 0.81 | -0.32 | xsetbv_exc=0xc000001d ud2_exc=0xc000001d ntdll_clean=1 peb_dbg=0 ntglobal=0x0 |

- 与上一轮差异: (本目录内无更早的已配对轮次；首个配对轮)

### 2.3 `ul_final_20261230_200456.png`

- file: `ul_final_20261230_200456.png` bytes=66117 dim=1280x800 sha256=`5201989d234107be6c70b47cfe469906d7cc20c39d2aab6d028d9d2f04e6793c`
- capture: method=WayA_CopyFromScreen mode=Launch captured_at=2026-12-30T20:05:03.4450757+08:00 qemu_pid=- qemu_exe_sha256=-
- round: label=`i3119_combo_1` report_timestamp=`2026-12-30T20:04:57` total=**90.53** grade=**S** findings=72 (PASS=64 WARN=3 EXPOSED=5)
- paired json: `ul_report_i3119_combo_1.json` bytes=24882 sha256=`46f56d3e255b1895d18989cda7a700f076b4807e659e4e98a8f782565b1ace5c`
- paired md:   `ul_report_i3119_combo_1.md` bytes=27357 sha256=`3aa38ee8c5bedab8dfb8add1d324a145a1b6f481f1bd2d3850dd8f3e917dc254`
- 扣分/最低分项 (8 项；全部非 PASS 优先，不足 8 项以最低分 PASS 补齐):

  | id | severity | score / max | 扣分 | detail |
  |---|---|---:|---:|---|
  | `r0_pmu_root_freeze_channel` | EXPOSED | 0.00 / 3.26 | -3.26 | en=1 ref/tsc(nop=0.004 cp0=958140927.966 vmc=0.000 dwr=28.980) vmc/cp0=1.00x dwr/cp0=0.00x dInst(cp0/vmc/dwr)=281474976599424/0/319 |
  | `smp_dual_core_counter` | EXPOSED | 0.00 / 1.85 | -1.85 | cpuid_ticks=157097 nop_ticks=69 ratio=2276.77 |
  | `r3_vanguard_platform_audit` | WARN | 1.70 / 2.84 | -1.14 | ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager) |
  | `r0_below4g_arena_and_pmu_p7` | EXPOSED | 0.00 / 0.93 | -0.93 | b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.005[0.00x]) |
  | `r0_hw_timers_pm_hpet` | EXPOSED | 0.00 / 0.93 | -0.93 | pm(port=0x608 rd=200 khz=136886 err=12.24%) hpet(ok=1 rd=200 khz=155814 err=0.10%) qpc_khz=155974 |
  | `r0_xcore_tsc_skew` | EXPOSED | 0.00 / 0.62 | -0.62 | cpus=36 ipi_skew=2049240307 backward=28 hop_min=69565468 hop_max=1756662872 |
  | `r0_ipi_and_nmi_audit` | WARN | 0.55 / 0.92 | -0.37 | ipi_rtt(min/p50/p95/max)=188572/268284/629703/1580966 nmi_reg=1 hal_send_nmi=1 nmi_obs=0 |
  | `r3_multicore_cpuid_contention` | WARN | 0.55 / 0.92 | -0.37 | threads=8 solo=3037 contend_p50=4115 contend_max=10136 max/solo=3.34x |

- 与上一轮差异 (prev=`i3078_shot` total=91.2 grade=S → cur=`i3119_combo_1` total=90.53 grade=S): 6 项变化

  | id | prev (sev, score) | cur (sev, score) |
  |---|---|---|
  | `r0_below4g_arena_and_pmu_p7` | ('WARN', 0.56) | ('EXPOSED', 0.0) |
  | `r0_pmu_root_freeze_channel` | ('PASS', 3.26) | ('EXPOSED', 0.0) |
  | `r0_priv_insn_semantics` | ('EXPOSED', 0.0) | ('PASS', 1.21) |
  | `r0_vmx_boundary_xcore_cpuid` | ('EXPOSED', 0.0) | ('PASS', 0.81) |
  | `r3_cpuid_prefix_edge` | ('EXPOSED', 0.0) | ('PASS', 0.81) |
  | `seh_and_antidebug` | ('WARN', 0.49) | ('PASS', 0.81) |

### 2.4 `ul_final_20261230_200517.png`

- file: `ul_final_20261230_200517.png` bytes=66194 dim=1280x800 sha256=`b4f8c893e488d14ae112bdcd9a12d2af330c95d35f6686718332f8299e2c2150`
- capture: method=WayA_CopyFromScreen mode=Launch captured_at=2026-12-30T20:05:23.2543304+08:00 qemu_pid=- qemu_exe_sha256=-
- round: label=`i3119_combo_3` report_timestamp=`2026-12-30T20:05:18` total=**94.35** grade=**S** findings=72 (PASS=65 WARN=4 EXPOSED=3)
- paired json: `ul_report_i3119_combo_3.json` bytes=24877 sha256=`68e9c3bbe52122ef4525d3d1306fcfba20a52e578ddba0216d407787833c8806`
- paired md:   `ul_report_i3119_combo_3.md` bytes=27047 sha256=`1049e8248c1eadffb503fddfad62cddec8d09a64ead0937f86e44e11b023bf19`
- 扣分/最低分项 (8 项；全部非 PASS 优先，不足 8 项以最低分 PASS 补齐):

  | id | severity | score / max | 扣分 | detail |
  |---|---|---:|---:|---|
  | `smp_dual_core_counter` | EXPOSED | 0.00 / 1.85 | -1.85 | cpuid_ticks=140883 nop_ticks=102 ratio=1381.21 |
  | `r3_vanguard_platform_audit` | WARN | 1.70 / 2.84 | -1.14 | ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager) |
  | `r0_hw_timers_pm_hpet` | EXPOSED | 0.00 / 0.93 | -0.93 | pm(port=0x608 rd=200 khz=173101 err=9.33%) hpet(ok=1 rd=200 khz=2525024 err=1494.77%) qpc_khz=158332 |
  | `r0_xcore_tsc_skew` | EXPOSED | 0.00 / 0.62 | -0.62 | cpus=36 ipi_skew=2049232171 backward=28 hop_min=69596203 hop_max=1756632785 |
  | `r0_below4g_arena_and_pmu_p7` | WARN | 0.56 / 0.93 | -0.37 | b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.022[1.00x]) |
  | `r0_ipi_and_nmi_audit` | WARN | 0.55 / 0.92 | -0.37 | ipi_rtt(min/p50/p95/max)=165790/260642/985621/9757237 nmi_reg=1 hal_send_nmi=1 nmi_obs=0 |
  | `r3_multicore_cpuid_contention` | WARN | 0.55 / 0.92 | -0.37 | threads=8 solo=2884 contend_p50=2609 contend_max=9252 max/solo=3.21x |
  | `cpuid_40000001_anomaly` | PASS | 2.10 / 2.10 | +0.00 | hv_present=0 hv_vendor=none leaf_40000001_eax=0x00000003 |

- 与上一轮差异 (prev=`i3119_combo_2` total=95.28 grade=S → cur=`i3119_combo_3` total=94.35 grade=S): 1 项变化

  | id | prev (sev, score) | cur (sev, score) |
  |---|---|---|
  | `r0_hw_timers_pm_hpet` | ('PASS', 0.93) | ('EXPOSED', 0.0) |

### 2.5 `ul_final_20261230_200700.png`

- file: `ul_final_20261230_200700.png` bytes=65223 dim=1280x800 sha256=`0d2ed393a106f8e6c37974e0833aa23b5516f5d5a9129088ba2fe7bca6c7cfae`
- capture: method=WayA_CopyFromScreen mode=Launch captured_at=2026-12-30T20:07:06.2396316+08:00 qemu_pid=- qemu_exe_sha256=-
- round: label=`i3119_combo_4` report_timestamp=`2026-12-30T20:07:01` total=**94.72** grade=**S** findings=72 (PASS=66 WARN=3 EXPOSED=3)
- paired json: `ul_report_i3119_combo_4.json` bytes=24873 sha256=`47f2bc36f4eef674c66d610fbc4d81642b6e1f7ee7448ac5abc89f51f65a4fe9`
- paired md:   `ul_report_i3119_combo_4.md` bytes=26854 sha256=`710f7df7645123b103b1463b3e5cb70f174cd492c072ae7f84ad66ffc8799849`
- 扣分/最低分项 (8 项；全部非 PASS 优先，不足 8 项以最低分 PASS 补齐):

  | id | severity | score / max | 扣分 | detail |
  |---|---|---:|---:|---|
  | `smp_dual_core_counter` | EXPOSED | 0.00 / 1.85 | -1.85 | cpuid_ticks=157591 nop_ticks=886 ratio=177.87 |
  | `r3_vanguard_platform_audit` | WARN | 1.70 / 2.84 | -1.14 | ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager) |
  | `r0_hw_timers_pm_hpet` | EXPOSED | 0.00 / 0.93 | -0.93 | pm(port=0x608 rd=200 khz=137792 err=14.38%) hpet(ok=1 rd=200 khz=161243 err=0.19%) qpc_khz=160933 |
  | `r0_xcore_tsc_skew` | EXPOSED | 0.00 / 0.62 | -0.62 | cpus=36 ipi_skew=2049240813 backward=28 hop_min=69509687 hop_max=1756278670 |
  | `r0_below4g_arena_and_pmu_p7` | WARN | 0.56 / 0.93 | -0.37 | b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.005[1.00x]) |
  | `r0_ipi_and_nmi_audit` | WARN | 0.55 / 0.92 | -0.37 | ipi_rtt(min/p50/p95/max)=238927/270646/1530156/2228691 nmi_reg=1 hal_send_nmi=1 nmi_obs=0 |
  | `cpuid_40000001_anomaly` | PASS | 2.10 / 2.10 | +0.00 | hv_present=0 hv_vendor=none leaf_40000001_eax=0x00000003 |
  | `cpuid_cet_stripped` | PASS | 2.10 / 2.10 | +0.00 | family=6 model=0x2c cet_ss=0 cet_ibt=0 cet_sss=0 xsave_cet_u=0 xsave_cet_s=0 waitpkg=0 |

- 与上一轮差异 (prev=`i3119_combo_3` total=94.35 grade=S → cur=`i3119_combo_4` total=94.72 grade=S): 1 项变化

  | id | prev (sev, score) | cur (sev, score) |
  |---|---|---|
  | `r3_multicore_cpuid_contention` | ('WARN', 0.55) | ('PASS', 0.92) |

### 2.6 `ul_final_20261230_200710.png`

- file: `ul_final_20261230_200710.png` bytes=79998 dim=1280x800 sha256=`0781c305628602451e2f35ee9864629ab74bda4d3594332ccd820f51b097220b`
- capture: method=WayA_CopyFromScreen mode=Launch captured_at=2026-12-30T20:07:16.2380535+08:00 qemu_pid=- qemu_exe_sha256=-
- round: label=`i3119_combo_5` report_timestamp=`2026-12-30T20:07:11` total=**95.28** grade=**S** findings=72 (PASS=66 WARN=4 EXPOSED=2)
- paired json: `ul_report_i3119_combo_5.json` bytes=24848 sha256=`e6f861af23e62f31bfb7eb9d33d02200c9bca7543423ad02bc416c77099a3ec2`
- paired md:   `ul_report_i3119_combo_5.md` bytes=26792 sha256=`e4699307b81aeaa0876e25271253af68ced748a628932dcd51ecbae24613dc03`
- 扣分/最低分项 (8 项；全部非 PASS 优先，不足 8 项以最低分 PASS 补齐):

  | id | severity | score / max | 扣分 | detail |
  |---|---|---:|---:|---|
  | `smp_dual_core_counter` | EXPOSED | 0.00 / 1.85 | -1.85 | cpuid_ticks=130201 nop_ticks=127 ratio=1025.20 |
  | `r3_vanguard_platform_audit` | WARN | 1.70 / 2.84 | -1.14 | ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager) |
  | `r0_xcore_tsc_skew` | EXPOSED | 0.00 / 0.62 | -0.62 | cpus=36 ipi_skew=2049240296 backward=28 hop_min=69591867 hop_max=1756196893 |
  | `r0_below4g_arena_and_pmu_p7` | WARN | 0.56 / 0.93 | -0.37 | b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.022[1.00x]) |
  | `r0_ipi_and_nmi_audit` | WARN | 0.55 / 0.92 | -0.37 | ipi_rtt(min/p50/p95/max)=169823/262592/686913/9470929 nmi_reg=1 hal_send_nmi=1 nmi_obs=0 |
  | `r3_multicore_cpuid_contention` | WARN | 0.55 / 0.92 | -0.37 | threads=8 solo=2507 contend_p50=3947 contend_max=6419 max/solo=2.56x |
  | `cpuid_40000001_anomaly` | PASS | 2.10 / 2.10 | +0.00 | hv_present=0 hv_vendor=none leaf_40000001_eax=0x00000003 |
  | `cpuid_cet_stripped` | PASS | 2.10 / 2.10 | +0.00 | family=6 model=0x2c cet_ss=0 cet_ibt=0 cet_sss=0 xsave_cet_u=0 xsave_cet_s=0 waitpkg=0 |

- 与上一轮差异 (prev=`i3119_combo_4` total=94.72 grade=S → cur=`i3119_combo_5` total=95.28 grade=S): 2 项变化

  | id | prev (sev, score) | cur (sev, score) |
  |---|---|---|
  | `r0_hw_timers_pm_hpet` | ('EXPOSED', 0.0) | ('PASS', 0.93) |
  | `r3_multicore_cpuid_contention` | ('PASS', 0.92) | ('WARN', 0.55) |

### 2.7 `ul_final_20261230_211141.png`

- file: `ul_final_20261230_211141.png` bytes=63069 dim=1280x800 sha256=`05753d64f4f722d1c6f6b0641824222b005e6e29373619df41468c9db0f35d90`
- capture: method=WayA_CopyFromScreen mode=Launch captured_at=2026-12-30T21:11:47.9653724+08:00 qemu_pid=- qemu_exe_sha256=-
- round: label=`i3164_combo_1` report_timestamp=`2026-12-30T21:11:42` total=**95.65** grade=**S** findings=72 (PASS=67 WARN=3 EXPOSED=2)
- paired json: `ul_report_i3164_combo_1.json` bytes=24845 sha256=`46a612366ad16c8188417750628e9a579e702c7d0d9221d84ed2cf58c386c320`
- paired md:   `ul_report_i3164_combo_1.md` bytes=26595 sha256=`7ee69d589cf592ac6ea6320da2b442f975230554f7d6c5851f9494dd274ba675`
- 扣分/最低分项 (8 项；全部非 PASS 优先，不足 8 项以最低分 PASS 补齐):

  | id | severity | score / max | 扣分 | detail |
  |---|---|---:|---:|---|
  | `smp_dual_core_counter` | EXPOSED | 0.00 / 1.85 | -1.85 | cpuid_ticks=175562 nop_ticks=866 ratio=202.73 |
  | `r3_vanguard_platform_audit` | WARN | 1.70 / 2.84 | -1.14 | ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager) |
  | `r0_xcore_tsc_skew` | EXPOSED | 0.00 / 0.62 | -0.62 | cpus=36 ipi_skew=5331526344 backward=37 hop_min=5030678578 hop_max=5031119146 |
  | `r0_below4g_arena_and_pmu_p7` | WARN | 0.56 / 0.93 | -0.37 | b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.019[1.00x]) |
  | `r0_ipi_and_nmi_audit` | WARN | 0.55 / 0.92 | -0.37 | ipi_rtt(min/p50/p95/max)=234226/261875/672969/1255602 nmi_reg=1 hal_send_nmi=1 nmi_obs=0 |
  | `cpuid_40000001_anomaly` | PASS | 2.10 / 2.10 | +0.00 | hv_present=0 hv_vendor=none leaf_40000001_eax=0x00000003 |
  | `cpuid_cet_stripped` | PASS | 2.10 / 2.10 | +0.00 | family=6 model=0x2c cet_ss=0 cet_ibt=0 cet_sss=0 xsave_cet_u=0 xsave_cet_s=0 waitpkg=0 |
  | `cpuid_cold_leaf_sweep` | PASS | 0.62 / 0.62 | +0.00 | cold32_p50=500 warm0_p50=500 ratio=1.00x |

- 与上一轮差异 (prev=`i3119_combo_5` total=95.28 grade=S → cur=`i3164_combo_1` total=95.65 grade=S): 1 项变化

  | id | prev (sev, score) | cur (sev, score) |
  |---|---|---|
  | `r3_multicore_cpuid_contention` | ('WARN', 0.55) | ('PASS', 0.92) |

### 2.8 `ul_final_20261230_211152.png`

- file: `ul_final_20261230_211152.png` bytes=65116 dim=1280x800 sha256=`95a61d6cb6d1c45bc6ca7fb1bcf306f97cd88b8b1be9ceaa52a141508d001c9a`
- capture: method=WayA_CopyFromScreen mode=Launch captured_at=2026-12-30T21:11:57.8887899+08:00 qemu_pid=- qemu_exe_sha256=-
- round: label=`i3164_combo_2` report_timestamp=`2026-12-30T21:11:52` total=**94.73** grade=**S** findings=72 (PASS=66 WARN=3 EXPOSED=3)
- paired json: `ul_report_i3164_combo_2.json` bytes=24859 sha256=`a4794c467dcb9a71f130763d0becaa54bde85bc604e6d73aec1dbb87d9362131`
- paired md:   `ul_report_i3164_combo_2.md` bytes=26817 sha256=`17f50c703072f6561c029c9415de60a0401024d8b907543029f59e709946db9a`
- 扣分/最低分项 (8 项；全部非 PASS 优先，不足 8 项以最低分 PASS 补齐):

  | id | severity | score / max | 扣分 | detail |
  |---|---|---:|---:|---|
  | `smp_dual_core_counter` | EXPOSED | 0.00 / 1.85 | -1.85 | cpuid_ticks=161891 nop_ticks=130 ratio=1245.32 |
  | `r3_vanguard_platform_audit` | WARN | 1.70 / 2.84 | -1.14 | ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager) |
  | `r3_multicore_cpuid_contention` | EXPOSED | 0.00 / 0.92 | -0.92 | threads=8 solo=2596 contend_p50=3117 contend_max=10868 max/solo=4.19x |
  | `r0_xcore_tsc_skew` | EXPOSED | 0.00 / 0.62 | -0.62 | cpus=36 ipi_skew=5331520126 backward=37 hop_min=5030675517 hop_max=5030861306 |
  | `r0_below4g_arena_and_pmu_p7` | WARN | 0.56 / 0.93 | -0.37 | b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.025[1.00x]) |
  | `r0_ipi_and_nmi_audit` | WARN | 0.55 / 0.92 | -0.37 | ipi_rtt(min/p50/p95/max)=208818/265693/1295572/2402484 nmi_reg=1 hal_send_nmi=1 nmi_obs=0 |
  | `cpuid_40000001_anomaly` | PASS | 2.10 / 2.10 | +0.00 | hv_present=0 hv_vendor=none leaf_40000001_eax=0x00000003 |
  | `cpuid_cet_stripped` | PASS | 2.10 / 2.10 | +0.00 | family=6 model=0x2c cet_ss=0 cet_ibt=0 cet_sss=0 xsave_cet_u=0 xsave_cet_s=0 waitpkg=0 |

- 与上一轮差异 (prev=`i3164_combo_1` total=95.65 grade=S → cur=`i3164_combo_2` total=94.73 grade=S): 1 项变化

  | id | prev (sev, score) | cur (sev, score) |
  |---|---|---|
  | `r3_multicore_cpuid_contention` | ('PASS', 0.92) | ('EXPOSED', 0.0) |

### 2.9 `ul_final_20261230_211202.png`

- file: `ul_final_20261230_211202.png` bytes=65107 dim=1280x800 sha256=`a1ee4027ebd7742b04724d84d4089b8f89ff4ec8ef63194e0602d8d7be98cc68`
- capture: method=WayA_CopyFromScreen mode=Launch captured_at=2026-12-30T21:12:07.7642718+08:00 qemu_pid=- qemu_exe_sha256=-
- round: label=`i3164_combo_3` report_timestamp=`2026-12-30T21:12:02` total=**95.28** grade=**S** findings=72 (PASS=66 WARN=4 EXPOSED=2)
- paired json: `ul_report_i3164_combo_3.json` bytes=24844 sha256=`691f245400176c200a3dc4dc40bb26283a707230a744638641bd2e8bb4173646`
- paired md:   `ul_report_i3164_combo_3.md` bytes=26791 sha256=`3efeced1a85bf72e2e9d145a503e280d7f16a5708385d01d651b2267db6b63fc`
- 扣分/最低分项 (8 项；全部非 PASS 优先，不足 8 项以最低分 PASS 补齐):

  | id | severity | score / max | 扣分 | detail |
  |---|---|---:|---:|---|
  | `smp_dual_core_counter` | EXPOSED | 0.00 / 1.85 | -1.85 | cpuid_ticks=142547 nop_ticks=871 ratio=163.66 |
  | `r3_vanguard_platform_audit` | WARN | 1.70 / 2.84 | -1.14 | ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager) |
  | `r0_xcore_tsc_skew` | EXPOSED | 0.00 / 0.62 | -0.62 | cpus=36 ipi_skew=5331539361 backward=37 hop_min=5030788274 hop_max=5030996173 |
  | `r0_below4g_arena_and_pmu_p7` | WARN | 0.56 / 0.93 | -0.37 | b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.005[1.00x]) |
  | `r0_ipi_and_nmi_audit` | WARN | 0.55 / 0.92 | -0.37 | ipi_rtt(min/p50/p95/max)=216317/264457/655473/1053130 nmi_reg=1 hal_send_nmi=1 nmi_obs=0 |
  | `r3_multicore_cpuid_contention` | WARN | 0.55 / 0.92 | -0.37 | threads=8 solo=2621 contend_p50=2754 contend_max=6990 max/solo=2.67x |
  | `cpuid_40000001_anomaly` | PASS | 2.10 / 2.10 | +0.00 | hv_present=0 hv_vendor=none leaf_40000001_eax=0x00000003 |
  | `cpuid_cet_stripped` | PASS | 2.10 / 2.10 | +0.00 | family=6 model=0x2c cet_ss=0 cet_ibt=0 cet_sss=0 xsave_cet_u=0 xsave_cet_s=0 waitpkg=0 |

- 与上一轮差异 (prev=`i3164_combo_2` total=94.73 grade=S → cur=`i3164_combo_3` total=95.28 grade=S): 1 项变化

  | id | prev (sev, score) | cur (sev, score) |
  |---|---|---|
  | `r3_multicore_cpuid_contention` | ('EXPOSED', 0.0) | ('WARN', 0.55) |

## 3. 警告 / 未配对

- 全部截图均已配对到同目录/同任务的 ul_report_*.json

## 4. SHA256SUMS

- `SHA256SUMS` covers every *.png, *.meta.txt, ul_report_*.json, ul_report_*.md in this
  directory plus MANIFEST.md itself (relative names; `sha256sum -c SHA256SUMS`).

