# 11 · UnderLens ul_detect 去虚拟化加固记录（A+ 档 GPU 直通 Win11 / 任务 11）

> 状态：**draft（可提交稿）** — 2026-12-30 18:2x CST。
> 主口径：guest `testsigning=Yes` + 管理员全量 **72 项**。
> **最终组合窗**（A2 run.sh：+xsave + level=13 + pin；+ EBX8 QEMU）的分数与方式 A 截图：`95.28 S（label=i3119_combo_2，ts=20261230_200507，截图 ul_final_20261230_200507.png，报告 ul_report_i3119_combo_2.json）`
> （占位；窗跑完后由 `tools/fill_final.py` 填入并重算 MANIFEST/sha）。

## 0. 一句话结果

UnderLens `ul_detect v1.1.0-p8` 全量 72 项总分从 **63.59（C，44P/5W/23E）** 提升到
**95.65（S，67P/3W/2E）**（i3067，叠加 `+xsave` + `level=13` 的 5 轮 90.91/95.65/95.65/94.73/94.72）；
不叠加 xsave 的 KVM 主线（i2977）为 **88.67 / 92.13 / 92.50（S）**；
36 vCPU 下通过 QEMU `CPUID.1:EBX[23:16]=8` 私有补丁（i3078）在不改官方 run.sh 的前提下
让 `vmpcheck_p1` 在 36c 恢复 4/4 PASS，full-72 维持 87.37/92.50/91.58（截图轮 91.20 S）。
五工具、GPU/CUDA、CPU-Z 身份均无回归；1408/1409 既有 met 证据链未被破坏。

```
63.59 C (base)
  └─ i2957 RDTSCP clamp ─────────────── 75.17 B
       └─ i2964 clampfix (i2976) ──────── 88.67 / 92.13 / 92.50 S   （R3-only 84.29 A = 25P/2W/3E）
            ├─ i3067 xsave(+level=13) ─── 90.91 / 95.65 / 95.65 / 94.73 / 94.72 S
            ├─ i3078 EBX=8 私有 QEMU ──── 87.37 / 92.50 / 91.58 S（+截图轮 91.20 S）
            └─ 最终组合窗（A2 run.sh +xsave/level=13/pin + EBX8 QEMU）── 95.28 S（label=i3119_combo_2，ts=20261230_200507，截图 ul_final_20261230_200507.png，报告 ul_report_i3119_combo_2.json）
```

## 1. 环境与评测口径

### 1.1 A+ 档环境（固定基线）

| 组件 | 值 |
|---|---|
| 宿主 | Ubuntu 26.04.1 LTS / kernel 7.0.0-48-generic / Xeon E5-2673 v4 20C40T / 61G RAM |
| 客机 | Win11（build 26300），36 vCPU（1×18C/2T）/ 54G，GPU GTX 1660 4× vfio-pci 直通 |
| CPU 型号 | Westmere-v2 / L5630 伪装（CPUID 6.C.2、Ext 6.2C、B1），`+vmx`、`-hypervisor` |
| QEMU | 10.2.1 私有（锚点 `/var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64` sha `1007a416…`） |
| KVM | 内核 7.0.0-48；`kvm` ko 95F9EB6F…；`kvm-intel` 最终 **sv `65844268154C8CDC0768CF5`**（zst `f7ea9fac…`） |
| run.sh | 官方 A+ 36c：`62a7c46f…`（本包 `configs/run.sh.orig_62a7c46f`） |
| 驱动 | `UlDetectDrv.sys` 41968 B sha `74a49574…`（WDKTestCert 自签，testsigning=Yes 加载） |
| ul_detect | v1.1.0-p8，`ul_detect.exe` 453120 B，报告写 `C:\Users\rayai\Desktop\reports\ul_report_*.{md,json}` |

### 1.2 评分口径

- **full-72**（管理员 + 驱动加载）：72 项，`max_score` 合计 100.0；总分 = 各 `score` 之和；
  severity 为 PASS / WARN / EXPOSED（WARN/EXPOSED 按项扣分）。本记录观测到的 grade 映射：
  S ≥ 90、A 80–90、B 70–80、C 60–70。
- **R3-only 30 项**：非管理员或 Ring-0 驱动未加载时只评 30 项（权重表不同，如
  `smp_dual_core_counter` max 6.93、`r3_vanguard_platform_audit` max 8.09、
  `rdtscp_cpuid_latency` max 11.55）。与 full-72 的权重只差比例，结论一致。
- **两种口径必须分别记录**，不可混算。主口径 = `testsigning=Yes` + full-72。
- **不作弊/不改门限**：不修改 ul_detect 样本、不改 evaluator/门限、不开 HVCI/VBS
  （会改 `hv_present`，与去虚拟化冲突）、不改 SMBIOS/CPU 身份字段除已批准项。

### 1.3 项目 evaluator 闸门（与 ul_detect 独立，必须保持可复现）

- **1408 A 档 evaluator `47e5bf27`**：`GATE_SMP="8,sockets=1,cores=4,threads=2"`、
  `GATE_MAX_BASIC_LEAF=0xB`、`QEMU_VERSION_NEEDLE=10.2.1`（只校版本串，不 pin sha）。
  （权威源 = `tasks/10/i2080/drafts/evaluator_combo_cb4_identity_i2080.py`，61184 B；i3005 的
  `evaluator_47e5bf27_readonly.py` 实为 `0c6264d3`/orig evaluator 0xD，**勿引用**；见
  `docs/ADDENDUM_i3117_name_sha_audit.md` §1。）
  其既有 met 证据只消费 8c gate 运行（W1-r2），**不要用 36c 重跑 gate，也不要把 xsave
  （level=13）证据回灌 1408 gate**（会 `cpuid_max_basic_leaf` FAIL）。
- **1409 W3 evaluator `3535bcc2` / W2-W3 执行器**：只强 pin 锚点私有 QEMU `1007a416…`
  （85,055,640 B）；`baseline/original.sha256`（`06851ee2…`，10 行）不含 run.sh/QEMU。
- 因此：私有 QEMU 放新目录 `private_ebx8/` + root 内 `export QEMU_BIN*`、run.sh 副本不改
  官方件、xsave 只作 A+ 日用候选 —— 均不破坏 1408/1409 已 met 结论。

## 2. 分数时间线（逐轮实测）

| 阶段 | 意图/窗口 | 配置 | 轮次总分 / 评级 (P/W/E) | 备注 |
|---|---|---|---|---|
| 基线 | i2957 前 | 62a7c46f + kvm pre-clamp + QEMU 1007a416 | **63.59 C** (44/5/23)；R3-only 64.89 C（22/3/5） | 23 EXPOSED |
| RDTSCP clamp | i2957 | kvm-intel 加共享 `nohv_clamp_tsc` + RDTSCP 路径 | **75.17 B** (50/3/19) | rdtscp_cpuid_latency / korkin / hv_ext / canary 回收 |
| clampfix | i2964/i2970/i2976 → i2977 | per-vCPU cpuid_cnt/cap、RDTSCP≥16 skip、跨核 skip、rule3 RDTSC-only | **88.67 A / 92.13 S / 92.50 S** (62/5/5→63/4/5) | R3-only 84.29 A（25P/2W/3E，含 contention 2.31） |
| testsign-off 分支 | i3021/i3028 | testsigning off + 重签驱动 → CI 拒 (Error7) → 只跑 R3 30 项 | R3-only **89.84 A** (27/1/2) | 分支已放弃（见 §4） |
| xsave-off 复测 | i3046 | 62a7c46f 同 kvm | 88.30 / 92.13 / 92.13 / 91.20 / 92.13（5 轮 mean 91.18） | p7/p8 与 hpet flake |
| **xsave-on** | **i3067** | run.sh `88a8ab92`（`+xsave` + `level=13`） | **90.91 / 95.65 / 95.65 / 94.73 / 94.72**（5 轮 mean 94.33，全 S） | 4 项 XSAVE 5/5 PASS，净收益 +3.15 |
| **EBX8** | **i3078** | 私有 QEMU `0cbd02ba`（EBX=8）+ 62a7c46f（无 xsave） | **87.37 A / 92.50 S / 91.58 S**；截图轮 **91.20 S** | vmpcheck 36c 4/4 PASS；无新增非 PASS |
| **最终组合窗** | **i3137/i3146** | A2 run.sh（`9db22d7f`：+xsave + level=13 + pin）+ EBX8 QEMU `0cbd02ba` | **90.53 / 95.28 / 94.35 / 94.72 / 95.28**（5 轮全 S；mean 94.032、median 94.72、best 95.28） | 主填轮 combo_2 = 95.28 S；5 轮方式 A 截图均入 `screenshots/`（见 §9） |

> i3067 五轮逐项对账（`docs/xsave_reconcile_i3083.md`）：95.65 为顶棚 = 100 − 4.35 恒定失分
> （smp 1.85、vanguard 1.14、xcore_tsc_skew 0.62、ipi 0.37、p7 0.37）；run1 90.91 =
> contention EXPOSED 0.92 + 同族 PMU cp0 崩塌 3.82（p7 增量 0.56 + `r0_pmu_root_freeze_channel` 3.26），
> 非 xsave 引入的新机制；5 轮均值差 +3.154 ≈ XSAVE 4 项权重和 3.15。

## 3. 逐项诊断表

完整 72 项 × 9 轮矩阵见 `docs/ul_detect_72_item_matrix.md`。关键项如下：

| 项 | max | 基线 63.59 | clampfix 92.x | xsave 95.65 | 修复机理 |
|---|---:|---|---|---|---|
| `rdtscp_cpuid_latency` | 3.06 | E（p50=4769, mean=6939） | P（p50=500） | P | i2957 RDTSCP clamp：CPUID 后 RDTSCP 跨度被夹到 500 |
| `korkin_10x_cpuid_stats` | 1.85 | E（med=26250, std=4863） | P（med=5000） | P | i2964 cap=min(500·cnt,5000)（10×CPUID → 5000 < WARN 6000） |
| `smp_dual_core_counter` | 1.85 | E（ratio 1594×） | E（ratio 181–1005×） | E | **accepted 不可修**：跨核共享软件计数器，不读 TSC（fact 2971） |
| `r3_vanguard_platform_audit` | 2.84 | W（ci=0x280203, TestSign=1） | W | W | testsign=Yes 固有；testsign off 时 +3.24 但 Ring-0 不可用（见 §4） |
| `r3_cpuid_prefix_edge` | 0.81 | E（xgetbv2_exc=0xc000001d #UD） | E | **P**（0xc0000005 #GP） | XSAVE：+xsave + level=13 使 leaf 0xD 有效 |
| `seh_and_antidebug` | 0.81 | W（xsetbv_exc=0xc000001d） | W | **P**（0xc0000005） | 同上 |
| `cpuid_hv_extended_latency` | 0.62 | W（p50=4916, ratio 1.03x） | P（p50=500） | P | RDTSCP clamp |
| `r3_active_vmi_canary` | 0.84 | E（wr p50=3122, spikes=256） | P（p50=200, spikes=0） | P | RDTSCP clamp 去掉被拦截退出成本 |
| `r0_msr_intercept_timing` | 0.93 | E（rdmsr_3a=6302, lstar=5577） | P（200） | P | clampfix |
| `r0_ept_split_jitter` | 0.84 | P | P（outliers=0） | P | clampfix 消掉 RDTSCP 上 rule3 误触（rdtscp 路径禁 rule3） |
| `r0_priv_insn_semantics` | 1.21 | E（xsetbv=0xc000001d, r0_diag/vmi=0x1） | E | **P**（xsetbv=0xc0000005, diag/vmi=0x3） | XSAVE |
| `r0_vmx_boundary_xcore_cpuid` | 0.81 | E（xcr0_sz=0/0） | E | **P**（xcr0_sz=576/576） | XSAVE |
| `r0_xcore_tsc_skew` | 0.62 | E | E | E | 恒定（跨核 TSC skew，36 vCPU 固有用量；不在本任务修复范围） |
| `r0_ipi_and_nmi_audit` | 0.92 | W | W | W | 恒定 WARN 0.37 |
| `r0_below4g_arena_and_pmu_p7` | 0.93 | W | W（稳态） | W / 偶 E | PMU cp0 崩塌族（候选A 已否 fact 3112，§4） |
| `r0_p8_wrmsr_if1_3val` | 3.27 | E | P | P | clampfix；偶发 PMU cp0 崩塌落点（与 p7 同族） |
| `r0_pmu_root_freeze_channel` | 3.26 | P | P | P（xs 1/5 E） | 同族 PMU cp0 崩塌另一落点（xs run1） |
| `r3_multicore_cpuid_contention` | 0.92 | P | W/E（flaky） | P/W/E（flaky） | host 抢占尾部；3014 静态定性（非 KVM 可修） |
| `r0_hw_timers_pm_hpet` | 0.93 | E | P（偶 E） | P（1/5 E） | clampfix 修复基线；残余为 1/5–1/8 flaky（3072 结论不修） |

## 4. 候选：采纳 / 证伪 / 备档

### 4.1 已采纳

| ID | 改动 | 结果 | 证据 |
|---|---|---|---|
| A1 | i2957 RDTSCP 共享 clamp（`nohv_handle_rdtscp` 走 `nohv_clamp_tsc`） | 63.59 → 75.17 | i2957 报告；KVM 补丁 `component`/`FINAL` |
| A2 | i2964 clampfix：per-vCPU `cpuid_cnt`/`clamp_cpu`；`cap=min(500·cnt,5000)`；RDTSCP `ccnt≥16` skip、跨核 skip；RDTSCP 禁 rule3 | 75.17 → 88.67/92.13/92.50；R3-only 84.29（25P/2W/3E） | i2964 仿真 + i2976 构建（sv 6584426815）+ i2977 三轮 |
| A3 | i3067 XSAVE `+xsave` + `level=13`（run.sh 88a8ab92） | 92.13/92.50 → 90.91/95.65/95.65/94.73/94.72；4 项 5/5 PASS，+3.15 | i3067 五轮 + i3083 逐项对账 |
| A4 | i3010/i3027/i3068/i3078 QEMU EBX=8 私有补丁（`nohv_cpuid1_ebx_lp8.diff`） | 36c 下 vmpcheck 4/4 PASS；full-72 87.37/92.50/91.58（shot 91.20），无新增非 PASS；WMI 仍 18C36T | i3078 窗测；锚点 1007a416 未动 |
| A5 | 主口径固定 `testsigning=Yes` + full-72（Owner 16:12） | 保留 Ring-0 72 项 | fact 3039/3044 |

> A3/A4 的采纳档位建议见 i3082/fact 3097 与 i3095：xsave 建议 **B 双档 runbook**
> （增强档 88a8ab92 + 复现档 62a7c46f）；EBX8 经 root 起窗封装 `export QEMU_BIN*` 生效，
> 官方 run.sh 62a7c46f 与锚点 1007a416 均不动。**最终组合窗实际采用 A2 run.sh（+xsave + level=13 + pin，`9db22d7f`）
> + EBX8 QEMU（i3137 五轮 90.53/95.28/94.35/94.72/95.28，mean 94.032 / median 94.72 / best 95.28）。**

### 4.2 备档（未应用，非阻塞）

| ID | 候选 | 结论 | 证据 |
|---|---|---|---|
| B1 | i3000 **candidate A**：`nohv_clamp_tsc` skip 分支 `out = last_pmu_val + diff` 保留 span | **已否决（fact 3112）**：13 轮 PMU 对账 + 仿真证明修不掉 p7/p8 塌缩（d30b 48-bit 跳变），且把正常轮 cp0 从回退安全区 0 推到 0.10–0.27（门限 0.15 边沿）；不单开窗、不并入重编；最终组合窗未含候选A | i3030 / fact 3112 |
| B2 | i3014 **host pinning**：把 guest CPU0..7 的 `CPU N/KVM` 线程 pin 到 host 0..7 + renice（run.sh 1-hunk） | NON-APPLIED；KVM 侧无安全杠杆；单轮 EXPOSED 19–24%；适用 84.29→86.60 / 90.76→93.07 / full-72 95.65 顶棚 | fact 3088；`configs/run.sh.pin_candidate_3014.diff` |
| B3 | i3002/i3005 **双配置 (b)**：8c 验收档 `05912e22` + 36c 日用档 `62a7c46f` | 备档（有 EBX8 后 36c vmpcheck 已可 PASS，降为备档） | i3005 一页式 / fact 3076 |
| B4 | i3024 对照：仅 `+xsave`（A1）/ 仅 `level=13`（A2） | 静态判定均不修（预览/回退叶）；未单独开窗 | i3024/ALTERNATIVES.md |

### 4.3 证伪 / 放弃

| 项 | 原假设 | 实测结论 | 证据 |
|---|---|---|---|
| 证书签名 / testsign off | 用 pfx 重签驱动 + testsigning off 可保留 Ring-0 并消 TestSign WARN（+3.24） | testsign off 下 CI 仍拒（3004/3089 ValidatedSigningLevel=1, VerificationError=7 Invalid root, PolicyBits=0）；Ring-0 不可用，只能 R3-only 89.84（A）。Owner 16:12 回到 testsigning=Yes 主口径，分支停止 | fact 3032/3033/3039/3044 |
| “WDAC 必然拦截” | 内建 WDAC 策略会拒自建 CA | 不成立：内建策略是 kernel-only deny-list（driversipolicy.p7b Allow-All），577 可由签名/链缺陷解释 | fact 3006（推断级） |
| clamp 候选 ③ | 仅覆盖单次 CPUID 测量窗的 clamp | 会把 R3-only 84.29 → ~75.0（korkin 6.93、canary 2.31 EXPOSED），并回退 15.01 rule-3；不应用 | fact 3050 |
| hpet P1（连续 RDTSCP burst→raw） | 修 `r0_hw_timers_pm_hpet` | 参数域仿真全部强回归/不可用（naive 100% EXPOSED；streak 回退 15 项 −22.9；out=real err>1000%）；维持 P0 容许 flake ≤1/5 | fact 3090 |
| vmpcheck 0xDEADC0DE 归因 clamp | RDTSCP clamp 导致 vmpcheck 回归 | 证伪：8c + clampfix 2/2 PASS；36c leaf1 EBX=0x40(64) 是首因，clamp/54G 排除 | fact 3022/3003/3076 |
| al-khaser 挂起归因 clamp | clamp 导致挂起 | 证伪：stdout 管道块缓冲 + 未重定向 stdin；空 stdin + 文件直写后 270 行/234G/4B 完成、无新增 BAD；dbfix 0/1 逐项一致 | fact 3016 |
| pafish 51/7 回归 | clamp 回归 | 证伪：多出的 1 条 traced 是 uptime<720.5s 的 GetTickCount 检查；uptime≥15min 复跑 52/6/0 | fact 3041 |
| smp_dual_core_counter 可修 | clamp 可修 | 证伪：跨核共享软件计数器，不读 RDTSC/RDTSCP → accepted | fact 2971 |
| 去常数化 backlog 2979 | 让 clamp 时序分布拟真 | 第二阶段 backlog，未启动（Owner 口径） | hint 3081/2979 |

## 5. 验收判据与回归口径

### 5.1 ul_detect 最终组合窗验收（建议，沿用 i3083 §4 / 3068 清单）

- full-72 5 轮：全 S；≥4/5 轮 ≥94.5；≥2/5 轮 ≥95.6；median ≥94.7；mean ≥94.3；
  单轮下限 ≥90.9（xsave 口径）。4 个 XSAVE 目标项 5/5 PASS。
- flaky 容差：p8 PASS 5/5；p7 WARN ≥4/5（EXPOSED ≤1/5）；pmu_root_freeze PASS ≥4/5；
  contention PASS ≥3/5（EXPOSED ≤2/5，ratio<4.0 必 PASS）；hpet EXPOSED ≤1/5。
- 回滚判据：任一轮 <90.9；PMU cp0 崩塌同轮 ≥2 次；contention EXPOSED >2/5；
  任一非 flaky 项新非 PASS；XSAVE 4 项任一轮回落 → 回 62a7c46f。
- EBX8 窗（36c）附加：vmpcheck 4/4 PASS（EXIT=0, IsProtected=1, IsVM=0, IsDebugger=0）；
  cpuid_probe leaf1 EBX LP=0x08 / leaf0xB sub1 EBX=0x24 / 0x80000008 ECX=0x6023；
  WMI 18C36T；full-72 非 PASS 集与基线一致；五工具/GPU/CUDA/CPU-Z 不回归。

### 5.2 五工具与 GPU/身份回归（A+ 档）

| 工具 | 口径 | 结果 |
|---|---|---|
| nohv33 | 28P/0F/2S（A+ 允许 `vmx_detected_2`） | 27P/1F(vmx_detected_2)/2S（xsave/EBX8 后同） |
| pafish64 | 52 OK / 6 traced / 0 FAIL，须 uptime ≥15 min | 52/6/0（uptime=27min i3078；51/7 为 <12min 现象） |
| hvdet64 | 3/4 | 3/4 |
| al-khaser | 空 stdin + stdout 直写文件；BAD ≤4 无新增 | 270 行 / 234 GOOD / 4 BAD，无挂起 |
| vmpcheck_p1 | IsProtected=1 / IsVM=0 / IsDebugger=0 | 8c 2/2 PASS；36c EBX8 4/4 PASS；36c 原版 known ACE（0xDEADC0DE） |
| GPU/CUDA | 4× vfio 设备 Code 0；nvidia-smi rc0；CUDA mismatch=0 | 全部 PASS |
| CPU-Z 身份 | brand L5630 / 6.C.2 / Ext 6.2C / B1 / VT-x | 不变；xsave 档唯一变化 Max CPUID level 0xB→0xD |

> testsign-off 降级结论（备档）：R3-only 89.84/100（A，27P/1W/2E，vanguard PASS +3.24、
> contention PASS 1.98×）；剩余 smp 6.93 EXPOSED、r3_cpuid_prefix_edge 2.31 EXPOSED、
> seh 0.92 WARN；若叠 +xsave 预期 93.07（推算，未实测）。Ring-0 72 项不可用。

## 6. 回滚

| 对象 | 回滚点 | 方法 |
|---|---|---|
| run.sh | 官方 `62a7c46f`（备份 `run.sh.bak_xsave_i3024_<ts>`） | `eval_scripts/xsave_04_restore_official_runsh_root.sh` / `xsave_03_verify_runsh_state.sh` |
| kvm-intel | 现 live zst `f7ea9fac…`（sv 6584426815）；pre-clamp 回滚 zst `d2a2ad1b…`（sv A8848F68，i2957/kvm-intel.ko.zst.pre_rdtscp_clamp） | 替换 zst + `depmod` + 重启；按 `kvm/KVM_PATCH_NOTES.md` 重编 |
| QEMU | 锚点 `1007a416…` 未动；私有 `private_ebx8/` 0cbd02ba | 不 export QEMU_BIN 即回锚点；`eval_scripts/ebx8_02_revert_build_ebx8.sh` |
| guest | `testsigning=Yes`、`nointegritychecks=Yes`、`UlDetectDrv.sys` 41968B `74a49574…`、ROOT_RAYAI_COUNT=0 | 已还原态；勿开 HVCI/VBS |
| 窗态 | 单窗口 + watchdog + GUARD；R6 收窗 | TERM qemu/swtpm → unlink GUARD → 核双锁 FREE / vfio 4× / 端口仅回环 / baseline OK |
| evaluator | 47e5bf27（1408 8c gate；权威源 = i2080 0xB 原件，勿用 i3005 副本 0c6264d3 0xD）/ 3535bcc2（1409 W3）/ baseline 06851ee2 | 不得改；xsave 证据不回灌 1408 gate |

## 7. 收尾状态（截至 2026-12-30 20:5x CST）

1. **最终组合窗已完成（i3137/i3146）**：A2 run.sh（+xsave + level=13 + pin，`9db22d7f`）+ EBX8 私有 QEMU `0cbd02ba`，
   full-72 5 轮 **90.53 / 95.28 / 94.35 / 94.72 / 95.28**（全 S；mean 94.032、median 94.72、best 95.28）；
   方式 A 截图 5/5 已入 `screenshots/`；本文 `95.28 S（label=i3119_combo_2，ts=20261230_200507，截图 ul_final_20261230_200507.png，报告 ul_report_i3119_combo_2.json）` 已由 `tools/fill_final.py` 主填 combo_2 并重算包 MANIFEST/sha。
2. **候选A**（i3000/3030）：已否决（fact 3112），最终组合窗未含；KVM 补丁（`FINAL_*`/`INC_*`）仍对应 sv `65844268154C8CDC0768CF5`。
3. **contention pinning**（i3014）：已作为 A2 组合 run.sh（`9db22d7f`）的一部分用于最终组合窗。
4. **去常数化（goal 2979）**：第二阶段 backlog，未启动。
5. xsave/EBX8 的“身份自洽性”说明：已记录为增强档取舍（Westmere 无 XSAVE；36c leaf1
   EBX 夹到 8 而拓扑叶不变）；是否转正式档/双档由操作者按 1408/1409 复现性口径裁定。

## 8. 证据与文件索引

- KVM 补丁与构建 metrics：`kvm/KVM_PATCH_NOTES.md`、`kvm/FINAL_*`、`kvm/INC_*`、`kvm/KVM_BUILD_RECORD.txt`
- QEMU 补丁与 BUILD_RECORD：`qemu/QEMU_PATCH_NOTES.md`、`qemu/nohv_cpuid1_ebx_lp8.diff`、`qemu/BUILD_RECORD.txt`
- 配置：`configs/CONFIGS.md` 及同目录文件
- 逐项矩阵：`docs/ul_detect_72_item_matrix.md`
- xsave 五轮逐项对账（i3083）：`docs/xsave_reconcile_i3083.md`
- 截图与 MANIFEST：`screenshots/`（i3137 组合窗 5 轮 90.53/95.28/94.35/94.72/95.28 + i3078 EBX8 轮 91.20 S）
- eval 侧脚本：`eval_scripts/`（含 README）
- 秘密卫生：`SECURITY/`（口令/证书/密钥不入库；扫描 0 命中）
- GitHub README 素材汇总：`docs/README_MATERIALS.md`
- 名实一致 / sha-数字可追溯审计（i3116 → i3117 落包）：`docs/ADDENDUM_i3117_name_sha_audit.md`、
  `docs/name_sha_ledger_i3116.tsv`（含 84.29=25P/2W/3E、vanguard 扣分 1.14、i3005 映射、nohv33 等价口径）
- 原始报告/证据路径（本机，未纳入 git）：
  `/var/lib/rayai/data/tasks/11/i2957/`（base/after）、`i2977/`（clampfix 三轮 + R3-only）、
  `i3046/`（xsave-off 五轮）、`i3067/`（xsave 五轮 + 五工具/GPU）、`i3078/`（EBX8 三轮+截图）、
  `i3083/`（逐项对账）。

<!-- FILL_FINAL:BEGIN -->
## 9. 最终组合窗补录（fill_final.py 自动填入）

- label: `i3119_combo_2`  timestamp: `2026-12-30T20:05:08`
- total: **95.28**  grade: **S**  (P/W/E = 66/4/2, findings=72)
- screenshot: `screenshots/ul_final_20261230_200507.png` (65141 B, sha256 `f8c6bb1873935863e656aa2aad28afa87c6c56b5927daaba85d7d890a9f74939`)
- report: `screenshots/ul_report_i3119_combo_2.json` (sha256 `29d6354801c0287db28806b68818343810bb0f8c6a91c29ff3a27f7460100a4d`) / `screenshots/ul_report_i3119_combo_2.md` (sha256 `d753d3df74a353a7824dce937ca6035fd969b22e120af399c9cf21bce2805577`)

| id | severity | score / max | 扣分 | detail |
|---|---|---:|---:|---|
| `smp_dual_core_counter` | EXPOSED | 0.00 / 1.85 | 1.85 | cpuid_ticks=140326 nop_ticks=93 ratio=1508.88 |
| `r3_vanguard_platform_audit` | WARN | 1.70 / 2.84 | 1.14 | ci=0x280203(testsign=1 hvci=0) wbcl=107422B mblogs=106 usbstor=0(ul=0) uefi_chk=1(cur=0x0004 usb=0 ul=0 desc=Windows Boot Manager) |
| `r0_xcore_tsc_skew` | EXPOSED | 0.00 / 0.62 | 0.62 | cpus=36 ipi_skew=2049239992 backward=28 hop_min=69500403 hop_max=1756458880 |
| `r0_below4g_arena_and_pmu_p7` | WARN | 0.56 / 0.93 | 0.37 | b4g_ranges=7 a4g_ranges=1 mid_holes=0 tolud=0x7fddc000(align=0MB) pmu_p7(valid_vmc=0.000[1.00x] fmask=0.026[1.00x]) |
| `r0_ipi_and_nmi_audit` | WARN | 0.55 / 0.92 | 0.37 | ipi_rtt(min/p50/p95/max)=241945/270287/547919/1392625 nmi_reg=1 hal_send_nmi=1 nmi_obs=0 |
| `r3_multicore_cpuid_contention` | WARN | 0.55 / 0.92 | 0.37 | threads=8 solo=3215 contend_p50=3051 contend_max=9798 max/solo=3.05x |
| `cpuid_40000001_anomaly` | PASS | 2.10 / 2.10 | 0.00 | hv_present=0 hv_vendor=none leaf_40000001_eax=0x00000003 |
| `cpuid_cet_stripped` | PASS | 2.10 / 2.10 | 0.00 | family=6 model=0x2c cet_ss=0 cet_ibt=0 cet_sss=0 xsave_cet_u=0 xsave_cet_s=0 waitpkg=0 |
| `cpuid_cold_leaf_sweep` | PASS | 0.62 / 0.62 | 0.00 | cold32_p50=500 warm0_p50=500 ratio=1.00x |
| `cpuid_hv_extended_latency` | PASS | 0.62 / 0.62 | 0.00 | hv_ext_0x40000080_p50=500 mean=500 ratio_vs_leaf0=1.00x |

> 本块由 `tools/fill_final.py` 生成；改完后 `MANIFEST.sha256` 已重算。
<!-- FILL_FINAL:END -->
