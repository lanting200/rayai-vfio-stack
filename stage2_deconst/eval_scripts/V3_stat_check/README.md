# V3_stat_check · 去常数化（deconst）统计学自检脚本与仿真结果（i3193，NON-APPLIED）

本目录为 `tasks/11/i3193/` 的逐字节副本（i3215 v3 交付预备），用于对去常数化 clamp 做
**比 ul_detect 更挑剔**的统计学自检与参数域仿真。纯静态仿真，不读内核树、不编译、不启窗。

## 文件

| 文件 | 作用 | sha256（前缀） |
|---|---|---|
| `_deconst_core_i3193.py` | 去常数化核心模型（splitmix64 / `nohv_rng_delta` / `leaf_offset` / `cpu_delta` / `Timeline` / `DeconstClamp` / 常量） | `bec010e3…` |
| `03_sim_deconst_i3193.py` | 参数域仿真（三模式 legacy / planA / planB；ul_detect 项、五工具、Locky 10 轮 MC） | `c748b6c0…` |
| `03_sim_output_i3193.json` / `.txt` | 上述仿真输出（**SUMMARY PASS=54 FAIL=0**） | `6a58311c…` / `e16e42ec…` |
| `04_stat_check_i3193.py` | 严格统计学自检（std>0、唯一值、直方图/偏度/峰度、相邻差分自相关、p95/p50、leaf 一致性、budget 10-CPUID 和） | `3b8ff405…` |
| `04_stat_check_output_i3193.json` / `.txt` | `--mode both`（默认）输出：**PASS=54 FAIL=0 WARN=1**（WARN 为 PlanA 的 RDTSC 单 CPUID 常数 500 例外） | `e58eaf1c…` / `44b33d10…` |
| `04_stat_check_strict_planA_i3193.json` / `.txt` | `--mode planA --strict`：**PASS=39 FAIL=1**（唯一 FAIL = PlanA 有意保留的 500 常数，evaluator-safe） | `0fcf63ec…` / `9e44de2b…` |
| `04_stat_check_strict_planB_i3193.json` / `.txt` | `--mode planB --strict`：**PASS=46 FAIL=0 WARN=0**（goal 字面全量） | `80b7a45d…` / `502d94a0…` |

## 复跑

```bash
cd <本目录>
python3 03_sim_deconst_i3193.py                                   # 期望 rc=0，SUMMARY PASS=54 FAIL=0
python3 04_stat_check_i3193.py --mode both                        # 期望 PASS=54 FAIL=0 WARN=1
python3 04_stat_check_i3193.py --mode planA --strict --out-json /tmp/x.json
python3 04_stat_check_i3193.py --mode planB --strict --out-json /tmp/x.json
```

> 注：脚本会在同目录写 `03_sim_output_i3193.json` / `04_stat_check_output_i3193.json`；如在包内复跑会改动
> 这两个交付件 sha —— 请在临时副本上跑，或把 `--out-json` 指到别处（03 脚本的输出路径固定为同目录）。
> 交付件以本目录现有 sha 为准；窗口统计自检的**实测**输出另见 `../V3_window…` 槽位（`docs/V3_WINDOW_TBD_CHECKLIST.md`
> 的 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` — 仿真 ≠ 窗测）。

## 关键结论（仿真，非窗测）

- 裸分布（i3193 §4.1）：rule1+2 mean 99.91 / std 19.62；rule4 mean 149.99 / std 19.62；
  rule3 jitter mean −0.21 / std 99.65；leaf p50 spread 16。
- 严格统计（`04_stat_check_output_i3193.txt`）：rule12 std 19.6353 / unique 121 / entropy 2.730 / p95/p50 1.33；
  rule4 std 19.4546 / unique 124；rule3 std 98.7371 / unique 511；budget_sum std 61.97 / unique 370；
  ac1 ≈ 0（|ac1|≤0.05）且 ac_diff1 ≈ −0.5（iid 期望）；p95/p50 1.33 / 1.21 / 1.11；
  leaf p50 [92..108] spread 16。
- 仿真回归（`03_sim_output_i3193.txt`）：PlanA/PlanB 全部时序项不回归（见 `docs/V3_COMPARISON_BASELINE_i3137_i3164.md` §3）：
  `rdtscp_cpuid_latency` p50 92（≤500）、`korkin` med 919（≤6000）、`hv_ext` 105（≤900）、
  `tail_g_t1` PlanA=500 精确 / PlanB min=74（需 range evaluator）、`tail_g_t3` 204..260、
  `timing_6` 余量 80454、Locky 20k 轮 MC p(GOOD)=1.0 / min GOOD ratio 26。
- **仿真不是窗测**：窗口内真实采样/自检输出、Locky ratio 与 3 轮分数一律为 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）`（未预写）。
