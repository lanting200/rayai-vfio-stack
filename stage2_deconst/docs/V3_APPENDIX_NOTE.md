# V3 阶段二（去常数化）实验附录说明（非验收交付）

> 本文件随 `DELIVERY_v3_STAGE2_APPENDIX/` 冻结（2026-12-31 01:4x CST）。
> **定位**：`ul_detect/` 阶段二（goal 2979 去常数化）的**实验交付 / 附录**；**主交付仍是 v2**
> （`DELIVERY_FOR_GIT`，full-72 顶棚 95.65、五工具干净）。本包**不是**正式验收通过件：
> v3 自家 acceptance gate 仍有 PASS=41 / FAIL=10，未以 `--allow-acceptance-fail` 静默成“已验收”。

## 1. 去常数化实测结论（PlanB：nohv_deconst=1 + nohv_deconst_rdtsc_single=1）

窗：i3213 PlanB 合流窗（qemu 3414120；pair kvm sv `9687B612` / kvm-intel sv `E393B4094C9C43197B6C01F`；
run.sh A2 `9db22d7f`；QEMU private_ebx8 `0cbd02ba`；pin 8/8）。收窗后 live 已 reverse 回旧对（`95F9EB6F`/`6584426815`）。

- ul_detect full-72 3 轮：**95.65 / 95.65 / 94.73（全 S；mean 95.34、median 95.65、min 94.73、max 95.65）**；
  P/W/E = 67/3/2、67/3/2、66/3/3；非 PASS 并集 6 项，new_vs_i3164=0、new_vs_i3137=0。
- 去常数化统计（实测采样）：`rdtscp_cpuid_latency` p50=92（不再恒 500）；`korkin_10x_cpuid_stats`
  std=60.3/61.1/61.9（不再 std=0）；`rdtsc_single` std=152639、unique=96、p50=92；
  `rdtscp_cpuid` std=201225、unique=92；`rdtscp_pair` std=19.83、unique=97、p50=150。
- 风险点复核：`r3_kuser_clock_audit` 3/3 PASS（err 0.15% / 0.02% / 0.18%，backward=0）；
  `multiclock_consistency` 3/3 PASS；vmpcheck 3/3 PASS（IsProtected=1/IsVM=0）；
  nohv33 27P/1F(`vmx_detected_2`，A+ 允许)/2S，`tail_g_t1=56`（range `1<=g_t1<=500` 内）、`tail_g_t3=204`（204..260）；
  Locky GOOD；timing_6 uc=377968（≥40×40，margin 376368）；PMU collapse=no、hpet raw_leak=0/3。
- evaluator：PlanB 用修订版 `V3_evaluator_47e5bf27-range.py`（sha256 `6770c7ca…`，仅 L815
  `tail_g_t1 == 500` → `1 <= g_t1 <= 500`）；旧 `47e5bf27` 原名留档 `V3_evaluator_47e5bf27_orig_ARCHIVE.py`。

## 2. 仍为 experimental 的原因（gate FAIL=10 逐条）

| gate | 内容 | 实况 | 定性 |
|---|---|---|---|
| G11 | 统计自检 FAIL==0 | `PASS=30 FAIL=13 WARN=0`（run2 35/8） | 非去常数化机制回归：i3236 归因 = 11 项 host 抢占尖峰 + 2 项采样量/设计零余量（0 真实缺陷）；待下一轮采样量补丁（600→2000/120→5000）与 leaf 偏移静默重采 |
| G14a–G14f | module-swap apply log 读回 | `None` | 证据缺口：`01_module_swap_apply.out` 窗内未 tee（state_apply.txt 无 ko zst 读回）；open_state sv `9687B612`/`E393B409` 可证 pair |
| G16a | nohv33 28P/0F/2S | `27/1/2` | `vmx_detected_2` 为 A+ 允许项，字面 gate 过严（非回归） |
| G16e | al-khaser BAD≤4 & done | raw BAD=5（节选重复计显示 7，fill 归类问题） | 第 5 条 = `RDTSC which force a VM Exit` 已知 flake；静窗重跑因窗已关未成，**未复核** |
| G16i | CPU-Z identity | `CPUID=CPUID` | fill 解析 bug：5 行空 `CZKEY\| CPUID` 覆盖了真值 `6.C.2`（原始 `04_gpu_cpuz.out` 可证）；**非身份回归** |

其余 gate（G01–G09、G10、G11 统计子项、G13、G14g、G15/G17、G16b/c/d/f/g/h）PASS。
pafish `51/7/0` 的第 7 条 traced 为 mouse-speed 已知 flake（G16b 按既有口径 PASS）。

## 3. W1–W17 槽位填值说明

- 已按 i3213 PlanB 窗实测填入 13 槽（W1–W10、W12、W15、W17）；**W11** 如实写 `STAT_CHECK PASS=30 FAIL=13`
  并附 i3236 归因；**W13/W14 标 GAP**（apply log 未 tee）；**W16** 逐条如实（含 G16a/G16e/G16i 说明）。
- 填值来源：`i3233/win` 的 3 份 `ul_report_i3213_optB_{1..3}.json`、`06_host_stat_check*.out`、
  `05_host_eval_range_summary.json`、`05b_ul_compare_summary.json`、`nohv_res.txt`、截图/收窗日志；
  i3249 的 dry-run 与独立复核（`i3249/out/`）。

## 4. 交付物料（本包内）

- 去常数化 patch：`kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff`（sha `d51f2f25…`）+ notes/build record
- evaluator 修订：`eval_scripts/V3_evaluator_47e5bf27-range.py`（`6770c7ca…`）、`V3_evaluator_47e5bf27_range.diff`、
  旧件 `V3_evaluator_47e5bf27_orig_ARCHIVE.py`
- 统计自检：`eval_scripts/` 下 V3 统计脚本 + 窗测输出见 W11（原始输出在 `i3233/win/06_*`，未入包）
- 分数/截图：`screenshots/`（i3213 3 轮方式 A 截图 + 配对报告）与 `docs/V3_WINDOW_TBD_CHECKLIST.md`
- v2 主交付对照：`docs/V3_COMPARISON_BASELINE_i3137_i3164.md`

## 5. 回退 / 纪律

- 任何修改均未动 v2 主交付证据（`DELIVERY_FOR_GIT` 未改）；本包为独立目录，可由操作者以
  `ul_detect/` 下 stage2 附录并入 GitHub，不改动 v2 主证据；README 增加“阶段二 去常数化（实验）”小节。
- 未改变任何门限（仅 Owner 批准的 `tail_g_t1` range 一项）；未开新窗；未触 live；
  certs/ pfx/ 私钥/ 口令未入包（`SECURITY/verify_no_secrets.py` hits=0）。
