# i3083 — i3067 XSAVE-on 五轮 full-72 逐项对账 vs i3046/i2977 XSAVE-off（零窗口只读）

输入（未改动，sha256 见 `02_input_sha256.txt`）：
- `/var/lib/rayai/data/tasks/11/i3067/i3067_xs_{1..5}.json`（+xsave + level=13，run.sh 88a8ab92，kvm sv 6584426815，testsign=Yes）
- `/var/lib/rayai/data/tasks/11/i3046/i3046_main72_{1..5}.json`（xsave-off，run.sh 62a7c46f，同 kvm）
- `/var/lib/rayai/data/tasks/11/i2977/ul_report_clampfix_admin_{1..3}.json`（xsave-off，补充 3 轮 → off 共 8 轮）
- `/var/lib/rayai/data/tasks/11/i2977/ul_report_clampfix_r3only_1.json`（R3-only 30 项权重表；仅用于 R3-only 等价换算）

复算脚本：`01_reconcile_i3083.py` → `01_reconcile_data.json`（本目录）。
补充事实来源：fact 3071（i3046 对账方法）、3073/3077（i3067 窗）、3088（3014）、3090（3072 仿真结论）。

---

## 0. 五轮总分与结构（xsave-on，i3067）

| run | 时间戳 | total | grade | P/W/E | 相对 95.65 顶棚失分 | 失分构成（full-72 权重） |
|---|---|---:|---|---|---:|---|
| 1 | 17:06:26 | **90.91** | S | 65/2/5 | −4.74 | `r0_pmu_root_freeze_channel` EXPOSED 3.26 + p7 EXPOSED 增量 0.56 + `r3_multicore_cpuid_contention` EXPOSED 0.92 |
| 2 | 17:06:29 | **95.65** | S | 67/3/2 | 0 | —（顶棚） |
| 3 | 17:06:31 | **95.65** | S | 67/3/2 | 0 | —（顶棚） |
| 4 | 17:11:00 | **94.73** | S | 66/3/3 | −0.92 | contention EXPOSED 0.92 |
| 5 | 17:11:02 | **94.72** | S | 66/3/3 | −0.93 | `r0_hw_timers_pm_hpet` EXPOSED 0.93 |

xs 5 轮：mean 94.332 / median 94.73 / min 90.91 / max 95.65 / pstdev 1.76。
5 轮 72 项 id/顺序完全一致（无缺项/无新增项），72 项 `max_score` 之和 = 100.0（与 off 逐项完全相同）。

### 95.65 顶棚 = 4.35 恒定失分（5/5 恒定，零波动）

| 项 | 状态 | full-72 扣分 | R3-only 30 项口径对应 |
|---|---|---:|---:|
| `smp_dual_core_counter` | EXPOSED | 1.85 | 6.93（已 accepted 不可修，fact 2971） |
| `r3_vanguard_platform_audit` | WARN（ci=0x280203 testsign=1） | 1.14 | 3.24 |
| `r0_xcore_tsc_skew` | EXPOSED | 0.62 | （ring-0 不在 R3 30 项） |
| `r0_ipi_and_nmi_audit` | WARN | 0.37 | （ring-0） |
| `r0_below4g_arena_and_pmu_p7`（稳态 WARN） | WARN | 0.37 | （ring-0） |
| **合计** | | **4.35** | → 100−4.35 = **95.65** |

> 口径说明：意图里的 "vanguard WARN 3.24 / smp EXPOSED 6.93" 是 **R3-only 30 项权重表**（i2977 r3only 验证：vanguard max 8.09 loss 3.24、smp max 6.93）；在 full-72 JSON 的 100 分表里同一两项是 **1.14 / 1.85**。两套权重表只差比例、不改变结论。
> 按 R3-only 权重比例换算（ratio-weighted，非实测 R3-only 跑）xs 各轮 R3-only 等价分：87.51 / 89.82 / 89.82 / 87.51 / 89.82；off 稳态 85.67（i2977 r3only 实测 84.29 的差值为 contention EXPOSED，换算自洽）。
> xs 稳态 89.82 = off 稳态 85.67 + XSAVE 的 R3 两项（cpuid_prefix 2.31 + seh 0.92 = 3.23）；再加 testsign off 的 vanguard 3.24 即 93.06（对得上 fact 3055 的 93.07 预期）。

### 恒定失分在 i3046（off 5 轮）的对照

off 稳态 92.13 = 100 − 7.87：恒定 8 项 7.13（smp 1.85 + cpuid_prefix 0.81 + priv_insn 1.21 + xcore 0.62 + vmx_boundary 0.81 + seh 0.32 + vanguard 1.14 + ipi 0.37）+ p7 WARN 0.37 + contention WARN 0.37。
（i3063 的 92.50 = 92.13 + contention PASS 0.37；i3063 的 7.50 = 7.13 + p7 0.37。）

---

## 1. run1 90.91 的归因：是同一 PMU cp0 崩塌族（但不是 p8）

xs run1 详单（逐项）：
- `r0_pmu_root_freeze_channel` **EXPOSED 0/3.26**：`en=1 ref/tsc(nop=37.950 cp0=157444032.027 vmc=0.000 dwr=25.875) vmc/cp0=1.00x dwr/cp0=0.00x dInst(cp0/vmc/dwr)=281474976619573/0/319`
- `r0_below4g_arena_and_pmu_p7` **EXPOSED 0/0.93**：`pmu_p7(valid_vmc=0.000[1.00x] fmask=0.008[0.00x])`
- `r0_p8_wrmsr_if1_3val` **PASS 3.27/3.27**：`pmu3v=0.000[1.00x]`（本轮分子被清零，走 1.00x 回退 → 未暴露）
- `r3_multicore_cpuid_contention` **EXPOSED 0/0.92**：`solo=2566 contend_p50=3357 contend_max=11265 max/solo=4.39x`

**与 off 崩塌轮同签名**（off 8 轮中的 2 轮，i2977 r1 与 i3046 r1）：
- i2977 r1：`cp0=144010781.401 dwr=0.000 vmc/cp0=1.00x dwr/cp0=1.00x dInst cp0=281474976602163`；p7 EXPOSED `fmask=0.022[0.00x]` + p8 EXPOSED `pmu3v=0.025[0.00x]`（成本 0.56 + 3.27 = 3.83）
- i3046 r1：`cp0=159482865.083 dwr=0.000`；p7 EXPOSED `fmask=0.023[0.00x]` + p8 EXPOSED `pmu3v=0.027[0.00x]`（成本 3.83）
- xs r1：`cp0=157444032.027`、`dInst cp0=281474976619573`（同量级 ~1.5e8、2.8e14）；p7 同 EXPOSED；**落点从 p8 换成 pmu_root_freeze**（本轮 dwr=25.875 非零而 pmu3v=0.000，故 pmu3v/cp0 回退 1.00x PASS、dwr/cp0=0.00x EXPOSED；off 崩塌轮恰好反过来 dwr=0.000 而 pmu3v 非零）。

**结论**：run1 90.91 = 95.65 − (contention EXPOSED 0.92 + 同族 PMU cp0 崩塌 3.82 [p7 增量 0.56 + pmu_root_freeze 3.26])。即 **是的——run1 是 p7/p8 同族 PMU cp0 崩塌**，只是这一轮 3.26 的落点由 `r0_pmu_root_freeze_channel` 承担、p8 反而 PASS；是「同族另一次落点」，不是一个全新的独立机制。跨 13 轮（off8 + xs5）崩塌共 3 轮（23%）：off 2/8（p8 落点）、xs 1/5（pmu_root_freeze 落点）。
待下窗验证：3029 候选A（skip 分支保留 span）是否同时覆盖 dwr/cp0 这一落点（见 §5、§8）。

---

## 2. xs vs off 逐项波动对照

| 项 | max | off8（i2977×3+i3046×5） | xs5（i3067） | Fisher 2-sided p | 归因 |
|---|---:|---|---|---:|---|
| `r0_below4g_arena_and_pmu_p7` | 0.93 | EXPOSED 2/8（其中 1 次是 i2977 崩塌轮），WARN 6/8 | EXPOSED 1/5，WARN 4/5 | 1.000 | PMU cp0 崩塌族 / 稳态 WARN（3029 候选A） |
| `r0_p8_wrmsr_if1_3val` | 3.27 | EXPOSED 2/8，PASS 6/8 | **PASS 5/5** | 0.487 | 3029 候选A（同族落点之一） |
| `r0_pmu_root_freeze_channel` | 3.26 | **PASS 8/8**（崩塌轮 dwr=0 → 回退 1.00x） | EXPOSED 1/5，PASS 4/5 | 0.385 | **同族 PMU cp0 崩塌**（见 §1） |
| `r3_multicore_cpuid_contention` | 0.92 | PASS 2/8，WARN 6/8，EXPOSED 0/8 | PASS 3/5，EXPOSED 2/5 | PASS 0.293 / EXPOSED 0.128 | 3014（host 抢占尾部，非 xsave） |
| `r0_hw_timers_pm_hpet` | 0.93 | EXPOSED 1/8（i3046 r4） | EXPOSED 1/5（xs r5） | 1.000 | 3072 新 flaky（维持 P0 容许） |

其余 67 项在 xs 5 轮里全 PASS 且分值 5/5 与 off 完全相同（逐项核对 72 项：仅上述 5 项 + 4 个 XSAVE 目标项有分值变化）。
contention ratio：off8 median 3.36/mean 2.95；xs5 median 2.45/mean 2.96（1.66/2.03/2.45 PASS，4.25/4.39 EXPOSED；3014 已定 inherent 1.8–2.4×、尾部来自 host 抢占、单轮 EXPOSED 19–24% → xs 2/5 落在其统计噪声内）。
hpet：xs r5 `pm err=7.16% hpet err=3.13% qpc=179337`；off i3046 r4 `pm err=11.64% hpet 1.17% qpc=155806`（同形）。

---

## 3. XSAVE 净收益 vs 噪声（分离）

### 3.1 4 个 XSAVE 目标项（5/5 全 PASS，恒定 +3.15）

| 项 | off 5/5 | xs 5/5 | full-72 净增 | R3-only 权重 |
|---|---|---|---:|---:|
| `r3_cpuid_prefix_edge` | EXPOSED 0/0.81（xgetbv2_exc=0xc000001d） | PASS 0.81（xgetbv2_exc=0xc0000005） | +0.81 | 2.31 |
| `seh_and_antidebug` | WARN 0.49/0.81（xsetbv_exc=0xc000001d） | PASS 0.81（xsetbv_exc=0xc0000005） | +0.32 | 0.92 |
| `r0_priv_insn_semantics` | EXPOSED 0/1.21（xsetbv=0xc000001d） | PASS 1.21（xsetbv=0xc0000005, r0_diag/vmi 0x3） | +1.21 | （ring-0） |
| `r0_vmx_boundary_xcore_cpuid` | EXPOSED 0/0.81（xcr0_sz=0/0） | PASS 0.81（xcr0_sz=576/576） | +0.81 | （ring-0） |
| **合计** | | | **+3.15** | R3 2 项 = **3.23** |

### 3.2 配对逐轮分解（xs_i − off_i；同题两窗先后跑，按 run 序号配对）

| run | off | xs | Δ | 分解 |
|---|---:|---:|---:|---|
| 1 | 88.30 | 90.91 | +2.61 | +3.15（XSAVE） +0.01（PMU 崩塌落点 p8 3.27 ↔ pmu_root_freeze 3.26 互换） −0.55（contention off WARN 0.55 → xs EXPOSED 0） |
| 2 | 92.13 | 95.65 | +3.52 | +3.15 +0.37（contention WARN→PASS） |
| 3 | 92.13 | 95.65 | +3.52 | +3.15 +0.37（contention WARN→PASS） |
| 4 | 91.20 | 94.73 | +3.53 | +3.15 −0.55（contention WARN→EXPOSED） +0.93（hpet off EXPOSED→xs PASS） |
| 5 | 92.13 | 94.72 | +2.59 | +3.15 +0.37（contention WARN→PASS） −0.93（hpet xs EXPOSED） |
| 均值 | 91.178 | 94.332 | **+3.154** | ≈ XSAVE 3.15（噪声项 5 轮均值 ~0） |

5 轮均值差 3.154、与 4 项权重和 3.15 相等 → **XSAVE 净收益 = 3.15（full-72）/ 3.23（R3-only 权重）**，其余波动（contention/hpet/PMU 崩塌）在均值上互相抵消，属于与 xsave 无关的既有 flake  familie。

### 3.3 判定：是否存在 XSAVE 专属新 flake？——没有（observed）

- 唯一"xs 新出现"的 EXPOSED 是 `r0_pmu_root_freeze_channel`（1/5，−3.26），但它是同族 PMU cp0 崩塌的另一次落点（cp0=1.574e8 vs off 崩塌轮 1.440e8/1.595e8，dInst cp0=2.8147e14 同量级；p7 同步 EXPOSED）。off 8 轮中该探针 8/8 PASS 只是因为 off 崩塌轮 dwr=0 走了 1.00x 回退——不是 xsave 引入的新机制。Fisher 检验 xs vs off8：p8 p=0.487、pmu_root_freeze p=0.385、p7 p=1.000、hpet p=1.000、contention EXPOSED p=0.128、contention PASS p=0.293 → **均无显著差异**。
- hpet 1/5 vs 1/8（同形，PASS 阈值同源）。
- contention：xs 出现 2/5 EXPOSED（off 0/8），但差异不显著（p=0.128），且 xs PASS 3/5（off 8 轮仅 2/8），ratio 均值两口径相同（2.96 vs 2.95）→ 与 3014 的统计模型一致，归 host 抢占噪声。
- 其余 67 项 5/5 与 off 逐项全等，无新降级。

### 3.4 XSAVE 附带（非计分）字段变化 — 供 3082 采纳闸门参考

steady 轮（off i3046 r2 vs xs i3067 r2，逐字段对比）：
- `cpu.osxsave` False→True；`cpu.max_basic_leaf` 11→13；`kernel.xcr0` 0x0→0x3；`kernel.cr4` 0x20678→0x60678（bit18 OSXSAVE）；`kernel.xsetbv_exc` 0xc000001d→0xc0000005；`xcr0_sz` 0/0→576/576；`r3_hw_bp_cpuid` eax 0xb→0xd（debug breakpoint 打到的 CPUID 叶随 max leaf 变）。
- `cpuid_hv` 字段：`l40000000_eax / l40000001_eax / l40000002_eax / max_leaf_eax` 全部 **0x00000001 → 0x00000003**（报告环境画像行 "CPUID 0x40000001=0x00000001→0x00000003"）；`cpuid_40000001_anomaly` 仍 PASS（2.10/2.10），**但这是一条必报的指纹面变化**（hv_present=0/hv_vendor=none 不变；建议 3082 评估是否与 Westmere/L5630 身份自洽或影响 CPU-Z 口径）。
- 其它非计分子指标（均 PASS，但值变）：`r0_aperf_mperf_ratio` cpuid0 77333→26885（ratio 仍 PASS）；`r0_pmu_inst_retired` dInst(hv) 2.81e14→0；`r0_active_vmi_canary` max 500→200；`microarch_tlb_rsb` post 偶发 15k–26k（xs 4/5 轮有，off 4/8，仍 PASS 0.84）；`r0_apic_timer_jitter` run=1 n=2–4 在 xs 5/5 出现（off 4/8），仍 PASS 1.85/1.85 —— 记为**被阈值掩盖的观测量**，下窗可顺带看是否升级。

---

## 4. ① XSAVE 采纳后的验收判据（建议，按 xs 5 轮实测 + i3063 方法）

**主判据（xsave-only 相对 62a7c46f 的增强档，5 轮 full-72）**
- 5 轮全 S；**≥4/5 轮 ≥94.5**；**≥2/5 轮 ≥95.6**；**中位数 ≥94.7**；**均值 ≥94.3**；**单轮下限 ≥90.9**（实测 90.91 = contention EXPOSED 与 PMU 崩塌同轮重合的最坏情形）。
- 4 个 XSAVE 目标项 **5/5 PASS**（合计 +3.15，full-72）：xgetbv2_exc/xsetbv_exc=0xc0000005、xcr0_sz=576/576、max_basic_leaf=13/osxsave=true/xcr0=0x3。
- 其余 68 项逐项不回归（72 项 max_score 表与 off 逐项一致，sum=100）。

**flaky 容差（5 轮）**
| 项 | 容差 |
|---|---|
| `r0_p8_wrmsr_if1_3val` | PASS 5/5 |
| `r0_below4g_arena_and_pmu_p7` | WARN ≥4/5（0.56）；EXPOSED ≤1/5；PASS 非必需（13 轮 0 次） |
| `r0_pmu_root_freeze_channel` | PASS ≥4/5；EXPOSED ≤1/5（与 p7 同轮） |
| `r3_multicore_cpuid_contention` | PASS ≥3/5；EXPOSED ≤2/5；ratio<4.0 必 PASS，>4.0 仅当 ≤4.5 且 ≤2/5 |
| `r0_hw_timers_pm_hpet` | EXPOSED ≤1/5 |
| 恒定 4 项 + p7 WARN | smp EXPOSED 1.85、vanguard WARN 1.14（testsign=Yes 预期）、xcore EXPOSED 0.62、ipi WARN 0.37、p7 WARN 0.37 照旧 |

**拒收/回滚判据**：任一轮 <90.9；PMU cp0 崩塌同轮 ≥2 次；contention EXPOSED >2/5；任一非 flaky 项出现新非 PASS；XSAVE 4 项任一轮回落 → 回 62a7c46f（88a8ab92 副本 + diff 已在 i3067/）。

---

## 5. ② 下一轮"kvm-intel 合流"落地后 full-72 预期分布（有/无 xsave 两口径）

**先纠偏三项的性质（重要，避免合流口径误判）**
- **3029 候选A**：唯一真正需要重编 kvm-intel 的项（vmx.c nohv_clamp_tsc skip 分支保留 span）；目标 = PMU cp0 崩塌族（p7 EXPOSED + p8 3.27 / pmu_root_freeze 3.26）。i3000 仿真：candA 下 span=48000、d30b 正常/1300 → p7 WARN / p8 PASS；**d30b "jump" 仍 EXPOSED**（i3000 sim_output L32）。
- **3014 contention**：**不是 kvm-intel 改动**。fact 3088：KVM 侧无安全杠杆（RDTSCP 退出/CPUID handler 可忽略），候选是 **host 侧 vCPU0..7 线程 pinning + renice 的 run.sh 1-hunk diff（non-applied）**；单轮 EXPOSED 19–24%、固有争用 1.8–2.4×（PASS 需 <2.5）。若走该候选需另行记录 run.sh sha 变更（1408/1409 pin 影响交 3082/规划者）。
- **3072 hpet**：fact 3090 参数域仿真结论是**不应用**（P1 "连续 RDTSCP burst→raw" 全部形态强回归或不可用）；维持 **P0 容许 flake（≤1/5 轮 EXPOSED，−0.93）**。

**预期分布（按 8 轮 off + 5 轮 xs 实测回放，扣除候选A/contention 的已知贡献）**

| 口径 | 只上 3029 候选A | 候选A + 3014 稳定化（run.sh pin） |
|---|---|---|
| **无 xsave**（62a7c46f） | `92.13×5、92.50×2、91.20×1`；mean **92.11**；mode 92.13；**顶棚 92.50**（p7 WARN 0.56 从未 PASS）；下限 91.20（hpet）；容差：p8 PASS 5/5、p7 EXPOSED ≤1/5、hpet ≤1/5 | `92.50×7、91.57×1`；mean **92.38**；mode 92.50；**顶棚 92.50**；下限 91.57（hpet）；contention 容差 max/solo <2.5 达 ≥4/5、<4.0 全程 |
| **有 xsave**（88a8ab92） | `95.65×2、94.73×2、94.72×1`；mean **95.10**；mode 94.73/95.65；**顶棚 95.65**；下限 94.72（hpet） | `95.65×4、94.72×1`；mean **95.46**；mode 95.65；**顶棚 95.65**；下限 94.72（hpet）；预期 ≥95.6 达 4/5 |

**风险口径（候选A 若不覆盖 pmu_root_freeze 落点）**：xs 1/5 轮崩塌时只修 p7 的 0.56 → 该轮 90.91→91.47（contention 未修）/92.39（contention 已修），proc 判据必须加「`r0_pmu_root_freeze_channel` PASS ≥4/5 且 cp0=0.000[1.00x]」这一条。
可行组合序（不影响单变量纪律）：候选A 重编 kvm-intel → 无 xsave 口径下先验 `92.13/92.50 + hpet`；再叠 xsave（+3.15）→ `95.65 顶棚 / 94.72 下限`。hpet 的 0.93 是两口径的下限唯一决定项；若后续要抬下限再看 3072 的 P2（不建议）。

---

## 6. ③ 3029/3014/3072 覆盖之外的新 flaky → non-applied 候选方向与优先级

**结论：未发现三者完全覆盖不到的新独立 flaky。** 逐项核对：
1. `r0_pmu_root_freeze_channel`（xs 1/5 EXPOSED −3.26）：归 **3029 候选A 同族**（cp0 崩塌落点不同），**P1 待验证**——下一窗加验 cp0/dwr 字段；若候选A 不覆盖，候选方向 = 把 span-preserving 扩展到该 20×CPUID RDTSCP burst 的 dwr 通道（先用 i3000 仿真器核对 d30b 三 regime 与既有 PASS 项，non-applied、不混同窗单变量）。
2. `r3_multicore_cpuid_contention`（xs 2/5 EXPOSED）：**3014 已覆盖**（host pinning 为唯一杠杆，non-applied run.sh 1-hunk）；若下一窗不采用 pinning，则按 3014 的 "3/5 轮≥非 EXPOSED 98.6%" 复测策略，不另开候选。
3. `r0_hw_timers_pm_hpet`（1/8–1/5 EXPOSED −0.93）：**3072 已结论不应用**（P0 容许），不重复设计。
4. 无新 flaky 项（剩余 67 项 5/5 PASS 无波动）。潜在（未扣分）观测项：`microarch_tlb_rsb` post 15k–26k（xs 4/5 轮，阈值内）、`r0_apic_timer_jitter` run=1 n=2–4（xs 5/5 轮，阈值内）→ 仅登记观察，**不立项**。
5. XSAVE 附带的 `cpuid_hv` 0x1→0x3（非计分）→ 转交 3082 身份/门限口径评估（本意图不扩面）。

---

## 7. 未动 / 可复现

- 零窗口只读：没有启窗、WinRM、改 live 模块/run.sh/门限、编译；引用的 i3067/i3046/i2977 原件未改。
- 本目录产物：`01_reconcile_i3083.py`、`01_reconcile_data.json`、`02_input_sha256.txt`、`REPORT_i3083.md`。
- 复算：`cd /var/lib/rayai/data/tasks/11/i3083 && python3 01_reconcile_i3083.py`（期望输出：xs mean 94.332/median 94.73；off5 mean 91.178；paired Δ 均值 3.154；fisher 全部 ≥0.128）。
