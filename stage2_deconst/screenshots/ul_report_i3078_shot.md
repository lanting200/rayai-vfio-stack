# UnderLens 虚拟化检测报告（`i3078_shot`）

> **检测工具**：UnderLens Virtualization Detector `v1.1.0-p8`（IOCTL `v8`）  
> **系统形态识别**：无 Hyper-V 标志，但存在显著 CPUID VM-Exit 延迟（疑似隐藏 Hypervisor / 裸机虚拟化）  
> **综合评分**：🟢 **`91.20 / 100.00`（评级 `S` · 极佳隐蔽 / 近似物理机）**  
> **整体结论**：明确检出（多项核心探针触发暴露，存在明显虚拟化或环境异常特征）（总计 `72` 项：**暴露 `6`** / **关注 `5`** / **正常 `61`**）

## 零、综合评分卡（100 分制 · 分域与逐项计分）

色阶评级标准：🟢 `S (90~100)` 极佳 · 🔵 `A (80~89.9)` 优秀 · 🟡 `B (70~79.9)` 良好 · 🟠 `C (60~69.9)` 偏低 · 🔴 `D (<60)` 高危

| 检测域 | 探针数 (正常/关注/暴露) | 得分 / 满分 | 得分率 | 阶段评级 |
|---|---:|---:|---:|---|
| **CPUID 与 Hypervisor 身份** | 3 (`3`/`0`/`0`) | **`7.00`** / `7.00` | `100.0%` | 🟢 **`S`** |
| **时序、统计分布与多时钟** | 20 (`17`/`0`/`3`) | **`17.60`** / `21.00` | `83.8%` | 🔵 **`A`** |
| **异常、单步陷阱与指令语义** | 14 (`10`/`1`/`3`) | **`10.85`** / `14.00` | `77.5%` | 🟡 **`B`** |
| **Ring-0 自比、APIC、PMU 与多核并发** | 9 (`7`/`2`/`0`) | **`15.26`** / `16.00` | `95.4%` | 🟢 **`S`** |
| **反缓存与反快路径对抗（Phase-7/8）** | 7 (`6`/`1`/`0`) | **`17.63`** / `18.00` | `97.9%` | 🟢 **`S`** |
| **微架构侧信道、EPT 与活跃 VMI** | 8 (`8`/`0`/`0`) | **`10.00`** / `10.00` | `100.0%` | 🟢 **`S`** |
| **平台启动链、固件与物理内存** | 9 (`8`/`1`/`0`) | **`7.86`** / `9.00` | `87.3%` | 🔵 **`A`** |
| **运行时与介质痕迹** | 2 (`2`/`0`/`0`) | **`5.00`** / `5.00` | `100.0%` | 🟢 **`S`** |
| **总计 (TOTAL)** | **72** (`61`/`5`/`6`) | **`91.20`** / **`100.00`** | **`91.2%`** | 🟢 **`S`（极佳隐蔽 / 近似物理机）** |

## 一、检测环境画像与驱动生命周期

| 项目 | 实测信息 |
|---|---|
| **检测时间** | `2026-12-30T17:54:36`（Ring-3 耗时 `1.40s`，Ring-0 耗时 `0.08s`） |
| **执行模式** | `Ring-3 + Ring-0 全量检测` |
| **处理器** | `Intel(R) Xeon(R) CPU           L5630  @ 2.13GHz`（`GenuineIntel`, `fam=6 mod=0x2c`, `36` 逻辑核） |
| **系统与内存** | `Win11 Build 26300` · OS 可见 `55288 MB` / SMBIOS `55296 MB`（保留缺口 `8 MB`） |
| **虚拟化标志** | `hv_present=False` (`none`) · `VMX=True` · `CPUID 0x40000001=0x00000001` |
| **平台安全状态** | `SecureBoot=unavailable` · `VBS=unavailable` · `CI=0x280203` (`TestSign=1, HVCI=0`) · `TPM WBCL=107422 B` |
| **内核驱动状态** | 已自动安装 -> 完成 Ring-0 检测 -> 已停止并彻底卸载（无系统残留） |
| **驱动文件路径** | `C:\Users\rayai\Desktop\UlDetectDrv.sys` |

## 二、重点异常与关注项速览

| 级别 | 得分 / 满分 | 扣分 | 探针中文名称 | 探针 ID | 实测详情 |
|---|---:|---:|---|---|---|
| **[暴露 / EXPOSED]** | `0.00 / 1.85` | `-1.85` | SMP 双核墙钟计数比（抗 TSC 伪造） | `smp_dual_core_counter` | `cpuid_ticks=147527 nop_ticks=99 ratio=1490.17` |
| **[暴露 / EXPOSED]** | `0.00 / 0.81` | `-0.81` | REP CPUID 前缀与非法 XGETBV(2) 边界 | `r3_cpuid_prefix_edge` | `rep_cpuid_exc=0x0 match=1 xgetbv2_exc=0xc000001d` |
| **[暴露 / EXPOSED]** | `0.00 / 1.21` | `-1.21` | 内核态 GETSEC / VMXON / XSETBV 语义 | `r0_priv_insn_semantics` | `getsec=0xc000001d(200) vmxon=0xc000001d(200) xsetbv=0xc000001d r0_diag=0x00000001 r0_vmi=0x00000001` |
| **[暴露 / EXPOSED]** | `0.00 / 0.62` | `-0.62` | 全核同时刻 RDTSCP 偏移与单调性 | `r0_xcore_tsc_skew` | `cpus=36 ipi_skew=3218793533 backward=34 hop_min=1161537032 hop_max=2846662182` |
| **[暴露 / EXPOSED]** | `0.00 / 0.81` | `-0.81` | 扩展 VMX #UD 边界与内核多核 APIC 校验 | `r0_vmx_boundary_xcore_cpuid` | `vmrd=0xc000001d vmwr=0xc000001d vmclr=0xc000001d invept=0xc000001d lock_cpuid=0xc000001d xcore_apic=8/8(mis=0) xcr0_sz=0/0` |
| **[暴露 / EXPOSED]** | `0.00 / 0.93` | `-0.93` | 外部硬件时钟 (ACPI PM_TMR & HPET) 校准 | `r0_hw_timers_pm_hpet` | `pm(port=0x608 rd=200 khz=182145 err=0.33%) hpet(ok=1 rd=200 khz=2585656 err=1314.85%) qpc_khz=182751` |
| [关注 / WARN] | `0.49 / 0.81` | `-0.32` | 基础 SEH 异常分发与 PEB/ntdll 洁净度 | `seh_and_antidebug` | `xsetbv_exc=0xc000001d ud2_exc=0xc000001d ntdll_clean=1 peb_dbg=0 ntglobal=0x0` |
| [关注 / WARN] | `0.55 / 0.92` | `-0.37` | 用户态 8 核并发 CPUID 竞争缩放 | `r3_multicore_cpuid_contention` | `threads=8 solo=2635 contend_p50=6067 contend_max=9520 max/solo=3.61x` |
| [关注 / WARN] | `1.70 / 2.84` | `-1.14` | Vanguard 级平台完整度 (CI/WBCL/UEFI) | `r3_vanguard_platform_audit` | `ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager)` |
| [关注 / WARN] | `0.55 / 0.92` | `-0.37` | 跨核 IPI 往返抖动与 NMI 回调子系统审计 | `r0_ipi_and_nmi_audit` | `ipi_rtt(min/p50/p95/max)=185120/258014/555325/1572089 nmi_reg=1 hal_send_nmi=1 nmi_obs=0` |
| [关注 / WARN] | `0.56 / 0.93` | `-0.37` | 4GB 以下内存 Arena 碎片与 Phase-7 PMU | `r0_below4g_arena_and_pmu_p7` | `b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.004[1.00x])` |

## 三、核心关键指标一览

| 核心指标 | 本次实测值 | 参考说明（同形态物理机特征） |
|---|---:|---|
| **用户态 `CPUID(0)` P50** | **`500` c** (`min=500, p95=500`) | 纯裸机关 VBS 约 `~100c`；Win11 开 VBS 约 `~800c` |
| **动态/冷叶 CPUID (`0D`/`0B`/`Cold32`/`Ext`)** | `500` / `500` / `500` / `500` c | 裸机微码固有 `0D≈2100c/Cold≈270c`；开 VBS 四叶均约 `~800c` |
| **Korkin `10×CPUID` 中位数 / 标准差** | **`5000` c** (`σ=0.0`, `1%=1` 层) | 纯裸机约 `~690c`；Win11 开 VBS 约 `~7,650c` |
| **SMP 双核墙钟计数比 (`CPUID/NOP`)** | **`1490.17x`** (`147527/99`) | 纯裸机约 `~0.8x`；Win11 开 VBS 约 `~8.5x` |
| **反作弊单步陷阱 (`TF+CPUID`/`MOV-SS`/`DR0`)** | `TF=+0` · `MOV-SS=正常` · `DR0=正常` | 纯裸机 `TF=+0`；Win11 `hvix64` 原生固有 `+1` |
| **8 核用户态 CPUID 并发竞争** | `solo=2635` → `max=9520` (`3.61x`) | 无全局锁时应 `< 2.5x` |
| **内核 CLI `CPUID(0)` / `0x40000080`** | **`500` c** / `500` c | 关中断纯净耗时：裸机 `~96c`；开 VBS `~800c` |
| **内核 `RDMSR` (`174`/`3A`/`PAT`/`EFER`)** | `200` / `200` / `200` / `200` c | 纯裸机直读 `~50c`；开 VBS `~830c` |
| **异值 `WRMSR` (`175`/`FMASK`/`CSTAR`/`DBGCTL`)** | `200` / `200` / `200` / `200` c | 异值/同值比应 `< 1.8x` 且 `CSTAR rb=1` |
| **`x2APIC` (`mode=1`) 与 `0x828` 破缓存** | `CUR=200` · `TPR=200` · 破缓存 `SVR=0` / `6E0=0` | 破缓存复读应与热读持平 (`~1.0x`) |
| **Full Fixed PMU (`REF_TSC/TSC`)** | `NOP=0.120` · `CP0=0.000` · `VMC=0.000` · `DWR=33.350` | 裸机应接近 `~0.98`；开 VBS 各 Exit 通道 `>= 0.45x CP0` |
| **微架构缓存逐出 (`L1D`/`STLB`/`BTB`)** | `L1D=200→200 (1.00x)` · `STLB=200` · `BTB=200` | 纯裸机 L1D 约 `~1.0x`；开 VBS 约 `~2.0x` |
| **EPT 静态特征与活跃 VMI 压测** | `AD陷阱=0` · `拆页离群=0` · `XOM离群=0` · `热写尖峰=0` | 未挂载 EPT Hook/监控时应全部为 `0` |
| **外部硬件时钟 (`PM_TMR` / `HPET`) & TopRAM** | `PM=200c` · `HPET=200c` · `TopGap=0MB` · `b4g=7` | 外部硬时钟频偏 `< 5%`；顶边界缺口应为 `0 MB` |
| **跨核 `IPI RTT` 与 `HalSendNMI`** | `IPI P50=258014c` · `NMI=0/0 (合法栈 0, P50=0c)` | `IPI` 无雪崩；若启用 NMI 应 `5/5` 投递且全合法栈 |

## 四、全量探针分类详表

### 1. CPUID 与 Hypervisor 身份（共 3 项：正常 3 / 关注 0 / 暴露 0 · 得分 `7.00 / 7.00` 🟢 `S`）

| 状态 | 得分 / 满分 | 探针名称与说明 | 探针 ID | 实测指标详情 |
|---|---:|---|---|---|
| 正常 / PASS | `2.10 / 2.10` | **CPUID 0x40000001 异常清零检测**<br>核查 HV 标志与 0x40000000/0x40000001 叶子是否自相矛盾 | `cpuid_40000001_anomaly` | `hv_present=0 hv_vendor=none leaf_40000001_eax=0x00000001` |
| 正常 / PASS | `2.10 / 2.10` | **现代 Intel CPU CET 特性位完整性**<br>核查 11~14 代处理器 CET/XSAVE 硬件特性位是否被剥离 | `cpuid_cet_stripped` | `family=6 model=0x2c cet_ss=0 cet_ibt=0 cet_sss=0 xsave_cet_u=0 xsave_cet_s=0 waitpkg=0` |
| 正常 / PASS | `2.80 / 2.80` | **自定义诊断/VMI CPUID 叶子泄露**<br>探测 0x4C4C0000 / 0x4C4C0100 私有叶子是否向用户态暴露 | `cpuid_underlens_leaves` | `diag_0x4C4C0000_leaked=no vmi_0x4C4C0100_leaked=no` |

### 2. 时序、统计分布与多时钟（共 20 项：正常 17 / 关注 0 / 暴露 3 · 得分 `17.60 / 21.00` 🔵 `A`）

| 状态 | 得分 / 满分 | 探针名称与说明 | 探针 ID | 实测指标详情 |
|---|---:|---|---|---|
| 正常 / PASS | `0.93 / 0.93` | **私有 VMI 叶子 vs 相邻叶子时序差**<br>对比 0x4C4C0100 与相邻无效叶子耗时，识别隐藏分支 | `cpuid_vmi_timing_channel` | `cpuid0_p50=500 vmi_leaf_p50=500 adj_leaf_p50=500 delta=0` |
| 正常 / PASS | `3.06 / 3.06` | **用户态单次 CPUID(0) 基础延迟**<br>RDTSCP 精确测量 2000 次 CPUID(0) 周期分布 | `rdtscp_cpuid_latency` | `p50=500 mean=500 p95=500 min=500 hv_present=0` |
| 正常 / PASS | `0.62 / 0.62` | **动态叶子 0x0D / 0x0B 耗时自比**<br>对比动态状态叶与热叶子 0x00 耗时，识破静态缓存 | `cpuid_uncached_0d_0b_ratio` | `leaf0_p50=500 leaf0d_p50=500(1.00x) leaf0b_p50=500(1.00x)` |
| 正常 / PASS | `0.62 / 0.62` | **32 个随机冷叶子首触扫描**<br>连续访问 32 个随机高号叶子，击穿按叶子学习型缓存 | `cpuid_cold_leaf_sweep` | `cold32_p50=500 warm0_p50=500 ratio=1.00x` |
| 正常 / PASS | `0.62 / 0.62` | **Hyper-V 扩展叶 0x40000080 反射耗时**<br>探测扩展保留叶往返延迟，评估嵌套反射开销 | `cpuid_hv_extended_latency` | `hv_ext_0x40000080_p50=500 mean=500 ratio_vs_leaf0=1.00x` |
| 正常 / PASS | `1.85 / 1.85` | **Korkin 2015 十连 CPUID 统计分布**<br>5 轮×600 次连续 10 条 CPUID 的中位数、标准差与分层数 | `korkin_10x_cpuid_stats` | `10x_med=5000 mean=5000 std=0.0 layers(0%/1%/5%)=1/1/1(bin=16) M2=0` |
| **[暴露 / EXPOSED]** | `0.00 / 1.85` | **SMP 双核墙钟计数比（抗 TSC 伪造）**<br>另一物理核计数度量 CPUID vs NOP 真实墙钟比 | `smp_dual_core_counter` | `cpuid_ticks=147527 nop_ticks=99 ratio=1490.17` |
| 正常 / PASS | `0.62 / 0.62` | **KUSER_SHARED_DATA 共享时钟单调性**<br>轮询共享页中断时间，验证无回跳且与 QPC 一致 | `r3_kuser_clock_audit` | `backward=0 ticks_adv=40 tsc_khz=2296558 qpc_vs_kuser_err=0.08%` |
| 正常 / PASS | `0.62 / 0.62` | **100ms 多时钟源一致性校验**<br>交叉核对 QPC、GetTickCount64 与 RDTSC 增量 | `multiclock_consistency` | `sleep100ms qpc_ms=107.3 tick_ms=110.0 tsc_delta=247878678` |
| 正常 / PASS | `0.93 / 0.93` | **内核态关键 MSR 读截获时序**<br>CLI 下测量 0x174/0x3A/0x40000000/LSTAR 读延迟 | `r0_msr_intercept_timing` | `rdmsr_174=200 rdmsr_3a=200(exc=0x0) rdmsr_hv40000000=0(exc=0xc0000096) rdmsr_lstar=200` |
| 正常 / PASS | `0.93 / 0.93` | **CR0/CR4 影子位与原地写回时序**<br>检查 CR4.VMXE 暴露并测 CR0/CR4 原值写回耗时 | `r0_cr_shadow_writeback` | `cr4_vmxe=0 cr0_ne=1 cr0_wb=200(exc=0x0) cr4_wb=200(exc=0x0) cr3_rd=200 nop=200` |
| 正常 / PASS | `1.85 / 1.85` | **内核态基础 VMCALL 往返时序**<br>关中断测无效调用号 0x0FFF 的返回码与延迟 | `r0_vmcall_timing` | `vmcall_exc=0xffffffff rax=0x0 p50=0 min=0` |
| 正常 / PASS | `1.85 / 1.85` | **内核关中断 (CLI) 纯净 CPUID 矩阵**<br>排除调度噪声后测量 0/0x0D/0x0B/0x40000080 耗时 | `r0_cli_cpuid_timing` | `cli_cpuid0=500(min=500 p95=500) 0d=500 0b=500 hv_ext=500(min=500 p95=500)` |
| 正常 / PASS | `0.62 / 0.62` | **APERF / MPERF 相对 TSC 失真度**<br>核查空闲/CPUID 突发下 TSC/MPERF 是否存在时钟补偿失衡 | `r0_aperf_mperf_ratio` | `sup=1 exc=0/0/0 tsc/mperf(idle=4.167 cpuid0=24793.188 hvext=5326.667) dTsc=200/1190073/255680` |
| 正常 / PASS | `0.62 / 0.62` | **WBINVD / INVLPG / CR3 重载时序**<br>探测缓存失效与 TLB 刷新指令是否被截获或假模拟 | `r0_wbinvd_tlb_timing` | `wbinvd=200(min=200 exc=0x0) invlpg=200 cr3_wb=200(min=200 exc=0x0)` |
| **[暴露 / EXPOSED]** | `0.00 / 0.62` | **全核同时刻 RDTSCP 偏移与单调性**<br>IPI 跨核同步采样 TSC 偏斜并验证跨核无倒退 | `r0_xcore_tsc_skew` | `cpus=36 ipi_skew=3218793533 backward=34 hop_min=1161537032 hop_max=2846662182` |
| 正常 / PASS | `0.62 / 0.62` | **DEBUGCTL / DR7 / CR8 / PAT / EFER 保真**<br>核查调试控制 MSR 洁净度与特权寄存器访问耗时 | `r0_debugctl_dr7_cr8_pat` | `dbgctl(exc=0x0 val=0x0 p50=200) dr7_wb=200(exc=0x0) cr8_rd=200 pat=200 efer=200` |
| 正常 / PASS | `0.62 / 0.62` | **SYSCALL/SYSENTER MSR 写回与 SWAPGS**<br>原值写回 5 个系统调用 MSR 并测双 SWAPGS 延迟 | `r0_syscall_msr_swapgs` | `wr_exc_mask=0x0 star=200 lstar=200 fmask=200 kgs=200 sysenter_esp=200 swapgs2=200` |
| 正常 / PASS | `0.62 / 0.62` | **非缓存 Exit (VMCALL/异值 WRMSR) APERF**<br>在不可缓存的反射退出路径上复核 TSC/MPERF 比值 | `r0_aperf_uncached_exit` | `vmcall(exc=0x0 tsc/mperf=0.000 dTsc=0) diffwr(exc=0x0 tsc/mperf=4.167 dTsc=200)` |
| **[暴露 / EXPOSED]** | `0.00 / 0.93` | **外部硬件时钟 (ACPI PM_TMR & HPET) 校准**<br>直读主板硬时钟校验 TSC 频率，识破内部时钟伪造 | `r0_hw_timers_pm_hpet` | `pm(port=0x608 rd=200 khz=182145 err=0.33%) hpet(ok=1 rd=200 khz=2585656 err=1314.85%) qpc_khz=182751` |

### 3. 异常、单步陷阱与指令语义（共 14 项：正常 10 / 关注 1 / 暴露 3 · 得分 `10.85 / 14.00` 🟡 `B`）

| 状态 | 得分 / 满分 | 探针名称与说明 | 探针 ID | 实测指标详情 |
|---|---:|---|---|---|
| [关注 / WARN] | `0.49 / 0.81` | **基础 SEH 异常分发与 PEB/ntdll 洁净度**<br>验证 XSETBV #GP、UD2 #UD 及 ntdll 序言未被 Hook | `seh_and_antidebug` | `xsetbv_exc=0xc000001d ud2_exc=0xc000001d ntdll_clean=1 peb_dbg=0 ntglobal=0x0` |
| 正常 / PASS | `1.21 / 1.21` | **TF 单步标志 + CPUID 精确落点**<br>验证 RFLAGS.TF 触发 #DB 是否精确落在 CPUID 后首指令 | `r3_tf_singlestep_cpuid` | `trapped_after_cpuid=1 steps=1 rip_delta=+0 nop_ctrl_ok=1(delta=+0) step_cycles=500` |
| 正常 / PASS | `0.81 / 0.81` | **MOV SS 调试阴影 + CPUID 陷阱保真**<br>检测 Hypervisor 是否正确维护 VMCS 中断/调试阴影 | `r3_movss_shadow_cpuid` | `cpuid_after=1 premature=0 dr6_bs=0 steps=1 rdtscp_after=1 rdtscp_prem=0` |
| 正常 / PASS | `0.81 / 0.81` | **DR0 硬件执行断点命中 CPUID 语义**<br>核查 DR0 断点命中、DR6.B0 置位与指令放行保真度 | `r3_hw_bp_cpuid` | `trapped_on_cpuid=1 dr6=0xffff0ff1 dr6_b0=1 cpuid_completed=1 eax=0xb` |
| 正常 / PASS | `0.81 / 0.81` | **LOCK CPUID 异常与 UMIP 敏感指令审计**<br>验证 LOCK CPUID 必抛 #UD 并核查 SGDT/SIDT/SMSW | `r3_prefix_and_umip` | `lock_cpuid=0xc000001d sgdt=0x0 sidt=0x0 sldt=0x0(0x0) str=0x0(0x40) smsw=0x0(0x33)` |
| 正常 / PASS | `0.81 / 0.81` | **用户态多核 CPUID APIC ID 一致性**<br>绑核遍历校验各核 Leaf 1 与 Leaf 0x0B APIC ID 唯一一致 | `r3_multicore_cpuid_coherency` | `sampled_cpus=8 unique_apic=8 leaf1_vs_0b_mismatch=0` |
| **[暴露 / EXPOSED]** | `0.00 / 0.81` | **REP CPUID 前缀与非法 XGETBV(2) 边界**<br>验证 F3 REP CPUID 合法返回且 XGETBV(2) 抛 #GP | `r3_cpuid_prefix_edge` | `rep_cpuid_exc=0x0 match=1 xgetbv2_exc=0xc000001d` |
| 正常 / PASS | `1.47 / 1.47` | **内核态 VMX / 特殊 MSR 白盒指纹**<br>扫查 0x3A / VMX_BASIC(0x480) / SEV / XSS 异常与数值 | `r0_vmx_msr_fingerprint` | `msr3a(exc=0x0 val=0x5) vmx_basic(exc=0x0 val=0xd8100011e57ed0) sev(exc=0xc0000096) xss(exc=0xc0000096 val=0x0)` |
| **[暴露 / EXPOSED]** | `0.00 / 1.21` | **内核态 GETSEC / VMXON / XSETBV 语义**<br>验证内核态特权异常码与 Ring-0 私有 CPUID 隐藏 | `r0_priv_insn_semantics` | `getsec=0xc000001d(200) vmxon=0xc000001d(200) xsetbv=0xc000001d r0_diag=0x00000001 r0_vmi=0x00000001` |
| 正常 / PASS | `1.21 / 1.21` | **Architectural LBR 分支记录栈泄露审计**<br>核查 CPUID 后 LBR 记录是否混入宿主机/根态地址 | `r0_lbr_leak` | `arch_cap=0 ctl_exc=0xc0000096 depth_exc=0xc0000096 leg_tos_exc=0xc0000096 ran=0 from0=0x0 to0=0x0 root_leak=0` |
| 正常 / PASS | `0.81 / 0.81` | **内核态 DR0/DR6 与 DEBUGCTL 写回保真**<br>校验跨 CPUID 后 DR0 保持不变及调试寄存器写耗时 | `r0_dr_db_fidelity` | `dr0_wb=200(exc=0x0) dr6_wb=200(exc=0x0) dr0_preserved=1 dbgctl_wb=200(exc=0x0)` |
| 正常 / PASS | `1.21 / 1.21` | **保留/非法 MSR #GP 扫查矩阵（8 项）**<br>比对 8 个保留/私有 MSR 的 #GP 命中掩码与分发耗时 | `r0_reserved_msr_gp_matrix` | `gp_hits=7/8(mask=0xfb) ud2_seh=200 bad1234=200 hv1ff=200 ul4c=200 msr19_exc=0xc0000096 hvF0_exc=0xc0000096 c099_exc=0xc0000096` |
| **[暴露 / EXPOSED]** | `0.00 / 0.81` | **扩展 VMX #UD 边界与内核多核 APIC 校验**<br>验证 VMREAD/WRITE/CLEAR/INVEPT/LOCK CPUID 全抛 #UD | `r0_vmx_boundary_xcore_cpuid` | `vmrd=0xc000001d vmwr=0xc000001d vmclr=0xc000001d invept=0xc000001d lock_cpuid=0xc000001d xcore_apic=8/8(mis=0) xcr0_sz=0/0` |
| 正常 / PASS | `1.21 / 1.21` | **特权 #GP 边界矩阵（4 类非法写入）**<br>核查非规范 0x175、非法 WRMSR、CR4.b63、CR0.NW #GP | `r0_priv_gp_boundary_matrix` | `noncanon175=0xc0000096(200) badwr=0xc0000096(200) cr4_b63=0xc0000096(200) cr0_nw=0xc0000096(200) ud2=200` |

### 4. Ring-0 自比、APIC、PMU 与多核并发（共 9 项：正常 7 / 关注 2 / 暴露 0 · 得分 `15.26 / 16.00` 🟢 `S`）

| 状态 | 得分 / 满分 | 探针名称与说明 | 探针 ID | 实测指标详情 |
|---|---:|---|---|---|
| [关注 / WARN] | `0.55 / 0.92` | **用户态 8 核并发 CPUID 竞争缩放**<br>多核高频并发执行 CPUID(0) 检测全局锁争用 | `r3_multicore_cpuid_contention` | `threads=8 solo=2635 contend_p50=6067 contend_max=9520 max/solo=3.61x` |
| 正常 / PASS | `0.92 / 0.92` | **基础 PMU 指令计数 (FIXED_CTR0) 泄露**<br>核查 CPUID 期间退休指令增量是否混入根态指令 | `r0_pmu_inst_retired` | `exc(309/30a/38d/38f)=0/0/0/0 38d=0x0 38f=0x0 dInst(nop/cp0/hv)=67/0/0` |
| 正常 / PASS | `1.85 / 1.85` | **Local APIC / x2APIC 读取延迟与模式审计**<br>识别 APIC 模式并测当前计数与 TPR 读耗时自比 | `r0_apic_timer_jitter` | `mode=1 exc=0x0 cur=0x3ad5 rd_p50=200 tpr_p50=200 rd/tpr=1.00x run=1 n=6 dApic(min/p50/max)=205/2435/3188` |
| 正常 / PASS | `2.31 / 2.31` | **零基线自比：VMCALL / CLI CPUID(0)**<br>同机内部自比识破仅加速 CPUID 的单点快路径 | `r0_self_ratio_vmcall_cpuid` | `vmcall_p50=0 cli_cpuid0_p50=500 ratio=0.00x` |
| 正常 / PASS | `2.77 / 2.77` | **异值 WRMSR 反同值跳过自比（Phase-4）**<br>向 4 个关键 MSR 写不同合法值识破同值写跳过 | `r0_diff_wrmsr_antifastpath` | `exc=0x0 175=200/200(1.00x) 176=200/200(1.00x) fmask=200/200(1.00x) dbg=200/200(1.00x)` |
| 正常 / PASS | `3.26 / 3.26` | **Full Fixed PMU 根冻结通道（Catch-22）**<br>采集多通道 REF_TSC/TSC 比值侦测 VM-Exit 根态冻结 | `r0_pmu_root_freeze_channel` | `en=1 ref/tsc(nop=0.120 cp0=0.000 vmc=0.000 dwr=33.350) vmc/cp0=1.00x dwr/cp0=1.00x dInst(cp0/vmc/dwr)=0/0/319` |
| [关注 / WARN] | `0.55 / 0.92` | **跨核 IPI 往返抖动与 NMI 回调子系统审计**<br>测跨核 IPI RTT 分布并验证 NMI 回调与导出接口 | `r0_ipi_and_nmi_audit` | `ipi_rtt(min/p50/p95/max)=185120/258014/555325/1572089 nmi_reg=1 hal_send_nmi=1 nmi_obs=0` |
| 正常 / PASS | `1.66 / 1.66` | **全核心 VM-Exit 并发竞争风暴**<br>全逻辑核同时冲击 CPUID/VMCALL/异值 WRMSR 测无锁扩展 | `r0_multicore_exit_contention` | `cpus=36 cp0=4317->4469/4549(1.05x) vmc=0->0/0(0.00x) dwr=6->15/15(2.50x)` |
| 正常 / PASS | `1.39 / 1.39` | **跨核 HalSendNMI 真实投递与内核栈帧审计**<br>发送 5 次真实 NMI 核查投递率、栈帧合法性与延迟 | `r0_nmi_delivery_audit` | `skipped (safe default; pass --unsafe-nmi to run 5-shot HalSendNMI probe)` |

### 5. 反缓存与反快路径对抗（Phase-7/8）（共 7 项：正常 6 / 关注 1 / 暴露 0 · 得分 `17.63 / 18.00` 🟢 `S`）

| 状态 | 得分 / 满分 | 探针名称与说明 | 探针 ID | 实测指标详情 |
|---|---:|---|---|---|
| 正常 / PASS | `2.55 / 2.55` | **有效良性 VMCALL 对抗 (SpinWait/Alt/Ext)**<br>对比无效 0x0FFF 与合法 SpinWait/0x0FFE/0x8001 延迟 | `r0_valid_vmcall_antifastpath` | `inv0fff=0 alt0ffe=0(rax=0x0 0.00x) spin0008=0(rax=0x0 0.00x) ext8001=0(rax=0x0 0.00x)` |
| 正常 / PASS | `2.55 / 2.55` | **x2APIC 全家族、CSTAR 异值写与 VMCS 同步**<br>扫查 7 个 x2APIC MSR、0x6E0、CSTAR 与 VMCS 同步 | `r0_x2apic_and_cstar_antifastpath` | `x2mask=0x40 id=0 ver=0 svr=0 lvt=0 init=0 dl6e0=200 cstar=200/200(1.00x) vmcs_sync=0/0` |
| [关注 / WARN] | `0.56 / 0.93` | **4GB 以下内存 Arena 碎片与 Phase-7 PMU**<br>检查 4GB 以下分段/空洞/TOLUD 及 P7 PMU 双通道 | `r0_below4g_arena_and_pmu_p7` | `b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.004[1.00x])` |
| 正常 / PASS | `2.90 / 2.90` | **Phase-8：冷首击动态无效 VMCALL 断崖测试**<br>5 个运行期随机非法调用号对比第 1 击 vs 热态耗时 | `r0_p8_cold_vmcall_cliff` | `tested=0 rax2=0 cold1=0 shot2=0 warm=0 cold1/warm=0.00x` |
| 正常 / PASS | `3.27 / 3.27` | **Phase-8：开中断(IF=1)与三值轮写 WRMSR**<br>DISPATCH_LEVEL 下三值轮写 FMASK/CSTAR/DBGCTL 破缓存 | `r0_p8_wrmsr_if1_3val` | `exc=0x20 fm(if1=200[1.00x] 3v=200[1.00x]) cs(if1=200[1.00x] 3v=200[1.00x] rb=1) dbg(if1=200 3v=0) pmu3v=0.025[1.00x]` |
| 正常 / PASS | `2.90 / 2.90` | **Phase-8：非白名单有效 HvCall 安全矩阵**<br>测 0x0002 / 0x005C / 0x005D 合法调用号延迟与返回码 | `r0_p8_hvcall_matrix` | `hc0002=0(rax=0x0 0.00x) hc005c=0(rax=0x0 0.00x) hc005d=0(rax=0x0 0.00x) pmu5d=0.000[1.00x]` |
| 正常 / PASS | `2.90 / 2.90` | **Phase-8：未缓存 x2APIC 与 0x828 破缓存**<br>写 ESR(0x828) 主动失效缓存后复读 SVR/6E0 校验 | `r0_p8_x2apic_cachebust` | `mask=0x0 ppr=0 isr0=0 tmr0=0 irr0=0 esr_wr_exc=0x0 bust_svr=0(0.00x) bust_dl6e0=0(0.00x)` |

### 6. 微架构侧信道、EPT 与活跃 VMI（共 8 项：正常 8 / 关注 0 / 暴露 0 · 得分 `10.00 / 10.00` 🟢 `S`）

| 状态 | 得分 / 满分 | 探针名称与说明 | 探针 ID | 实测指标详情 |
|---|---:|---|---|---|
| 正常 / PASS | `0.84 / 0.84` | **用户态 TLB 与 RSB 返回栈缓冲逐出**<br>测 CPUID 前后同页访问(TLB)与 16 层递归返回(RSB)开销 | `microarch_tlb_rsb` | `tlb_hit=10104.7 tlb_post=200.0 rsb_clean=200.0 rsb_post=200.0` |
| 正常 / PASS | `0.84 / 0.84` | **用户态活跃 VMI 写风暴与 RX 代码页金丝雀**<br>256 次写风暴 + RX 代码页读写交替侦测用户态 EPT 监控 | `r3_active_vmi_canary` | `mode=idle wr(p50/p99/max)=200/200/500 spikes=0 code(exec/mix)=200/200` |
| 正常 / PASS | `0.84 / 0.84` | **EPT A/D 洁净页首次写 vs 二次写陷阱**<br>32 个洁净内核页比对首写/次写耗时捕捉脏页写保护 | `r0_ept_ad_write_trap` | `pages=32 clean_write_traps=0 first_rd=200 first_wr=200(max=200) second_wr=200` |
| 正常 / PASS | `0.84 / 0.84` | **2MB 连续物理内存 EPT 拆页抖动扫描**<br>扫查 512 个连续 4KB 页识别局部 2MB 拆页离群点 | `r0_ept_split_jitter` | `pages=512 p50=200 p95=200 max=500 outliers=0` |
| 正常 / PASS | `1.68 / 1.68` | **L1D 一级数据缓存 Prime+Probe 逐出足迹**<br>12-way L1D 探测 NOP/CPUID/VMCALL/WRMSR 缓存冲刷量 | `r0_l1d_cache_eviction` | `ways=8 lines=512 nop=200 cp0=200(1.00x) vmc=0(0.00x) dwr=200(1.00x)` |
| 正常 / PASS | `1.85 / 1.85` | **EPT Split-TLB / XOM 代码页执行与读取差分**<br>交替执行与读取驱动及 8 个 ntoskrnl 代码页识破 XOM Hook | `r0_ept_split_tlb_xom` | `self(exec/rd/mix)=200/200/200 nt_irql(exec/mix)=200/200 nt_probed=8 max_rd=200 outliers=0` |
| 正常 / PASS | `1.26 / 1.26` | **STLB (128 页) 与 BTB (32 分支) 逐出探测**<br>探测 VM-Exit 对二级 TLB 与分支目标缓冲的冲刷足迹 | `r0_stlb_btb_eviction` | `stlb(128p:nop/cp0/vmc/dwr)=200/200(1.00x)/0(0.00x)/200 btb(32b:nop/cp0/vmc/dwr)=200/200(1.00x)/0(0.00x)/200` |
| 正常 / PASS | `1.85 / 1.85` | **内核态活跃 VMI 16 页热写与内核导出扫查**<br>16 页高频写风暴 + 16 项 ntoskrnl API 读取压测 VMI | `r0_active_vmi_stress` | `hot_wr(16p:p50/p99/max)=200/200/200 spikes=0 nt_apis=16(p50=200 max=200 outliers=0)` |

### 7. 平台启动链、固件与物理内存（共 9 项：正常 8 / 关注 1 / 暴露 0 · 得分 `7.86 / 9.00` 🔵 `A`）

| 状态 | 得分 / 满分 | 探针名称与说明 | 探针 ID | 实测指标详情 |
|---|---:|---|---|---|
| 正常 / PASS | `0.81 / 0.81` | **SMBIOS 固件表虚拟化关键字扫描**<br>检索 SMBIOS 固件表中的虚拟机/Hypervisor 字符串 | `smbios_vm_strings` | `No VM keywords in SMBIOS` |
| 正常 / PASS | `0.32 / 0.32` | **网卡 MAC 地址虚拟化厂商 OUI 检查**<br>遍历网卡前缀识别 VMware/VirtualBox 等虚拟网卡 | `mac_oui_vm` | `No VMware/VBox MAC OUI` |
| 正常 / PASS | `1.22 / 1.22` | **SMBIOS 物理内存条 vs OS 可见内存缺口**<br>对比物理插槽总容量与 OS 可用内存发现隐蔽保留区 | `r3_smbios_ram_gap` | `smbios_dimms=1 smbios_ram_mb=55296 os_ram_mb=55288 reserved_gap_mb=8` |
| 正常 / PASS | `0.81 / 0.81` | **硬件基础配置合理性（核数/内存/显示器）**<br>核查 CPU 核心数、内存与分辨率是否符合真机画像 | `hardware_profile` | `cpus=36 ram_gb=53 monitors=1 res=1280x800` |
| [关注 / WARN] | `1.70 / 2.84` | **Vanguard 级平台完整度 (CI/WBCL/UEFI)**<br>联动检查代码完整性、TPM WBCL 日志与 UEFI BootCurrent | `r3_vanguard_platform_audit` | `ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager)` |
| 正常 / PASS | `0.32 / 0.32` | **OS 版本、Secure Boot 与 VBS 状态**<br>记录 Windows Build 号、安全启动与 VBS 开关基线 | `os_security_state` | `build=26300 secure_boot=unavailable vbs_reg=unavailable` |
| 正常 / PASS | `0.41 / 0.41` | **已加载内核模块与 ACPI FACP/DMAR 审计**<br>枚举内核驱动排查可疑模块，读取 ACPI OEM 与 DMAR 表 | `r0_modules_and_acpi` | `mods=193 suspicious=0(none) acpi_oem=ALASKA/A M I    dmar=0` |
| 正常 / PASS | `0.81 / 0.81` | **物理内存分段拓扑总数审计**<br>统计 MmGetPhysicalMemoryRanges 分段数与总容量 | `r0_phys_mem_ranges` | `phys_ranges=8 total_ram_mb=55288` |
| 正常 / PASS | `1.46 / 1.46` | **MTRR 读延迟与高端物理内存顶边界对齐**<br>测 MTRR 延迟并检查最高物理内存末端 1GB/2GB 对齐缺口 | `r0_mtrr_top_ram_edge` | `mtrr(vcnt=8 valid=2 uc=2 cap_rd=200 def_rd=200) phys_max=0xe00000000 align=4096MB top_1gb_gap=0MB` |

### 8. 运行时与介质痕迹（共 2 项：正常 2 / 关注 0 / 暴露 0 · 得分 `5.00 / 5.00` 🟢 `S`）

| 状态 | 得分 / 满分 | 探针名称与说明 | 探针 ID | 实测指标详情 |
|---|---:|---|---|---|
| 正常 / PASS | `2.00 / 2.00` | **目标用户态工具进程扫描**<br>扫描遗留管理或代理进程 (ul_agent/ulc/ul_cli 等) | `underlens_process_scan` | `No UnderLens process running` |
| 正常 / PASS | `3.00 / 3.00` | **可移动介质部署文件扫描**<br>检查可移动盘符是否仍挂载 EFI\UnderLens\L0Core.efi | `underlens_usb_media_scan` | `No UnderLens USB mounted (unplugged)` |

