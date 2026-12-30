# V3 · 去常数化（goal 2979 stage2）窗测待填清单 —— `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` 槽位

> **已填（阶段二 · 去常数化实验附录；非验收）**：W1–W17 已按 **i3213 PlanB 合流窗**实测填入（pair sv `9687B612`/`E393B4094C9C43197B6C01F`；`nohv_deconst=1 nohv_deconst_rdtsc_single=1`）。
> - **W11**：`STAT_CHECK PASS=30 FAIL=13 WARN=0`（i3236 归因：host 抢占尖峰 + 采样量设计，**0 真实机制缺陷**；待下一轮采样量补丁重测；**不是验收通过**）。
> - **W13 / W14 = GAP**：module-swap apply log 未 tee（W13 仅 2/6 参可读；W14 仅 open_state sv `9687B612`/`E393B409` 可证，ko/zst 读回 NA）。
> - **W16**：nohv33 `27P/1F(vmx_detected_2, A+ 允许)/2S`；al-khaser 第 5 条 BAD = `RDTSC which force a VM Exit` 已知 flake（未静窗复核）；CPU-Z `CPUID=CPUID` 为 fill 空行覆盖解析 bug（真值 `6.C.2` 在原始输出）；逐条见 `docs/V3_APPENDIX_NOTE.md` §2。

生成：2026-12-31（任务 11 / i3215 v3 交付预备副本，零窗口只读 NON-APPLIED）
**纪律：下列槽位一律留 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）`，严禁预写未取得数字。** 窗口实测（单窗、root、watchdog、R6 收窗）完成后
逐项按「取值来源」替换，并重算 MANIFEST + 重扫（见 `V3_ADDENDUM_i3215_delivery_v3_prep.md` §5）。

---

## 1. 窗测槽位表

| # | 槽位 | 当前值 | 判据 / 期望 | 取值来源（唯一合法来源） |
|---|---|---|---|---|
| W1 | 3 轮 full-72 分数（r1 / r2 / r3） | `r1=95.65 / r2=95.65 / r3=94.73` | 全 S；任一轮 ≥92.50；期望 ≈94.7–95.3（主对照 i3164 mean 95.22；次对照 i3137 mean 94.03） | 窗内 3 个 `ul_report_*.json` 的 `scorecard.total`（见 `V3_COMPARISON_BASELINE_i3137_i3164.md` §1/§4） |
| W2 | 3 轮评级（r1 / r2 / r3） | `r1=S / r2=S / r3=S` | 全 S | 同上 `scorecard.grade` |
| W3 | 3 轮 P/W/E（r1 / r2 / r3） | `r1=67/3/2 / r2=67/3/2 / r3=66/3/3` | — | 同上 `summary.{pass,warn,exposed}` |
| W4 | 3 轮 mean / median / min / max | `mean=95.34 / median=95.65 / min=94.73 / max=95.65` | min ≥ 拒收线；max ≤ 顶棚 95.65（固定残余 4.35） | 由 W1 计算 + 复核算术自洽 |
| W5 | 逐项非 PASS 并集（3 轮） | `union N=6: r0_below4g_arena_and_pmu_p7, r0_ipi_and_nmi_audit, r0_xcore_tsc_skew, r3_multicore_cpuid_contention, r3_vanguard_platform_audit, smp_dual_core_counter; new_vs_i3164(6)=0; new_vs_i3137(8)=0` | ⊆ i3164 并集 6（主）；⊆ i3137 并集 8（次）；无新增 | 3 个 JSON 的 `findings[]`（severity≠PASS 的 id 集合） |
| W6 | 首轮 PMU 塌缩检查（candA 兑现） | `r1 root_freeze=PASS 3.26 (cp0=0 dInst=0/0/319); p7=WARN 0.56; p8 PASS 4/4; collapse=no` | 不出现塌缩：r1 `pmu_ref_tsc_cp0<0.15` 或无 `2^48−k`；`r0_pmu_root_freeze_channel` PASS 3.26；`p7` WARN 0.56、`p8` PASS | r1 JSON `findings` + 对应 detail |
| W7 | hpet（CAND-RULE 兑现） | `r1 PASS (khz=120447 err=1.31% rd=158) / r2 PASS (khz=118928 err=2.25% rd=150) / r3 PASS (khz=115974 err=2.19% rd=153); raw_leak=0/3; EXPOSED=0/3` | 无 raw_leak（≤~0.2×kuser、err≤5%、rd≤200）；EXPOSED ≤1/5（pull 型 flake 谱系） | JSON `r0_hw_timers_pm_hpet` detail（khz/err/rd） |
| W8 | 风险点① `r3_kuser_clock_audit` / `multiclock_consistency` | `kuser: r1 PASS backward=0 tsc_khz=2291122 err=0.15% / r2 PASS backward=0 tsc_khz=2294105 err=0.02% / r3 PASS backward=0 tsc_khz=2290462 err=0.18%; multiclock: r1 PASS qpc_ms=111.5 tick_ms=109.0 tsc_delta=257549276 / r2 PASS qpc_ms=109.9 tick_ms=125.0 tsc_delta=254095101 / r3 PASS qpc_ms=107.2 tick_ms=109.0 tsc_delta=246383624` | 仍 PASS（长窗 raw，不受短窗分布带偏） | JSON 对应 findings（`kuser_tsc_khz` / `qpc_err` / `backward` / `tsc_delta`） |
| W9 | 风险点② nohv33 `tail_g_t1` / `tail_g_t3` / `timing_6` | `g_t1=56 (evaluator expected='1 <= g_t1 <= 500' status=PASS); g_t3=204 (range status=PASS; 204..260=YES); timing_6 uc=377968 wb=40 uc>=40*wb=YES margin=376368` | PlanB：`1 ≤ g_t1 ≤ 500`（range evaluator `6770c7ca…`）；`1 ≤ g_t3 ≤ 500`（期望 204..260）；`timing_6` 判据 uc≥40*wb（仿真余量 80454） | 窗内 nohv33 输出 + range evaluator 重评结果（`tools`/`host_eval`） |
| W10 | 风险点③ Locky ratio | `al-khaser "RDTSC Locky trick" [ GOOD ] (GOOD 1/1; al-khaser 不打印 ratio 数字; "RDTSC which force a VM Exit" [ BAD ])` | 10 轮 ≥1 GOOD（ratio ≥10；仿真 20k MC p(GOOD)=1.0 / min GOOD ratio 26） | 窗内 Locky/al-khaser 实测输出（**不得**以仿真值代填） |
| W11 | 真实统计学自检输出（窗测采样）［i3236：0 真实机制缺陷，待采样量补丁重测；非验收通过］ | `STAT_CHECK PASS=30 FAIL=13 WARN=0; rdtscp_cpuid@0x0 [n=720,std=201225.2957,unique=92,p50=92.0,p95_p50=1.3587,ac1=0.05841,ac_diff1=-0.45666]; rdtsc_single@0x0 [n=600,std=152639.3813,unique=96,p50=92.0,p95_p50=1.3696,ac1=-0.00167,ac_diff1=-0.5]; rdtscp_pair@0x0 [n=600,std=19.8334,unique=97,p50=150.0,p95_p50=1.22,ac1=0.03035,ac_diff1=-0.46826]` | std>0、唯一值数、直方图/偏度/峰度、相邻差分自相关、p95/p50、leaf 一致性 | 窗测采样的 `04_stat_check` 实跑输出（**不得**以 i3193 仿真值代填） |
| W12 | 方式 A 截图 sha256 + 配对 | `3/3 paired (png+meta+json+md): r1 screenshot_ul_final_20261231_005259.png sha256=66b8e6a190cde162… / r2 screenshot_ul_final_20261231_005310.png sha256=84a78f0dfa7eb956… / r3 screenshot_ul_final_20261231_005320.png sha256=dea6aa90a7036ee7…; screenshots/SHA256SUMS 12/12 OK` | 每轮 1 png + meta + json + md；`screenshots/MANIFEST.md` 配对、`screenshots/SHA256SUMS` 全 OK | 窗内 `01_guest_capture_ul.ps1` 产物 + `03_pickup_and_manifest.sh` 重建 |
| W13 | 参数读回（sysfs）［GAP：apply log 未 tee，仅 2/6 参读回］ | `nohv_deconst=1; nohv_deconst_rdtsc_single=1 (expect=1 -> PlanB); desc_trap=NA tf_dbfix=NA locky_B=NA locky_SLOPE=NA locky_MIN=NA locky_FLOOR=NA` | `nohv_deconst=1` 且 `nohv_deconst_rdtsc_single=1`（PlanB；若为 0 则按 PlanA 口径改判） | 窗内 `/sys/module/kvm_intel/parameters/{nohv_deconst,nohv_deconst_rdtsc_single}` 读回（`V3_DECONST_PARAM_CORRIGENDUM.md`） |
| W14 | 模块读回（pair）［GAP：apply log 未 tee；仅 open_state sv 可证］ | `kvm sv=NA ko=NA zst=NA; kvm-intel sv=NA ko=NA zst=NA; open_state sv=9687B612A8DAC45A/E393B4094C9C4319` | kvm sv `9687B612` / ko `99300396` / zst `02b6148e`；kvm-intel sv `E393B409` / ko `f1eb2b2f` / zst `75d4154f`；成对 | 窗内 `01_module_swap_root.sh` / open 日志读回 |
| W15 | evaluator 重评 pin | `V3_evaluator_47e5bf27-range.py sha=6770c7ca2f3a4114 (pinned 6770c7ca2f3a4114); DECONST_FIVE_TOOL_VERDICT=PASS` | PlanB 用 `V3_evaluator_47e5bf27-range.py` sha `6770c7ca…`；旧 `47e5bf27` 仅 PlanA/留档 | 重评脚本日志（evaluator sha + 结果） |
| W16 | 五工具 / GPU / CPU-Z 回归［逐条见 V3_APPENDIX_NOTE.md §2：G16a A+ 允许项 / G16e 已知 flake / G16i fill 解析 bug］ | `nohv33 PASS=27 FAIL=1 SKIP=2; pafish OK=51 TRACED=7 FAIL=0; hvdet Passed=3 n=4; vmpcheck IsProtected=1 IsVM=0; al-khaser 40 lines 11 GOOD 7 BAD; GPU 4x10de count=4 ok=4 smi_rc=0; CUDA kernels=8 mismatches=0; CPU-Z L5630 / CPUID CPUID / Ext 6.2C / Stepping B1 / MaxLeaf 0000000Dh` | nohv33 28P/0F/2S（A+ 允许 vmx_detected_2）；pafish 52/6/0 @uptime≥15min（51/7 mouse-speed 已知 flake）；hvdet 3/4；al-khaser ≤4 BAD 无新增；vmpcheck IsProtected=1/IsVM=0；GPU 4×code0 + CUDA mismatches=0；CPU-Z 身份 L5630/6.C.2/6.2C/B1/leaf 0xD | 窗内五工具/GPU/CPU-Z 实测输出 |
| W17 | R6 收窗与回滚复核 | `close_ok=True; run.sh=62a7c46f=True; reverse old=95F9EB6F1AC8658C/65844268154C8CDC; baseline 06851ee2 -c10/10=True; locks_FREE=True; vfio4x=True; no_GUARD/watchdog=True` | 双锁 FREE、vfio 4×、无监听、run.sh 回 `62a7c46f`、kvm pair 回旧对 `95F9EB6F`/`6584426815`（zst `da50b22b`/`f7ea9fac`）、baseline `06851ee2…` `-c` 10/10 OK、watchdog 正常退出 | 收窗日志 + 独立复核输出 |

> 备注：W10 / W11 的“仿真值”（i3193 的 20k Locky MC 与 54 项统计自检）仅作为**判据预期**，不得写入窗测结果槽位；
> 窗口若跑了统计自检脚本，须记录**实际输出**与本次采样口径。

## 2. 窗口执行前必读（pin 清单）

- V3 合流 patch：`kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff` sha `d51f2f25…`；
- V3 pair：见 `kvm/V3_DECONST_KVM_BUILD_RECORD.txt`（**拒用**旧对 / i3152 kvm-intel `7a0df2fc`/`00EC020E` / i3196 `3F3C3968`）；
- 参数：显式 `nohv_deconst=1 nohv_deconst_rdtsc_single=1` + 惯用 5 参（`V3_DECONST_PARAM_CORRIGENDUM.md`）；
- evaluator：`eval_scripts/V3_evaluator_47e5bf27-range.py` sha `6770c7ca…`（PlanB）；
- 对照口径：`V3_COMPARISON_BASELINE_i3137_i3164.md`；
- 纪律：单窗、root、watchdog、R6 收窗；不改门限/官方 run.sh/baseline/交付包原件；不碰
  `/root/vfio541-final-backup-20261230` 与 `/root/vfio541-native`；不复制 1.9G 树；pfx/私钥/口令不入包；不 push。

## 3. 窗后填值步骤（模板，窗测完成后执行）

```bash
cd <v3 prep 副本目录>

# 1) 按 §1 用窗测实测值替换 窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）（W1–W17 逐项；定位：grep -rn 'TBD-WIN' .）
#    同步更新：docs/V3_ADDENDUM_i3215_delivery_v3_prep.md §3 槽位表、kvm/V3_DECONST_KVM_BUILD_RECORD.txt §6、
#              docs/V3_COMPARISON_BASELINE_i3137_i3164.md §4（仅替换 窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md） 单元格）
# 2) 如窗内产生方式 A 截图 → 并入 screenshots/ 并重建 screenshots/MANIFEST.md + screenshots/SHA256SUMS
# 3) 重算 MANIFEST（幂等；跑两次比对 sha）
python3 tools/gen_manifest.py --root .
python3 tools/gen_manifest.py --root .        # 幂等
# 4) 校验
LC_ALL=C sha256sum -c MANIFEST.sha256
python3 SECURITY/verify_no_secrets.py          # 期望 hits=0 rc=0
grep -rn 'TBD-WIN' .                           # 仅余说明文字（无数字占位残留）
```

- 填值后不得预写、不得回填仿真数当实测数；任何数字须能指回窗内 `ul_report_*.json` / 日志 / 截图 sha。
- 如窗测走 **PlanA 回退**（`nohv_deconst_rdtsc_single=0`）：W9 的 `tail_g_t1` 期望改 `500 精确`（旧 evaluator）；
  其余槽位不变。
