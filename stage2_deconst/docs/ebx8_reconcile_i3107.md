# i3107 — i3078 EBX=8 full-72 逐项对账（87.37 / 92.50 / 91.58 / 91.20）与 EBX8 专属 flake 判定

> 来源：`tasks/11/i3107/REPORT_i3107.md`（零窗口只读对账，fact 3124）提炼的 README-ready 版本。
> 配置：36 vCPU / 54G，run.sh 官方 `62a7c46f`（xsave-off）+ EBX8 私有 QEMU `0cbd02ba`
> （`CPUID.1:EBX[23:16]=8`，锚点 `1007a416` 未动）+ testsign=Yes；kvm-intel sv `6584426815`。
> 复算：`cd /var/lib/rayai/data/tasks/11/i3107 && python3 01_reconcile_i3107.py` → `01_reconcile_data.json`。

## 0. 输入与口径

| 集合 | 配置 | 轮数 | 总分 | 均值 | 中位 | 顶棚 |
|---|---|---:|---|---:|---:|---:|
| **ebx（i3078）** | run.sh `62a7c46f`（xsave-off）+ EBX8 私有 QEMU `0cbd02ba` + testsign=Yes | 4 | 87.37 / 92.50 / 91.58 / **91.20（shot）** | 90.662 | 91.39 | **92.50** |
| off8（i2977×3 + i3046×5） | run.sh `62a7c46f`（xsave-off）+ 锚点 QEMU `1007a416` | 8 | 88.67/92.13/92.50/88.30/92.13/92.13/91.20/92.13 | 91.149 | 92.13 | **92.50** |
| xs5（i3067） | run.sh `88a8ab92`（+xsave level=13）+ 锚点 QEMU | 5 | 90.91/95.65/95.65/94.73/94.72 | 94.332 | 94.73 | **95.65** |

- **"三轮 vs 四轮"**：fact 3093 记 3 个主轮（`i3078_eb_{1,2,3}`）；同窗第 4 轮为截图轮 `i3078_shot`
  （17:54:36，label=`i3078_shot`，`ul_report_i3078_shot.json`，meta 标 `round=4_of_4`，
  qemu_exe_sha256=`0cbd02ba…`，截图 `screenshots/ul_final_20261230_175436.png` sha `e1a7e928…cf1fa`）
  总分 **91.20 S**。本对账把 4 轮全部纳入（3 主轮结论不变）。
- **完整性**（脚本自动断言）：4 轮均 72 项、id/顺序同 baseline；72 项 `max_score` 之和 = 100.0
  与 off8/xs5 逐项一致；每轮 `scorecard.total == sum(score)`；4 轮非 PASS 项并集 = **12 项**，
  与 off8 的 12 项并集**完全相同（无 EBX8-only 新非 PASS）**；其余 60 项 4/4 PASS 且分值 = max。

## 1. EBX8 对账表（README 可直接引用）

| 轮 | 时刻 (CST) | total | 评级 | P / W / E | 相对 92.50 顶棚 | 失分构成 |
|---|---|---:|---|---|---:|---|
| 1 | 17:52:56 | 87.37 | A | 60 / 4 / 8 | −5.13 | PMU cp0 崩塌族 3.83（p7 EXPOSED 0.93 + p8 EXPOSED 3.27）+ hpet EXPOSED 0.93 + contention WARN 0.37 |
| 2 | 17:52:59 | **92.50** | S | 63 / 4 / 5 | 0（顶棚） | —（100 − 恒定 7.13 − p7 稳态 WARN 0.37） |
| 3 | 17:53:01 | 91.58 | S | 62 / 4 / 6 | −0.92 | contention EXPOSED 0.92（max/solo=4.18x） |
| 4（截图轮） | 17:54:36 | 91.20 | S | 61 / 5 / 6 | −1.30 | hpet EXPOSED 0.93（hpet 2,585,656 kHz，raw_leak）+ contention WARN 0.37 |

- 4 轮：mean 90.662 / median 91.39 / min 87.37 / max 92.50；3/4 S（run1 为 A）。
- 截图：`screenshots/ul_final_20261230_175436.png`（528,962 B，1280×800，sha256 `e1a7e928…cf1fa`）
  ↔ `screenshots/ul_report_i3078_shot.json`（91.20 S）。

## 2. 顶棚 92.50 与失分构成（87.37 = 92.50 − 5.13）

**xsave-off 顶棚 92.50 = 100 − 7.50**，其中 7.50 = 恒定 8 项 7.13 + `r0_below4g_arena_and_pmu_p7`
稳态 WARN 0.37：

| 恒定项（4/4 出现、零波动） | 状态 | 扣分 |
|---|---|---:|
| `smp_dual_core_counter` | EXPOSED | 1.85 |
| `r3_cpuid_prefix_edge` | EXPOSED | 0.81 |
| `r0_priv_insn_semantics` | EXPOSED | 1.21 |
| `r0_xcore_tsc_skew` | EXPOSED | 0.62 |
| `r0_vmx_boundary_xcore_cpuid` | EXPOSED | 0.81 |
| `seh_and_antidebug` | WARN | 0.32 |
| `r3_vanguard_platform_audit` | WARN | 1.14 |
| `r0_ipi_and_nmi_audit` | WARN | 0.37 |
| **合计** | | **7.13**（+ p7 WARN 0.37 → 7.50） |

- **run1 87.37 归因（逐项）**：`87.37 = 92.50 − 5.13`，5.13 = PMU cp0 崩塌族 3.83
  （p7 EXPOSED 0.93 → 相对稳态增量 0.56；p8 EXPOSED 3.27；同轮 `r0_pmu_root_freeze_channel`
  PASS 3.26/3.26，`cp0=138381202.422`、`dInst(cp0)=281474976598274≈2^48`，与 off8/xs5 崩塌轮同签名）
  + `r0_hw_timers_pm_hpet` EXPOSED 0.93（pull 亚形态，err 8.34%）
  + `r3_multicore_cpuid_contention` WARN 0.37（`max/solo=3.13x`）。
  全部落在既有 flake 谱系（PMU cp0 崩塌族 / hpet / contention），**不是 EBX8 引入的新项**。
- 相对 95.65 的差额里恒定的 **3.15** = 4 个 XSAVE 目标项未修
  （`r3_cpuid_prefix_edge` 0.81 + `seh_and_antidebug` 0.32 + `r0_priv_insn_semantics` 1.21 +
  `r0_vmx_boundary_xcore_cpuid` 0.81）；EBX8 是 xsave-off 配置
  （`cpu.osxsave=false, max_basic_leaf=0xB, xcr0=0x0`），与 off8 同面。

## 3. EBX8 vs off8 vs xs5：同族波动频次 + Fisher（全 p ≥ 0.128）

| 项（max） | ebx4 | off8 | xs5 | Fisher（ebx vs off8 / ebx vs xs5） |
|---|---|---:|---:|---:|
| p7 EXPOSED（0.93） | 1/4 | 2/8 | 1/5 | 1.000 / 1.000 |
| p8 EXPOSED（3.27） | 1/4 | 2/8 | 0/5 | 1.000 / 0.444 |
| pmu_root_freeze EXPOSED（3.26） | 0/4 | 0/8 | 1/5 | 1.000 / 1.000 |
| **崩塌族**（p7/p8/pmu_root_freeze 任一 EXPOSED） | **1/4（25%）** | **2/8（25%）** | **1/5（20%）** | 1.000 / 1.000 |
| hpet EXPOSED（0.93） | **2/4（50%）** | 1/8 | 1/5 | 0.236 / 0.524（vs off8+xs5 池 2/13：0.219） |
| contention PASS（0.92） | 1/4 | 2/8 | 3/5 | 1.000 / 0.524 |
| contention WARN（0.55） | 2/4 | 6/8 | 0/5 | — |
| contention EXPOSED（0.92） | 1/4 | 0/8 | 2/5 | 0.333 / 1.000 |

- **无任何一项达到统计显著（全部 p ≥ 0.128）**：EBX8 的 flake 频次与 xsave-off 基线
  （以及 xsave-on）一致，属既有 flake 谱系。
- EBX8 4 轮均值 90.66 比 off8 91.149 低 0.49：完全由 4 轮小样本的 hpet 2/4（+0.349）与
  contention EXPOSED 1/4（+0.138）解释；崩塌族贡献两边**相等**（1/4 = 2/8，0.96/轮）。
  不构成 EBX8 回归证据。
- 跨 17 轮（off8 + xs5 + ebx4）：崩塌族 4/17（23.5%）、hpet EXPOSED 4/17、
  contention EXPOSED 3/17、p7 PASS 0/17（p7 稳态从未 PASS，只能 WARN 0.56）。

## 4. hpet 两个 EXPOSED 轮并非同形：eb1 = pull，shot = raw_leak

| 轮 | hpet_khz | qpc_khz | hpet/tsc（kuser 2296k） | err | 亚形态 |
|---|---:|---:|---:|---:|---|
| eb1 | 157637 | 171988 | 0.07× | 8.34% | **pull**：hpet 子窗合成时基被拉低 8.3%（同 off5 r4 / xs5 r5） |
| eb2 | 169776 | 169015 | 0.07× | 0.45% | PASS |
| eb3 | 174823 | 168690 | 0.08× | 3.64% | PASS |
| **shot** | **2585656** | 182751 | **1.126×** | **1314.85%** | **raw_leak**：hpet 子窗时基回到真实 TSC（×14.15 qpc），非 clamp 170k 量级 |

- shot 同轮旁证：`microarch_tlb_rsb` `tlb_hit=10104.7`（正常 201.5，50×；该轮 PASS 0.84 未扣分）；
  同签名在基线也出现：off5 r1 `tlb_hit=12481.3`、xs5 r3 `tlb_post=15085.9`、
  xs5 r2/r4 `rsb_post=21240–25626`、off5 r4 `tlb_post=3876/rsb_post=22556`。
- **机制推断（inferred）**：`sandbox_v3_F/arch/x86/kvm/vmx/vmx.c`（sha `630a0b63…`）
  `nohv_clamp_tsc()` 的 RDTSCP 迁移 skip 洞 —— `if (rdtscp_path) { if (prev_real && cpu != vmx->nohv_clamp_cpu) skip = true; }`
  → 走 `out = real`（真实绝对 TSC）并清 `prev_valid/prev_diff`。driver 的 HPET 子测是纯 RDTSCP
  spin（阈值 1,000,000；每 exit 正常 clamp 200）：spin 中途一次 vCPU 迁移 skip 会让 delta
  一次性跳 ≈（实时 + 合成滞后 lag0）→ 提前跨过 1e6，`khz` 从 clamped ~170k 跳到 real ~2.3–2.6M。
  观测 `2,585,656 = 2,296,558`（同轮 kuser_tsc_khz）× 1.126 ⇔ tsc_delta≈1.126e6 ≈ 1e6 + lag0(~1.26e5)，
  数字自洽。
- 该 skip 洞跨配置同源（off5 r1 的 tlb_hit 12481 同类），**不是 EBX8 专属**；
  EBX8 4 轮的"旁证大值"出现率 2/4 vs off8 5/8 vs xs5 3/5（Fisher p=1.0），无富集。

### 4.1 P2 non-applied 候选（不进 F1）与观察项

1. **P2 — `nohv_clamp_tsc` 的 RDTSCP 迁移 skip 洞（hpet raw_leak 亚形态）**：
   - 候选（non-applied，须先在 i3000 仿真器/静态域核回归，不与最终组合窗混用）：
     (a) skip 分支改为合成连续 anchor：`out = last_pmu_val + min(diff, 200)`（或首步 cap=500）而不返回绝对 real；
     (b) 仅在迁移的首次 exit 保留 raw 但把返回跳变截到 cap 量级（不复用跨核 skew 的大 diff）。
   - 风险：`nohv_clamp_tsc` 是 72 项共享路径，改 skip 会影响所有 RDTSCP 探针
     （rdtscp_cpuid_latency/korkin/canary/ept_split_jitter）；收益仅 0.93 的 raw_leak 亚形态
     （hpet 已有 P0 容许 ≤1/5、−0.93）。**优先级 P2，不建议进 F1。**
2. **P2（观察，无候选）— `microarch_tlb_rsb` 非计分大值被阈值掩盖**：
   tlb_hit 10104–12481、tlb_post 2827–15086、rsb_post 21240–25626（正常 200），跨 off/xs/ebx
   均出现且该项 4/4 或 5/5 仍 PASS 0.84。若某轮进一步放大跨阈值，会成为第 13 个 flaky 项（−0.84）。
   纳入组合窗记录清单，不立项。

## 5. F1 最终组合窗：EBX8 相关验收判据 B1–B7 / 容差 / 回滚序

F1 口径：合流 kvm-intel（按 fact 3112：3029 候选A 不采纳；3113 的 PMU 合成轴另评）+
组合 run.sh（xsave `88a8ab92` 或 i3101 A2 变体）+ EBX8 私有 QEMU `0cbd02ba`
（经 wrapper env 覆盖，不动锚点 `1007a416`）+ testsign=Yes，单窗 R6。

### 5.1 验收判据（窗口内必须逐条核）

| # | 判据 | 期望 | 不满足处置 |
|---|---|---|---|
| B1 | 起窗进程身份 | `/proc/<qemu_pid>/exe` == `i1814/private_ebx8/qemu-system-x86_64`，sha == **0cbd02ba…**（85,055,808 B）；锚点 1007a416 未动 | FAIL_EXE_MISMATCH → 立即 R6 收窗（i3068 03 wrapper 已有） |
| B2 | CPUID 探针（`07_cpuid_probe_ebx8.ps1` / `cpuid_dump.exe`） | leaf1 ebx bits23:16=**0x08**，LOW24=**0x080800**，APIC=0x02；leaf1 ECX 按 xsave 预期（+xsave 后 XSAVE/OSXSAVE 置位）；max_basic_leaf=**13**；leaf0xB sub0 EBX=0x02 / **sub1 EBX=0x24**；0x80000008 ECX=0x6023 | 任一不符 → 收窗；不 export QEMU_BIN 回锚点 1007a416；查 private_ebx8 构建/cpu.c diff |
| B3 | 拓扑 | WMI 18C36T=True（36 逻辑核 / 18 核），任务管理器 36 逻辑核 | 不符 → 收窗（EBX8 不应对拓扑造成变化） |
| B4 | CPU-Z 身份 | Max CPUID level=**0xD**（xsave 口径；EBX8 单独时为 0xB）；L5630 / CPUID 6.C.2 / Extended 6.2C / B1 / VT-x / MMX..AES / leaf0xB sub1 0x24 不变 | 不符 → 收窗并记录 |
| B5 | vmpcheck_p1（**组合第一优先**） | **4/4 PASS**（EXIT=0 / IsProtected=1 / IsVM=0 / IsDebugger=0）（EBX8-only 已 4/4 PASS；xsave-only 36c FAIL，组合未验证） | FAIL → 去 xsave 保 EBX8（run.sh 回 62a7c46f，已知 i3078 状态）；仍 FAIL → 回锚点 1007a416 |
| B6 | 计分项（EBX8 相关） | 72 项**无新增非 PASS**；ebx-only 4 轮非 PASS 并集 = 12 项（8 恒定 + p7/p8/contention/hpet）不得扩集；4 个 XSAVE 目标项 5/5 PASS；60 项（= 72−12）逐项 PASS 满分 | 出现集合外新非 PASS → 收窗，按二分（was xsave vs was EBX8 in same round）排查 |
| B7 | 分数（沿用 i3083 §4 xsave 判据） | ≥4/5 轮 ≥94.5；≥2/5 轮 ≥95.6；中位 ≥94.7；均值 ≥94.3；单轮下限 ≥90.9（**EBX8 不加分，不抬顶棚**；若 3113 落空则顶棚仍 95.65） | 任一条不达 → R6 收窗后按 §5.3 回滚序处理 |

### 5.2 EBX8 相关 flake 容差（5 轮，基于 ebx4 + off8 + xs5 共 17 轮实测）

| 项 | 容差 | 依据 |
|---|---|---|
| 崩塌族 p7/p8/pmu_root_freeze | 任一 EXPOSED ≤1/5；p8 PASS ≥4/5；p7 WARN ≥4/5（p7 PASS 17/17 未出现，不要求） | 17 轮 4/17=23.5%；ebx 1/4；off8 2/8 |
| `r0_hw_timers_pm_hpet` | EXPOSED ≤1/5（3072/3090 P0 容许，−0.93）；**若 ≥2/5 或出现 raw_leak（hpet_khz ≥0.5×kuser_tsc_khz / err>1000%）→ 记为异常观察并在报告单列形态（pull 或 raw_leak），不据此判 EBX8 失败、不回滚** | ebx 2/4（1 pull + 1 raw_leak），Fisher vs off8 p=0.236、vs off8+xs5 p=0.219 |
| `r3_multicore_cpuid_contention` | max/solo<4.0 全程；EXPOSED ≤2/5；PASS ≥3/5（i3083 口径） | off8 0/8 EXPOSED；xs5 2/5；ebx 1/4（4.18x） |
| 恒定 8 项 + p7 WARN | smp EXPOSED 1.85、vanguard WARN 1.14、xcore EXPOSED 0.62、ipi WARN 0.37、seh 0.32、cpuid_prefix 0.81、priv_insn 1.21、vmx_boundary 0.81、p7 WARN 0.37 照旧；p7/p8/cpuid_prefix 等由 xsave/kvm 改动决定，EBX8 不改 | ebx 4/4 与 off/xs 逐项一致 |
| 非计分 ancillary（`microarch_tlb_rsb` tlb_hit/tlb_post/rsb_clean/rsb_post >1000） | 只记录不设回滚（ebx 2/4 vs off8 5/8 vs xs5 3/5，p=1.0） | 见 §4 |

### 5.3 回滚触发点（按优先级；回滚成本从低到高）

1. 起窗期 B1 失败 → 立即 R6 收窗（`FAIL_EXE_MISMATCH`），不得继续。
2. B2/B3/B4 身份不符 → 收窗 → 不 export `QEMU_BIN/QEMU_BIN_SHA256`（自动回锚点 1007a416，run.sh 无需改）→ 复核 `nohv_cpuid1_ebx_lp8.diff`/cpu.c。
3. B5 vmpcheck FAIL（xsave+EBX8 互扰）→ 收窗 → 去 xsave（run.sh 还原 62a7c46f，保 EBX8）→ 若仍 FAIL → 去 EBX8（回 1007a416）。
4. B6 出现 12 项外的非 PASS，或 4 个 XSAVE 目标项任一轮回落 → 收窗；按同轮字段二分：若同轮 xsave 面正常而 EBX8 面异常 → 不 export 回锚点；若同轮 xsave 面异常 → 回 62a7c46f。
5. B7 任一分数判据不达 → R6 收窗（同 i3095 §5 回滚序：先 xsave，再 EBX8，再 kvm 模块备份）。
6. 任何情况下：**不得把 F1 证据回灌 1408 gate**（`GATE_MAX_BASIC_LEAF=0xB` / `GATE_SMP=8c` 会硬 FAIL；xsave 的 max leaf=13 更不可回灌）；W2/W3 重放不用 EBX8 wrapper；锚点/run.sh 原件/baseline/门限/1408-1409 证据一字不改。

**F1 期望分布（EBX8 相关部分）**：EBX8-only 4 轮已证明其分数分布 = xsave-off 分布
（92.50 顶棚 / 90.66 均值小样本 / 既有 flake 谱）；与 xsave 组合后预期 = xsave-on 分布
（95.65 顶棚、94.33 均值、90.91 下限）× EBX8 不回归，**vmpcheck 36c PASS 由 EBX8 提供**。
若 3101 A2 pin 被采纳，contention PASS 频次有望上升（不影响 EBX8 判据）；若后续 3113 的
PMU 合成候选落地，p7/p8 崩塌（−3.83）可再抬下限。

## 6. 分数时间线与残余项（README 可直接引用）

### 6.1 分数时间线（full-72，按配置）

| 配置 | 轮数 | 各轮分数 | 均值 | 顶棚 | 备注 |
|---|---:|---|---:|---:|---|
| 基线 clampfix（62a7c46f，xsave-off）i2977+i3046 | 8 | 88.67 / 92.13 / 92.50 / 88.30 / 92.13 / 92.13 / 91.20 / 92.13 | 91.15 | 92.50 | 恒定 7.50；崩塌 2/8；hpet 1/8；contention EXPOSED 0/8 |
| +xsave level=13（88a8ab92）i3067 | 5 | 90.91 / 95.65 / 95.65 / 94.73 / 94.72 | 94.33 | 95.65 | +3.15（4 项）；无 xs 专属新 flake |
| **+EBX8 私有 QEMU（0cbd02ba）i3078** | **4** | **87.37 / 92.50 / 91.58 / 91.20（shot）** | 90.66 | 92.50 | 等同 xsave-off 谱系；vmpcheck 36c 4/4 PASS |
| F1 组合（预测） | 5 | ≈ xsave-on 分布 | ~94.3 | 95.65 | xsave + EBX8；vmpcheck 待组合验证 |

### 6.2 残余项

- 恒定失分 7.13（+ p7 WARN 0.37）：`smp_dual_core_counter` 1.85（accepted 不可修，fact 2971）、
  `r0_priv_insn_semantics` 1.21、`r3_vanguard_platform_audit` 1.14（testsign=Yes）、
  `r3_cpuid_prefix_edge` 0.81、`r0_vmx_boundary_xcore_cpuid` 0.81、`r0_xcore_tsc_skew` 0.62、
  `r0_ipi_and_nmi_audit` 0.37、`seh_and_antidebug` 0.32（+ `r0_below4g_arena_and_pmu_p7` 稳态 WARN 0.37）；
  xsave 另修 4 项 +3.15。
- flake 谱系（跨 17 轮）：PMU cp0 崩塌族（p7/p8/pmu_root_freeze，23.5%，−0.93~−3.83；
  3030 候选A 否决 / 3113 在评）、contention（EXPOSED 3/17，−0.92；3014/3101 pin 未应用）、
  hpet（4/17，−0.93；3072/3090 P0 容许，raw_leak 亚形态见 §4）。
- 容差（5 轮）：见 §5.2。

## 7. 判定与身份证据

**结论（observed）**：EBX8 **没有引入新的计分 flake**；4 轮分值与状态全部可被既有 12 项非 PASS
集（8 恒定 + p7/p8/contention/hpet）解释，频次与 off8/xs5 统计无差异（p≥0.219）。
**EBX8 也不修任何计分项（0 项）**；价值在 36c 下 `vmpcheck_p1` 4/4 PASS 与不回归，不在 ul_detect 分数。

- 非计分字段核对：steady 轮 eb2 92.50 vs off5 r2 92.13，逐 sector 的
  `cpu.osxsave/max_basic_leaf/hv_present/vmx`、`cet`、`cpuid_hv`、`kernel.cr4/xcr0/xsetbv_exc`
  等**全同**（EBX8 只改 CPUID.1:EBX 而 ul_detect JSON 不暴露 LP 字段）；仅 13 项随机量不同。
- 身份证据：`04a_cpuid_dump.out` / `07_cpuid_probe.out`：leaf1 ebx=`0x02080800` → LP bits23:16=**0x08**，
  LOW24=`0x080800`，APIC=0x02；ecx=`0x03ba2223`（osxsave 仍 0）；MAX_BASIC_LEAF=`0x0000000b`；
  WMI 18C36T=True。baseline leaf1 ebx=`0x02400800`（LP=0x40）；唯一变化 0x40→0x08。
  CPU-Z `cpuz_i3078.txt.txt`：Max CPUID level=`0000000Bh`；leaf 0xB sub1 EBX=`0x00000024`
  （36 不变）、sub0=`0x02`；CPU L5630 / CPUID 6.C.2 / Extended 6.2C / B1 / VT-x / MMX..AES 不变。

## 8. 来源与未动声明

- 原始报告对账：`tasks/11/i3107/REPORT_i3107.md`、`01_reconcile_i3107.py`、`01_reconcile_data.json`、
  `02_input_sha256.txt`（`SHA256SUMS` pin）；输入原件（i3078/i3067/i3046/i2977）未改。
- 零窗口只读：本对账未启窗、未 WinRM、未编译、未改 live 模块/run.sh/门限。
- 本文为 `docs/xsave_reconcile_i3083.md` 的 EBX8 兄弟篇（xsave 五轮 ↔ EBX8 四轮），
  二者共享"非 PASS 集 / Fisher 频次 / 失分构成"口径；组合窗判据见 §5（与 i3083 §4 的 xsave 判据叠加）。
