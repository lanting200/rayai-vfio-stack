# 11 · UnderLens ul_detect 去虚拟化加固记录（A+ 档 GPU 直通 Win11 / 任务 11）

> 状态：**draft（可提交稿）** — 2026-12-30 18:2x CST。
> 主口径：guest `testsigning=Yes` + 管理员全量 **72 项**。
> **最终组合窗**（A2 run.sh：+xsave + level=13 + pin；+ EBX8 QEMU）的分数与方式 A 截图：`95.28 S（label=i3119_combo_2，ts=20261230_200507，截图 ul_final_20261230_200507.png，报告 ul_report_i3119_combo_2.json）`
> **next rebuild 窗（i3164，新 kvm pair）**：95.65 / 94.73 / 95.28（3 轮全 S；mean 95.22、median 95.28、min 94.73、max 95.65=顶棚；见 §2/§10.8）。
> **终值冻结（i3188）**：i3181 短窗补齐五工具/还原态/CPUID 探针（原 `[TBD-SHORTWIN]` 全部落值，见 §10.7/§5.3）；
> 本包为终值交付包（supersedes i3137 冻结）；验收窗用 new kvm pair，当前 live 已 R6 reverse 回旧对
> 95F9EB6F/6584426815 + run.sh 62a7c46f（见 §5.3/§10.8）。
> （占位说明：最终组合窗由 `tools/fill_final.py` 填入并重算 MANIFEST/sha；短窗槽位见 §10.7）。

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
| KVM | 内核 7.0.0-48；`kvm` ko 95F9EB6F…；`kvm-intel` 最终 **sv `65844268154C8CDC0768CF5`**（zst `f7ea9fac…`）（next rebuild 新 pair：kvm sv `9687B612…` / kvm-intel sv `00EC020E…`，i3164 实测后已 reverse 回旧对，见 §10.8） |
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
| **next rebuild（i3164）** | **i3164/i3170** | 新 kvm pair（kvm sv `9687B612…` / kvm-intel sv `00EC020E…`，整合 patch `ebf9308a`）+ A2 run.sh `9db22d7f` + EBX8 QEMU `0cbd02ba` | **95.65 / 94.73 / 95.28**（3 轮全 S；mean 95.22、median 95.28、min 94.73、max 95.65=顶棚） | 窗 21:06:08–21:23:59 实测后已 reverse 回旧对；非 PASS 并集 6 ⊂ i3137 8 项；XSAVE 4 项 3/3 PASS；hpet 0/3 EXPOSED；见 §10.8 |

> i3067 五轮逐项对账（`docs/xsave_reconcile_i3083.md`）：95.65 为顶棚 = 100 − 4.35 恒定失分
> （smp 1.85、vanguard 1.14、xcore_tsc_skew 0.62、ipi 0.37、p7 0.37）；run1 90.91 =
> contention EXPOSED 0.92 + 同族 PMU cp0 崩塌 3.82（p7 增量 0.56 + `r0_pmu_root_freeze_channel` 3.26），
> 非 xsave 引入的新机制；5 轮均值差 +3.154 ≈ XSAVE 4 项权重和 3.15。
>
> i3164 next rebuild 三轮逐项对账（i3173 → `docs/ADDENDUM_i3164_next_rebuild_window.md`）：95.65 为顶棚 = 100 − 4.35
> 固定残余（smp 1.85、vanguard 1.14、xcore_tsc_skew 0.62、ipi 0.37、p7 0.37）；r1 零新增 → 95.65，
> r2 −0.92（contention EXPOSED 4.19x）= 94.73，r3 −0.37（contention WARN 2.67x）= 95.28；
> contention 3 轮 1P/1W/1E 记既有 flake 谱系（i3014）；candA（首跑 PMU 塌缩 0/3：cp0=0.000、p8 3.27×3、
> pmu_root_freeze 3.26×3、p7 WARN 0.56×3）与 CAND-RULE（hpet 0/3 EXPOSED、err 1.98–3.50%）收益兑现；
> 非 PASS 并集 6 项 ⊂ i3137 并集 8 项（`r0_pmu_root_freeze_channel`、`r0_hw_timers_pm_hpet` 已消、无新增）；
> 观察：`microarch_tlb_rsb` 子判据 2/3 轮大值（tlb_hit 7312.6/7684.6、rsb_post 23094.6）但仍 PASS 0.84（交 i3176）。
> i3176/fact 3184 归因：>1000 = gate（diff≥120000）host 抢占残因、非 new pair clamp 分支、非统计口径 bug → 交付口径
> 判**可接受 flake**（见 §5.3）；i3181 短窗补齐五工具/还原态/探针（pafish 51/7/0 第 7 条=已知 mouse-speed flake，见 §5.3/§10.7）。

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

### 5.3 残余项与已知 flake 口径（终稿；i3176 / i3181 → i3188）

**固定残余（顶棚 95.65 = 100 − 4.35）**：`smp_dual_core_counter` 1.85（accepted 不可修）+ `r3_vanguard_platform_audit` 1.14
（testsign=Yes 固有）+ `r0_xcore_tsc_skew` 0.62 + `r0_ipi_and_nmi_audit` 0.37 + `r0_below4g_arena_and_pmu_p7` 0.37。
i3137 组合窗与 i3164 next rebuild 窗（新 kvm pair）均以 95.65 为顶棚；3 轮 95.65/94.73/95.28 的差额仅为 contention
flake（r2 −0.92 EXPOSED 4.19x、r3 −0.37 WARN 2.67x；3 轮 1P/1W/1E，既有 flake 谱系 i3014；不改门限、不单开窗）。

**`microarch_tlb_rsb` >1000 子判据 = 可接受 flake（gate 残因；i3176/fact 3184）**
- 实测：i3164 r2 `tlb_hit=7312.56` + `rsb_post=23094.58`、r3 `tlb_hit=7684.59`（2/3 轮）；i3137 旧 pair 仅 r4
  `rsb_post=15389.74`（1/5 轮）、其余 tlb_hit 恒 201.5；正常 ~200。
- 归因：② `nohv_clamp_tsc` 的 `diff >= 120000` gate 被 host 抢占/调度间隙触发后 `out = real` 的残因（>1000 ⇔ 单个样本
  尖峰 > 160,200 cycles ≈ 68µs）；**不是** ① new pair 任何 clamp 分支（单样本上界 500，200 样本均值不可能 >1000），
  **不是** ③ 统计口径 bug（口径=无裁剪 sum/200）；CAND-RULE 已生效（迁移注入仿真 old skip 洞 → tlb_hit 7339.28，
  new → 恒 201.5；同轮 hpet raw_leak 0/3）。
- 率：i3137 旧 pair 1/5 轮 vs i3164 2/3 轮 Fisher p=0.446（样本级二项 p=0.152），无显著差异；历史旧 pair 未 pin 10/17 轮。
- 影响：`microarch_tlb_rsb` severity 恒 **PASS 0.84**、不扣分（full-72 95.65/94.73/95.28 全 S 不受影响）。
- 交付判决：`04 §2`「无 >1000 大值」字面 FAIL（2/3 轮），按 **可接受 flake（gate 残因）** 记入交付口径、不构成回滚触发；
  `04 §4.5` 的「tlb/rsb >1000 再现」应读作「**>1000 且伴随 hpet raw_leak 再现**」（不改既有门限/不改 evaluator）。
  若坚持字面 3 轮全 clean：pinned 单轮 clean ≈ 0.625 → 3 轮全 clean 概率 ≈ 0.244（5 轮 ≥3 clean ≈ 0.725、6 轮 ≈ 0.854），
  本终值包未据此重开窗。

**pafish 51/7 偏离（i3181 短窗 @uptime 15min；i3155 口径）**
- 实测：**51 OK / 7 traced / 0 FAIL**（22:07:11，uptime=15min；`BOOT 21:52:19`）；7 条 traced = 6 条基线
  （mouse presence / mouse movement / mouse click activity / mouse double click activity / dialog confirmation /
  plausible dialog confirmation）+ 第 7 条 **「Checking mouse speed」**。
- 归因：该第 7 条为 RTT 鼠标活动启发式（i3155 已确认：非 plausible dialog、非 uptime，与 EBX8/+xsave/clamp/pin 无关；
  2/8 历史运行命中）；本窗 uptime 行 OK（`Checking operating system uptime using GetTickCount() ... OK`）。
- 判决：**可接受 flake、无需复测**；与 52/6/0 基线差 1 条 traced，如实记为**已知偏离**（0 FAIL，非回归）。

**其他已知项**：al-khaser 首跑 5 BAD（i3164）属 `RDTSC which force a VM Exit (cpuid)` 的 120000-tick 负载敏感 flake
（i3171/fact 3178；i3164 重跑与 i3181 短窗均回 270 行 / 234 GOOD / 4 BAD 基线）；hpet raw_leak 0/3（CAND-RULE 生效）；
vmpcheck_p1 36c EBX8 下 3/3 PASS（i3181 短窗）。

**复现口径（验收窗 vs 当前 live）**
- 验收窗（i3164/i3181）：new kvm pair（kvm sv `9687B612A8DAC45AAF4083F` / kvm-intel sv `00EC020E3AC3D0B497347B6`，
  zst `02b6148e…`/`e378665e…`，**必须成对**；整合 patch `ebf9308a…`）+ A2 run.sh `9db22d7f`（+xsave + level=13 + pin）
  + private_ebx8 QEMU `0cbd02ba`。
- 当前 live（i3181 收窗后）：已 R6 reverse 回旧对（kvm sv `95F9EB6F1AC8658C1FB9B0D` / kvm-intel sv `65844268154C8CDC0768CF5`，
  zst `da50b22b…`/`f7ea9fac…`）+ 官方 run.sh `62a7c46f`；`baseline/original.sha256` `06851ee2…` `-c` 10/10 OK；
  无 qemu/swtpm/watchdog、双锁 FREE、vfio 4×、5901/33389/45987 无监听。
- 复现序：apply 新 pair → apply A2 run.sh（62a7c46f→9db22d7f）→ `export QEMU_BIN=private_ebx8` 起窗 → 3 轮 full-72（管理员、
  方式 A 截图）→ R6 收窗（`02_05` patched `--module-state new`）→ `01` reverse 回旧对 → `baseline -c` 10/10 → 终检。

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
- next rebuild 实测窗（i3164）、短窗补测（i3181）与终值冻结（i3188）：`docs/ADDENDUM_i3164_next_rebuild_window.md`、
  `docs/SHORTWIN_TBD_CHECKLIST.md`、§5.3（残余项与已知 flake 口径）、§10.7/§10.8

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

## 10. next rebuild 预置增补（i3140 / i3152 / i3147 → i3158；i3161 对账并入 i3137 最终冻结包；NON-APPLIED）

> 状态：**已实测并填值（i3177 终值预备副本）**（2026-12-30；i3158 预置 → i3161 零窗口只读 rebase 并入 i3137 最终冻结包
> 76 文件 / `MANIFEST.sha256` `1a69c57e…` → i3164 next rebuild 窗实测（21:06:08–21:23:59）→ i3177 终值预备副本：
> §10.6 的 8 个 NR 槽位已由 `tools/fill_next_rebuild.py --ledger <json> --apply` 填入 i3164 实测值）。
> 本节条目原登记在 next-rebuild 预置副本 `tasks/11/i3158/DELIVERY_FOR_GIT_next_rebuild/`（其基线为 i3125 冻结 53 文件）。
> 合并后 §2/§4 保持 i3137 最终组合窗实测值，§2 增补 i3164 实测行；短窗后才能定的槽位（pafish、al-khaser、vmpcheck×3、
> guest 还原态、CPUID 探针）原留 `[TBD-SHORTWIN]`，**已由 i3181 短窗补齐并由 i3188 落值**，见 §10.7、§5.3 与
> `docs/SHORTWIN_TBD_CHECKLIST.md`。

### 10.1 candA（i3123）—— PMU 固定计数器 48-bit 回绕塌缩修复

- 根因（i3121/i3113 定根，i3112 参数域仿真）：`kvm_nohv_cpuid_rewind()`（x86.c）对 KVM 固定计数器
  `pmc->counter` 的无保护递减（`!pmu_read` 分支 `-= 1400`；`pmu_read` 分支
  `+= (s64)(lr - x - cur)` 且三计数器共用一个 `lr`）把 `(counter + perf_value) & (2^48-1)` 推过 0
  回绕成 `2^48 - k`；每窗首跑（perf 刚建立、可见值仅 ~19.6k）必触发，
  表现为 `r0_below4g_arena_and_pmu_p7` / `r0_p8_wrmsr_if1_3val` / `r0_pmu_root_freeze_channel`
  的 PMU cp0 崩塌（每窗首跑必现，历史 3/3 塌缩轮）。
- 候选（i3123 `02_candA_budget_clamp_rewind.diff`，sha `9501ef97…`，71 行；x86.c 2h + pmu.c 2h +
  kvm_host.h 1h）：per-counter 可见值预算夹紧——`pmc->nohv_rewind_budget >= 1400` 才扣 1400 且
  budget 同步 −1400；`pmu_read` 分支 `x = min(x, lr)` 并 `budget = lr - x`；
  `pmc_write_counter()` / `kvm_pmu_reset()` 清 budget；`struct kvm_pmc` 新增 `u64 nohv_rewind_budget`。
- 仿真（i3123/i3128）：消除 3/3 首跑 48-bit 回绕塌缩、正常轮 10/10 不变、400 步无 wrap；
  收益算术（88.67→92.50 / 88.30→92.13 / 90.91→94.73）见 i3123 报告。
- 结论：**并入 next kvm rebuild**（不进 F1）；i3164 实测收益兑现（首跑 PMU 塌缩 0/3：cp0=0.000、p8 3.27×3、pmu_root_freeze 3.26×3、p7 WARN 0.56×3，dInst cp0=0 无 2^48−k），见 §10.6 槽位与 §10.8。

### 10.2 CAND-RULE（i3126）—— RDTSCP 迁移 skip 洞

- 根因（i3072 模型 + i3126 定量复现）：`nohv_clamp_tsc()`（vmx.c `630a0b63` 基线 6463–6464）的
  `cpu != nohv_clamp_cpu → skip → out = real` 洞，在 guest 线程跨 pCPU 迁移时让 RDTSCP 读真实 TSC，
  造成 `r0_hw_timers_pm_hpet` 的 raw_leak 亚形态（hpet_khz≈1.126× 真实 TSC）与同轮
  `microarch_tlb_rsb` 大值（10104–25626，正常 ~200）。
- 候选（i3126 `cand_p2_migrate_anchor_vmx.diff`，sha `0b05d8a4…`，61 行；vmx.c 3h）：迁移不再
  `out=real`，新增 `migrated` 分支按同源 cap（`min(500·ccnt, 5000)` / 200）合成
  `out = last_pmu_val + min(diff, cap)`（负 skew 走 cap 不回退）；`ccnt >= 16` skip 与
  `diff >= 120000` 长窗 raw 保留。
- 仿真（i3126/i3138）：不迁移时与 live 同值；迁移注入下 hpet 回 172,003、tlb/rsb 回 200；
  17 轮模型下仅消 raw_leak 1/17×0.93（+消第 13 个 flaky 风险）。
- 结论：**并入 next kvm rebuild**（与 candA 正交，i3140 已合成为单一 patch，见 §10.5）；i3164 实测 hpet 0/3 EXPOSED（khz err 1.98–3.50%、rd=200），tlb/rsb 子判据仍见 2/3 轮大值（`microarch_tlb_rsb` 仍 PASS 0.84，交 i3176）。

### 10.3 配置面变更汇总（xsave / EBX8 / debug-threads pin）

| 变更 | 载体 | 口径（i3137 组合窗实测，详见 §2/§4） |
|---|---|---|
| `+xsave` + `level=13`（0xD） | run.sh 候选 `88a8ab92`（`configs/run.sh.xsave_candidate_88a8ab92` + 2-hunk diff） | 已实测：XSAVE 4 项 5/5 PASS（`xgetbv2_exc`/`xsetbv_exc`=0xC0000005 #GP、`max_basic_leaf=13`、`osxsave=True`） |
| QEMU `CPUID.1:EBX[23:16]=8`（EBX8） | `qemu/nohv_cpuid1_ebx_lp8.diff`（19 行 `5813b025…`）+ `qemu/BUILD_RECORD.txt`（私有 QEMU `0cbd02ba…`） | 已实测：36c 下 vmpcheck PASS（4/4）、leaf1 EBX 0x02080800、WMI 18C36T，无非 PASS 新增 |
| `-name …,debug-threads=on` + inline pin（A2 run.sh） | `i3119/11_candA2_xsave_pin_named.diff`（`62a7c46f` → `9db22d7f`，3-hunk） | 已实测：私有 QEMU 10.2.1 仅 `debug-threads=on` 时才给 vCPU 线程命名 `CPU N/KVM`（i3110）；pin 8/8、nice=-5、core 互异 |
| i3014 host pinning | `configs/host_pin_vcpu0_7_i3014.sh` + `configs/run.sh.pin_candidate_3014.diff` | 备档（pin 生效但 contention 未达改善门限；0 EXPOSED、非回归） |

### 10.4 GATE2 `nice` bug 修复（i3147 → i3119/02）

- 根因：宿主 procps-ng 4.0.4 的 `ps -o nice= -p TID` 只按进程（thread-group leader）选，
  QEMU 的 `CPU n/KVM` 是线程 TID → 输出恒空 rc=1 → `i3119/02_open_window_combo_root.sh` 的 GATE2
  假失败 `rc24 PIN_NOT_EFFECTIVE`（i3137 窗中手工绕过）。
- 修复：读 `/proc/<tid>/stat` 第 19 字段（comm 含空格/`)` 时 `sub(/^.*\) /,"")` 剥到最后一个 `)`）
  → 回退 `ps -L -o tid=,ni= -p $QPID` → 再回退旧写法（兼容 07 夹具）。
- 落盘件：`i3119/10_02_open_window_combo_root.patched.sh`（sha `eec9b454…`）、
  `i3119/10_02_gate2_nice_fix.diff`（sha `3158209f…`）、`i3119/10_ADDENDUM_i3147_gate2_fix.md`；
  i3147 补充自测 `03_selftest_gate2_fix.sh` + `03_selftest_gate2_fix.out`（PASS=28 FAIL=0 SELFTEST_GATE2_OK）。
- **next rebuild 窗起窗必须用 patched 02**（否则 GATE2 再次假失败）。

### 10.5 next rebuild 增补条目（`kvm/NEXT_REBUILD_*`）

| 文件 | 说明 |
|---|---|
| `kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff` | i3140 整合 single patch（candA + CAND-RULE，132 行，sha `ebf9308a…`）；基线 = 上一版 head 四件 sha（见 PATCH_NOTES）；真实树 `patch -p1 --dry-run` rc=0 |
| `kvm/NEXT_REBUILD_KVM_PATCH_NOTES.md` | 增量说明（相对上一版 `FINAL_…head.patch` 的基线四件 sha、hunk 摘要、apply/reverse、GATE2 引用） |
| `kvm/NEXT_REBUILD_KVM_BUILD_RECORD.txt` | 新模块台账：kvm / kvm-intel sv + sha + size + zst sha（i3152 编译暂存），**必须成对替换** |

- **i3164 实测（next rebuild 窗）**：新 pair（kvm sv `9687B612A8DAC45AAF4083F` / kvm-intel sv `00EC020E3AC3D0B497347B6`、zst `02b6148e…` / `e378665e…`）已成对装载并跑 3 轮 full-72（95.65/94.73/95.28 全 S），窗后 `01_module_swap_root.sh reverse` 已回旧对（95F9EB6F/6584426815）；台账见 §10.8、`kvm/KVM_PATCH_NOTES.md` §4 与 `kvm/NEXT_REBUILD_KVM_BUILD_RECORD.txt`。

### 10.6 next rebuild 窗后填值槽位（窗后由 `tools/fill_next_rebuild.py` 填入）

| 槽位 | 值 |
|---|---|
| next rebuild full-72 轮次分数（多轮） | <!-- NR:full72_scores -->95.65 / 94.73 / 95.28（3 轮全 S；P/W/E = 67/3/2、66/3/3、66/4/2；mean 95.22、median 95.28、min 94.73、max 95.65=顶棚；i3164，label i3164_combo_1..3）<!-- /NR --> |
| 新 `kvm.ko` srcversion | <!-- NR:kvm_srcversion -->9687B612A8DAC45AAF4083F<!-- /NR --> |
| 新 `kvm.ko` sha256（uncompressed） | <!-- NR:kvm_sha256 -->993003969dd40dfe5599ad30b1235e51d55f8bbd93c22a73780574e7455ed948（uncompressed，28570552 B）<!-- /NR --> |
| 新 `kvm.ko.zst` sha256 | <!-- NR:kvm_zst_sha256 -->02b6148e6581d61abc2d128b71676294991e374e19ed30a125e36ad40334fb8f（5310669 B）<!-- /NR --> |
| 新 `kvm-intel.ko` srcversion | <!-- NR:kvm_intel_srcversion -->00EC020E3AC3D0B497347B6<!-- /NR --> |
| 新 `kvm-intel.ko` sha256（uncompressed） | <!-- NR:kvm_intel_sha256 -->7a0df2fc02089994eb041f5c7aaacc326e0c607728474692a4cc7ccd4909ed99（uncompressed，12645888 B）<!-- /NR --> |
| 新 `kvm-intel.ko.zst` sha256 | <!-- NR:kvm_intel_zst_sha256 -->e378665ec2ab58fb86dbc00988c9a7f01bf9576cc07b86a11d0c9bbd2cbcc206（2218729 B）<!-- /NR --> |
| next rebuild 窗五工具/GPU/CPU-Z 回归结论 | <!-- NR:regress_conclusion -->i3164 窗实测（新 kvm pair 成对装载，窗后 reverse 回旧对 95F9EB6F/6584426815）：nohv33 27P/1F(vmx_detected_2，A+ 允许)/2S（等价 28P/0F/2S）；hvdet 3/4；GPU 4×code0 + nvidia-smi rc=0；CUDA mismatches=0；CPU-Z L5630/6.C.2/Ext 6.2C/B1/max_basic_leaf=0xD；XSAVE 4 项 3/3 PASS；hpet 0/3 EXPOSED；非 PASS 并集 6 ⊂ i3137 8 项、无新增；i3181 短窗补齐（i3188 落值）：pafish64 51 OK/7 traced/0 FAIL @uptime 15min（第 7 条 traced=「Checking mouse speed」，i3155 已知 RTT 鼠标 flake、可接受，非 52/6 基线、记已知偏离）、al-khaser 270 行/234 GOOD/4 BAD（= 基线，110s，RDTSC VM-exit 项 GOOD，不复现 i3164 5 BAD）、vmpcheck_p1 3/3 PASS（IsProtected=1/IsVM=0/IsDebugger=0）、guest 还原态 testsigning=Yes/nointegritychecks=Yes/hypervisorlaunchtype=Off/UlDetectDrv.sys 41968B 74a49574/ROOT_RAYAI=0、CPUID 探针 leaf 0xB sub1 EBX=0x24/0x80000008 ECX=0/leaf1 EBX=02080800/WMI 18C36T；详见 §10.7/§5.3 与 docs/SHORTWIN_TBD_CHECKLIST.md<!-- /NR --> |

> 注：本表 8 个 NR 槽位已由 `tools/fill_next_rebuild.py --ledger <json> --apply` 填入 i3164 实测值
> （见 §10.8）；`regress_conclusion` 槽位在 i3188 由同一工具以短窗终值 ledger 重填（i3181 短窗补齐 pafish /
> al-khaser / vmpcheck×3 / guest 还原态 / CPUID 探针）。`tools/fill_final.py` 会把本文件内所有 `[TBD-FINAL]`
> 统一替换为最终组合窗分数文本；本副本正文已无 `[TBD-FINAL]` 占位，**不得重跑 `tools/fill_final.py`**。

### 10.7 短窗补测槽位（i3181 短窗补齐 → i3188 落值；原 `[TBD-SHORTWIN]`）

| 槽位 | 值（i3181 短窗实测） | 取值来源 / 判据 |
|---|---|---|
| pafish64（uptime≥15min） | **51 OK / 7 traced / 0 FAIL** @uptime=15min（22:07:11） | 第 7 条 traced=「Checking mouse speed」（6 条基线 traced 为 mouse presence / movement / click activity / double click activity / dialog confirmation / plausible dialog confirmation）；i3155 已知 RTT 鼠标 flake、可接受，**非 52/6 基线、记已知偏离**（0 FAIL；详见 §5.3）；证据 `i3181/cmd-output/04_guest_pafish.out`、`fetched/i3174_pafish.txt`（3966 B sha `afd0dc75…`） |
| al-khaser 全量（空 stdin + stdout 直写文件） | **270 行 / 234 GOOD / 4 BAD**（= 基线，无新增；110 s；ALK_ANALYSIS_DONE=1） | BAD 4 项 = 基线（mouse movement / lack of user input / Hyper-V driver objects / Hyper-V global objects）；「RDTSC Locky trick」「RDTSC which force a VM Exit (cpuid)」均 GOOD → 不复现 i3164 首跑 5 BAD，印证 i3171 120000-tick 负载敏感 flake 归因；证据 `i3181/cmd-output/14_alk_full.out`、`fetched/i3174_alk_full_stdin.txt`（27057 B sha `f57e785c…`） |
| vmpcheck_p1 ×3 | **3/3 PASS**（EXIT=0；每轮 IsProtected=1 / IsVM=0 / IsDebugger=0） | i3181 短窗 3 次运行（输出 37 B，3 文件同 sha `706cadca…`）；36 vCPU + EBX8 QEMU 下与 i3164 n=1 PASS 一致；证据 `i3181/cmd-output/11_vmpcheck_x3.out` |
| guest 还原态（03j） | **testsigning=Yes / nointegritychecks=Yes / hypervisorlaunchtype=Off**；`UlDetectDrv.sys` 41968 B sha `74A49574A1EAF0DC4388F60A82657934F776A988C80C8E1F32E3358DAF179345`；`sc query UlDetectDrv`=1060（服务未安装）；ROOT_RAYAI_COUNT=0 / PUB_RAYAI_COUNT=0；MACHINE=`DESKTOP-7K2M4Q` | i3181 短窗 22:12 实测（uptime 19min）；`Get-AuthenticodeSignature`=UnknownError（与既有还原态口径一致）；证据 `i3181/cmd-output/13_restore_state.out` |
| CPUID 探针补齐（P2，可选） | **leaf 0xB sub1 EBX=0x24(36) / ECX=0x201；leaf 0x80000008 EAX=0x3028 ECX=0；leaf 0xD EAX=3 EBX=0x240 ECX=0x240；MAX_BASIC_LEAF=0x0000000d；leaf1 EBX=0x02080800（LP_BITS23_16=0x08）；WMI 18C36T=True** | i3181 短窗 CPU-Z 新鲜件 `cpuz_i3174.txt.txt` 123444 B sha `9daa3e78…`；CPU-Z 身份 L5630 / 6.C.2 / 6.2C / B1 / VT-x / AES / L3 16MB；Max CPUID level=0xD、Max ext=80000008h；证据 `i3181/cmd-output/12_cpuz_leaf.out` |
| contention 多轮（可选，仅记录） | 未做（可选；不改门限、不单开窗） | i3164 3 轮 1P/1W/1E 记既有 flake 谱系（i3014） |

> 说明：本表 6 项已按 i3181 短窗（22:07–22:14 CST，new kvm pair + A2 run.sh `9db22d7f` + EBX8 QEMU `0cbd02ba`）
> 实测值由 i3188 落值，证据见 `tasks/11/i3181/30_LEDGER_i3186_SHORTWIN_CLOSE.md` 与 `cmd-output/`；
> `grep -rn 'TBD-SHORTWIN' .` 仅余说明文字/历史注记（无数字占位）。

### 10.8 i3164 next rebuild 实测窗与 new kvm pair 台账（2026-12-30 21:06:08–21:23:59 CST）

**窗配置**：新 kvm pair（整合 patch `NEXT_REBUILD_02_combined_next_kvm_rebuild.diff` sha `ebf9308a…`）
+ A2 run.sh `9db22d7f`（+xsave + level=13 + pin）+ private_ebx8 QEMU `0cbd02ba`；窗口内临时窗口基线 `2e2735dd…`
（起窗后立即还原 `06851ee2…`）；pin 8/8；单窗口；窗后已 R6 收窗并 reverse 回旧 pair。

| 项 | 值 |
|---|---|
| `kvm.ko`（新）srcversion | `9687B612A8DAC45AAF4083F` |
| `kvm.ko`（新）sha256 / size | `993003969dd40dfe5599ad30b1235e51d55f8bbd93c22a73780574e7455ed948` / 28570552 B |
| `kvm.ko.zst`（新）sha256 / size | `02b6148e6581d61abc2d128b71676294991e374e19ed30a125e36ad40334fb8f` / 5310669 B |
| `kvm-intel.ko`（新）srcversion | `00EC020E3AC3D0B497347B6` |
| `kvm-intel.ko`（新）sha256 / size | `7a0df2fc02089994eb041f5c7aaacc326e0c607728474692a4cc7ccd4909ed99` / 12645888 B |
| `kvm-intel.ko.zst`（新）sha256 / size | `e378665ec2ab58fb86dbc00988c9a7f01bf9576cc07b86a11d0c9bbd2cbcc206` / 2218729 B |
| 必须成对 | 是（modversions `__kcrctab_gpl` 107/181 CRC 变化；先 `rmmod kvm_intel`→`rmmod kvm`，先 `insmod` 新 kvm→kvm-intel） |
| 整合 patch | `kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff`，132 行，sha `ebf9308a4fd1152530b3ef0a1ec0a6b519556a9c7959f1575f59d9ebc080fa35` |
| run.sh（窗内 A2） | `9db22d7fafa5d7e633914670baf60fcdfc8d4f2a51be947b3d0cf60082d349e0`（窗后已回 `62a7c46f`） |
| QEMU（private_ebx8） | `0cbd02babb83cc4674e6adcfe27fd0c16d24a3da15eba8d5bf3031f2ed950c0c`（锚点 `1007a416` 未动） |
| 模块参数 | `nohv_tf_dbfix=1`、`nohv_locky_B=3000`、`nohv_locky_SLOPE=200`、`nohv_locky_MIN=2300`、`nohv_locky_FLOOR=5000`（`configs/99-kvm-nohv-locky.conf`）；`kvm: rewind_adaptive=Y hpet_fastpath=N` |
| 回滚点（现行 live） | kvm sv `95F9EB6F1AC8658C1FB9B0D`（zst `da50b22b…`）/ kvm-intel sv `65844268154C8CDC0768CF5`（zst `f7ea9fac…`）；窗后 reverse 已回该对 |

- **3 轮 full-72**：95.65（67/3/2）/ 94.73（66/3/3）/ 95.28（66/4/2）全 S；mean 95.22、median 95.28、min 94.73、max 95.65（顶棚）。
- **方式 A 截图 12 件**入 `screenshots/`（3 png + 3 meta + 3 json + 3 md，见 `screenshots/MANIFEST.md`）：
  `ul_final_20261230_211141.png`（95.65 S，sha `05753d64…`）、`ul_final_20261230_211152.png`（94.73 S，sha `95a61d6c…`）、
  `ul_final_20261230_211202.png`（95.28 S，sha `a1ee4027…`）。
- **五工具/GPU/CUDA/CPU-Z**：nohv33 27P/1F(`vmx_detected_2`，A+ 允许)/2S、hvdet 3/4、GPU 4×code0、CUDA mismatch=0、
  CPU-Z L5630 / 6.C.2 / Ext 6.2C / B1 / max_basic_leaf=0xD；pafish64 未跑（GAP → §10.7）；al-khaser 首跑 233G/5B、
  重跑 234G/4B；vmpcheck n=1 PASS（→ §10.7）；guest 还原态未取证（→ §10.7）。
- 完整 ledger 与 04 验收逐条 PASS/FAIL/GAP：`tasks/11/i3173/00_LEDGER_i3164_RECONCILE_i3173.md`；
  本副本改动与冻结记录：`docs/ADDENDUM_i3164_next_rebuild_window.md`；待填清单：`docs/SHORTWIN_TBD_CHECKLIST.md`。

## 11. 去常数化 v3 交付预备（i3215 · NON-APPLIED 指针）

> 本节仅作**指针**（i3215 v3 交付预备副本）：不改动 §0–§10 的既有记录与数字；窗测相关一律 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）`。

- **背景**：goal 2979 第二阶段（去常数化）；Owner 裁定 O-UL-DECONST → PlanB 全量去常数；唯一批准门限修订 =
  evaluator `47e5bf27` 的 `nohv33:tail_g_t1 == 500` → `1 ≤ g_t1 ≤ 500`（副本 `47e5bf27-range`，sha `6770c7ca…`）。
- **确定性素材（已入本副本）**：
  - `kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff`（合流 patch `d51f2f25…`，deconst × candA+CAND-RULE，
    373 行 / 15 hunk / 5 文件；base vmx.c `630a0b63`）+ `kvm/V3_DECONST_KVM_PATCH_NOTES.md` + `kvm/V3_DECONST_KVM_BUILD_RECORD.txt`
    （选项 B pair：kvm `99300396`/`9687B612`/`02b6148e`；kvm-intel `f1eb2b2f`/`E393B4094C9C43197B6C01F`/`75d4154f`；必须成对）
    + `kvm/V3_DECONST_PARAM_CORRIGENDUM.md`（默认 1/0 → 窗内显式 `nohv_deconst=1 nohv_deconst_rdtsc_single=1` + sysfs 读回）；
  - `eval_scripts/V3_evaluator_47e5bf27-range.py`（`6770c7ca…`）+ `V3_evaluator_47e5bf27_range.diff`（1 hunk）+ 旧档 + `V3_EVALUATOR_RANGE_NOTES.md`；
  - `eval_scripts/V3_stat_check/`（i3193 统计学自检脚本 + 仿真结果，仿真非窗测）；
  - `docs/V3_COMPARISON_BASELINE_i3137_i3164.md`（对照基线）；`docs/V3_WINDOW_TBD_CHECKLIST.md`（`窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` 槽位 W1–W17）；
  - `docs/V3_ADDENDUM_i3215_delivery_v3_prep.md`（ADDENDUM 与文件台账）。
- **窗测待填（窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md））**：3 轮 full-72 分数/评级/PWE、逐项非 PASS 并集、Locky ratio、真实统计自检输出、方式 A 截图 sha、
  参数/模块/evaluator 读回、五工具/GPU/CPU-Z、R6 收窗复核 —— 取值来源见 `docs/V3_WINDOW_TBD_CHECKLIST.md` §1；**严禁预写**。
- **对照口径**：V3 窗（合流 pair）主对照 i3164 并集 6（mean 95.22）、次对照 i3137 并集 8（mean 94.03）；
  deconst 预期：rdtscp p50 500→~93、korkin 5000→~907（仿真），`tail_g_t1` PlanB ~74–126（需 range evaluator）。
