# V3 · 对照基线口径（i3137 旧 pair 5 轮 / i3164 组合 pair 3 轮；去常数化预期）

生成：2026-12-31（任务 11 / i3215 v3 交付预备副本，零窗口只读整理）
来源：i3164 / i3137 `screenshots/ul_report_*.json` 直接重解析（本副本以 observed 列示）；i3173 ledger；
      i3205 §4 对照口径量化；i3193 仿真。
用途：**V3 选项 B 窗测的「不降分」对照口径**——窗测结果留 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）`（不在本文件预写任何窗测数字）。

---

## 1. 两窗观测分布（observed，确定性历史数据）

| 窗 | 血缘 | 轮次 | 分数（轮序） | P/W/E | mean | median | min | max | ≥95 轮 |
|---|---|---:|---|---|---:|---:|---:|---:|---:|
| **i3137** | 旧 pair（kvm `95F9EB6F`/`0acf1f5c`/`da50b22b` + kvm-intel `6584426815`/`87253b0a`/`f7ea9fac`）+ A2 run.sh `9db22d7f` + EBX8 QEMU `0cbd02ba` + 36 vCPU | 5 | 90.53 / 95.28 / 94.35 / 94.72 / 95.28 | — | **94.032** | 94.72 | **90.53** | 95.28 | 2/5 |
| **i3164** | **i3152 组合 pair**（kvm `9687B612`/`99300396`/`02b6148e` + kvm-intel `00EC020E`/`7a0df2fc`/`e378665e`，= 基线 + i3140 candA+CAND-RULE）+ 同 A2 run.sh + 同 EBX8 QEMU + 36 vCPU | 3 | 95.65 / 94.73 / 95.28 | 67/3/2、66/3/3、66/4/2 | **95.220** | 95.28 | 94.73 | **95.65**（顶棚） | 2/3 |
| i3152 组合 顶棚 | — | — | 95.65 = 100 − 4.35 固定残余（smp 1.85 + vanguard 1.14 + xcore 0.62 + ipi 0.37 + p7 0.37） | | | | | | |
| i3137 反事实（把 candA+CAND-RULE 收益投到 i3137 5 轮） | — | 5 | 94.35 / 95.28 / 95.28 / 94.72 / 95.28 | — | **94.982** | — | 94.35 | 95.28 | 3/5 |

> i3164 的 r2 94.73 = 顶棚 − 0.92（contention EXPOSED 4.19x）；r3 95.28 = 顶棚 − 0.37（contention WARN 2.67x）；
> r1 95.65 = 顶棚（零新增损失）。算术与 JSON scorecard 逐项自洽。

## 2. 非 PASS 并集（直接用 findings 重解析）

**i3137（5 轮）并集 = 8 项**：

| id | 轮次/严重级（i3137） | 性质 |
|---|---|---|
| `smp_dual_core_counter` | E ×5（0.0/1.85） | 固定残余（accepted，不可修） |
| `r3_vanguard_platform_audit` | W ×5（1.70/2.84，扣 1.14） | 固定残余（accepted） |
| `r0_xcore_tsc_skew` | E ×5（0.0/0.62） | 固定残余（accepted） |
| `r0_ipi_and_nmi_audit` | W ×5（0.55/0.92） | 固定残余（accepted） |
| `r0_below4g_arena_and_pmu_p7` | r1 E 0.0/0.93；r2–r5 W 0.56/0.93（扣 0.37） | 固定残余 W 0.37 + r1 随 PMU 塌缩 |
| `r0_pmu_root_freeze_channel` | r1 E 0.0/3.26（cp0=958,140,927.97，dInst=2^48−k）；r2–r5 PASS | **candA 修的**（首跑 PMU 塌缩） |
| `r0_hw_timers_pm_hpet` | r1 E pull（err 12.24%）、r3 E **raw_leak**（khz 2,525,024，err 1494.77%）、r4 E pull（14.38%）；r2/r5 PASS | raw_leak 由 **CAND-RULE** 修；pull 型两者都修不了 |
| `r3_multicore_cpuid_contention` | W ×4（0.55/0.92）；r4 PASS | 既有 flake（3014/pin 轴，未修） |

**i3164（3 轮）并集 = 6 项（⊂ i3137 并集 8；已消：`r0_pmu_root_freeze_channel`、`r0_hw_timers_pm_hpet`，无新增）**：

| id | 轮次/严重级（i3164） |
|---|---|
| `smp_dual_core_counter` | E ×3（0.0/1.85） |
| `r3_vanguard_platform_audit` | W ×3（1.70/2.84） |
| `r0_xcore_tsc_skew` | E ×3（0.0/0.62） |
| `r0_ipi_and_nmi_audit` | W ×3（0.55/0.92） |
| `r0_below4g_arena_and_pmu_p7` | W ×3（0.56/0.93） |
| `r3_multicore_cpuid_contention` | r1 PASS；r2 E 0.0/0.92（4.19x）；r3 W 0.55/0.92（2.67x） |

**V3 窗测对照口径（建议）**：
- 主对照 = **i3164 并集 6 项**（V3 pair = i3152 组合 + deconst；血缘最接近）；
- 备份对照 = **i3137 并集 8 项**（如 V3 窗出现 `r0_hw_timers_pm_hpet` pull 型 EXPOSED，属 i3137 既有 flake 谱系，非新失分；raw_leak 1/5 量级则需核对 CAND-RULE 是否生效）；
- 出现 6 项之外的新非 PASS → 停手排查（先确认是否 deconst / 合流语义引入）。

**candA / CAND-RULE 修过的项（V3 已含，不应回归）**
- `r0_pmu_root_freeze_channel`：无 candA 的新鲜窗首轮 5/5 塌缩（i2977/i3046/i3067/i3078/i3137 r1，−3.82 分含 p7 −0.56）；V3 应 0/3 EXPOSED；
- `r0_hw_timers_pm_hpet` raw_leak：CAND-RULE 修复（迁移不再 `out=real`）；V3 应无 raw_leak；
- `microarch_tlb_rsb` 迁移大值：CAND-RULE 部分修复；gate（diff≥120000）残因仍可出现 >1000（i3176 归因为可接受 flake，恒 PASS 0.84，不计分）；
- Fisher（两窗观测）：hpet 3/5 vs 0/3 p=0.196；root_freeze p=1.0；p7 p=1.0；contention E 0/5 vs 1/3 p=0.375 → 观测层面无统计显著差异（root 有 candA 机制解释）。

## 3. deconst 预期影响（仿真；非窗测）

来源：i3193 仿真（PlanA/PlanB 均）+ i3205 MC 400 轮复核。

| 项 | 阈值 | legacy（旧常数） | PlanA / PlanB 仿真 | 余量 |
|---|---|---|---:|---:|
| `rdtscp_cpuid_latency` p50 | ≤500 | 500（std=0） | **92–93**（std 19.37，max 150） | 408 |
| `korkin_10x_cpuid_stats` med | ≤6000（WARN） | 5000（std=0） | **907–919**（p95 1023，max 1114） | 5081 |
| `cpuid_hv_extended_latency` p50 | ≤900 | 500 | **105** | 795 |
| `cpuid_uncached_0d_0b` / `cold_leaf_sweep` | ~1.0x | 500 | 108 / 101（1.00x） | — |
| `r3_active_vmi_canary` | — | 500/500/0 | p50 151，max ~207，spikes 0 | — |
| `r0_ept_split_jitter` | — | 200 | p50 ~150，max ~250，outliers 0 | — |
| `r3_kuser_clock_audit` / `multiclock_consistency` | 长窗 raw | PASS | 不变（fresh/reset 0%；after2000 stress 15.004% 模型注意项；i3164 实测 0.08–0.19%） | 窗测必查 |
| `nohv33 tail_g_t1` | evaluator `==500`（旧） / `1≤x≤500`（range） | 500 | **PlanA=500 精确；PlanB min=74（~74–126）** | 需 range evaluator |
| `nohv33 tail_g_t3` | 1≤x≤500 | 204..260（观测） | **204..260** | — |
| `timing_6`（nohv33） | 判据 uc≥40*wb | — | 余量 80454 | — |
| pafish avg | (0,750) | — | 87 | — |
| al-khaser rdtsc_vmexit avg | (0,1000) | — | 500/88 | — |
| Locky 10 轮 ≥1 GOOD | ratio≥10 | — | 20k MC p(GOOD)=1.0，min GOOD ratio **26** | — |
| hpet 三窗 MC（400 轮）fail | — | 55/400（13.75%） | **55/400（13.75%，不变）** | pull 型固有 |
| hpet khz_q 均值 | — | 172,545（161k–181k） | **129,371（121k–136k，0.75×）** | 绝对 khz 下降属预期（err 判据为比值） |
| 迁移注入 hpet（k=3550） | — | 2,584,940（raw_leak） | deconst_only 2,585,729（仍 leak）/ **merged 129,227（已锚定）** | 仅 merged |
| microarch warm700+1 迁移 mean | >1000 即大值 | 10,132.8 | deconst_only 10,284.3 / **merged 151.0** / 无迁移 151.0 | 仅 merged |

> 仿真结论：deconst 把好值余量拉大（p50 500→~93；korkin 5000→~907；canary max 500→~207；ept max 500→~250），
> 不改变任何计分项严重级；**不修** PMU 塌缩（candA 领地）、不修 contention（ccnt≥16 skip）、不改固定 4.35。

## 4. V3 窗测验收期望（`窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` 处填实测）

| 指标 | 期望 / 判据 | 来源 |
|---|---|---|
| 3 轮 full-72 | 全 S；任一轮 ≥92.50；不降分（主对照 i3164 mean 95.22；次对照 i3137 mean 94.03）；期望区间 ≈94.7–95.3 | `r1=95.65 / r2=95.65 / r3=94.73; r1=S / r2=S / r3=S; r1=67/3/2 / r2=67/3/2 / r3=66/3/3; mean=95.34 / median=95.65 / min=94.73 / max=95.65` |
| 逐项非 PASS 并集 | ⊆ i3164 并集 6（主）/ ⊆ i3137 并集 8（次）；无新增 | `union N=6: r0_below4g_arena_and_pmu_p7, r0_ipi_and_nmi_audit, r0_xcore_tsc_skew, r3_multicore_cpuid_contention, r3_vanguard_platform_audit, smp_dual_core_counter; new_vs_i3164(6)=0; new_vs_i3137(8)=0` |
| 首轮 PMU 塌缩 | 不应出现（candA 已含：pmu_ref_tsc_cp0<0.15 或无 2^48−k；root_freeze PASS 3.26） | `r1 root_freeze=PASS 3.26 (cp0=0 dInst=0/0/319); p7=WARN 0.56; p8 PASS 4/4; collapse=no` |
| hpet | 无 raw_leak；EXPOSED ≤1/5（pull 型 flake 谱系） | `r1 PASS (khz=120447 err=1.31% rd=158) / r2 PASS (khz=118928 err=2.25% rd=150) / r3 PASS (khz=115974 err=2.19% rd=153); raw_leak=0/3; EXPOSED=0/3` |
| 风险点① kuser/multiclock | `r3_kuser_clock_audit` / `multiclock_consistency` 仍 PASS（长窗 raw） | `kuser: r1 PASS backward=0 tsc_khz=2291122 err=0.15% / r2 PASS backward=0 tsc_khz=2294105 err=0.02% / r3 PASS backward=0 tsc_khz=2290462 err=0.18%; multiclock: r1 PASS qpc_ms=111.5 tick_ms=109.0 tsc_delta=257549276 / r2 PASS qpc_ms=109.9 tick_ms=125.0 tsc_delta=254095101 / r3 PASS qpc_ms=107.2 tick_ms=109.0 tsc_delta=246383624` |
| 风险点② nohv33 | `tail_g_t1`：PlanB 下 1≤g_t1≤500（range evaluator）；`tail_g_t3` 204..260；`timing_6` 余量 | `g_t1=56 (evaluator expected='1 <= g_t1 <= 500' status=PASS); g_t3=204 (range status=PASS; 204..260=YES); timing_6 uc=377968 wb=40 uc>=40*wb=YES margin=376368` |
| 风险点③ Locky | 10 轮 ≥1 GOOD（ratio≥10） | `al-khaser "RDTSC Locky trick" [ GOOD ] (GOOD 1/1; al-khaser 不打印 ratio 数字; "RDTSC which force a VM Exit" [ BAD ])` |
| 五工具 / GPU / CPU-Z | nohv33 28P/0F/2S（A+ 允许 vmx_detected_2）、pafish 52/6/0 @uptime≥15min（51/7 mouse-speed 已知 flake）、hvdet 3/4、al-khaser ≤4 BAD 无新增、vmpcheck IsProtected=1/IsVM=0、GPU 4×code0/CUDA、CPU-Z 身份 | `nohv33 PASS=27 FAIL=1 SKIP=2; pafish OK=51 TRACED=7 FAIL=0; hvdet Passed=3 n=4; vmpcheck IsProtected=1 IsVM=0; al-khaser 40 lines 11 GOOD 7 BAD; GPU 4x10de count=4 ok=4 smi_rc=0; CUDA kernels=8 mismatches=0; CPU-Z L5630 / CPUID CPUID / Ext 6.2C / Stepping B1 / MaxLeaf 0000000Dh` |
| 统计自检（真实窗测采样） | std>0、唯一值、直方图、相邻差分自相关、p95/p50、leaf 一致性 | `STAT_CHECK PASS=30 FAIL=13 WARN=0; rdtscp_cpuid@0x0 [n=720,std=201225.2957,unique=92,p50=92.0,p95_p50=1.3587,ac1=0.05841,ac_diff1=-0.45666]; rdtsc_single@0x0 [n=600,std=152639.3813,unique=96,p50=92.0,p95_p50=1.3696,ac1=-0.00167,ac_diff1=-0.5]; rdtscp_pair@0x0 [n=600,std=19.8334,unique=97,p50=150.0,p95_p50=1.22,ac1=0.03035,ac_diff1=-0.46826]` |

> 本文件所有历史数字均为 observed（i3137 / i3164 实测 JSON）；仿真数字均标「仿真」；V3 窗测数字一律 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）`。
