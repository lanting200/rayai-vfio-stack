# ADDENDUM · i3164 next rebuild 实测窗（新 kvm pair）与 i3177 终值预备副本

生成：2026-12-30（任务 11；i3164 窗 21:06:08–21:23:59 CST → i3170 收窗/回滚 → i3173 对账
→ i3177 零窗口只读终值预备副本）
状态：**终值预备副本（i3177 自有目录，非原地改 `DELIVERY_FOR_GIT` 原件）** —— 以 i3161 rebase 副本
（81 文件 / `MANIFEST.sha256` `c4a8ee19…` / 80 行 80/80 OK）为基，在自有目录建
`tasks/11/i3177/DELIVERY_FOR_GIT_final_prep/`；原 `tasks/11/DELIVERY_FOR_GIT/`（76 文件 / `1a69c57e…`）、
`tasks/11/i3158/`、`tasks/11/i3161/`、`tasks/11/i3137/` 全部原件未改。

## 0. 一句话

i3164 next rebuild 窗（新 kvm pair `9687B612…`/`00EC020E…` + 整合 patch `ebf9308a…` + A2 run.sh
`9db22d7f` + private_ebx8 QEMU `0cbd02ba`）3 轮 full-72 **95.65 / 94.73 / 95.28** 全 S
（mean 95.22、median 95.28、min 94.73、max 95.65=顶棚）；`docs/11_uldetect_hardening.md` §10.6 的
8 个 NR 槽位已由 `tools/fill_next_rebuild.py --ledger <json> --apply` 填入 i3164 实测值；
3 张方式 A 截图 + 配对 json/md + meta（12 件）并入 `screenshots/` 并重建 `screenshots/MANIFEST.md` +
`SHA256SUMS`；短窗后才能定的槽位原统一留 `[TBD-SHORTWIN]`，**已由 i3181 短窗补齐并由 i3188 落值**（见 §8 与 `docs/SHORTWIN_TBD_CHECKLIST.md`）。

## 1. 窗配置与结果（i3164；来源 `tasks/11/i3173/00_LEDGER_i3164_RECONCILE_i3173.md`）

- 配置：新 kvm pair（kvm sv `9687B612A8DAC45AAF4083F` / kvm-intel sv `00EC020E3AC3D0B497347B6`，
  zst `02b6148e…` / `e378665e…`，解压 sha `99300396…` / `7a0df2fc…`，**必须成对**）
  + A2 run.sh `9db22d7f`（+xsave + level=13 + pin）+ private_ebx8 QEMU `0cbd02ba`
  + guest testsigning=Yes / full-72 主口径。
- 窗态：21:06:08 OPEN → 21:23:59 CLOSED（watchdog `IDLE_WINDOW_CLOSED_NORMALLY elapsed=1071s trigger=NONE`）；
  21:23:50 收窗、21:24:08 reverse 回旧对（i3170/fact 3172；`baseline/original.sha256` 10/10 OK，`06851ee2…`）。

| 轮 | label | report ts | total | grade | P/W/E | 非 PASS |
|---|---|---|---:|---|---|---|
| 1 | `i3164_combo_1` | 2026-12-30T21:11:42 | **95.65** | **S** | 67/3/2 | smp(E)、vanguard(W)、xcore_tsc_skew(E)、ipi_and_nmi(W)、below4g_pmu_p7(W) |
| 2 | `i3164_combo_2` | 2026-12-30T21:11:52 | **94.73** | **S** | 66/3/3 | 上列 + contention(E, 4.19x) |
| 3 | `i3164_combo_3` | 2026-12-30T21:12:02 | **95.28** | **S** | 66/4/2 | 上列 + contention(W, 2.67x) |

- 汇总：mean **95.22** / median **95.28** / min **94.73** / max **95.65**（顶棚）。
- 算术：顶棚 95.65 = 100 − 4.35 固定残余（smp 1.85 + vanguard 1.14 + xcore 0.62 + ipi 0.37 + p7 0.37）；
  r2 = 95.65 − 0.92（contention EXPOSED）；r3 = 95.65 − 0.37（contention WARN 0.55→0.92 差 0.37）。
- 非 PASS 并集 6 项 ⊂ i3137 并集 8 项（`r0_pmu_root_freeze_channel`、`r0_hw_timers_pm_hpet` 已消，无新增）。
- 收益兑现：candA — 3/3 首跑 PMU 塌缩未现（cp0=0.000、p8 3.27×3、pmu_root_freeze 3.26×3、p7 WARN 0.56×3，
  dInst cp0=0 / 无 2^48−k）；CAND-RULE — hpet 0/3 EXPOSED（err 3.10/3.50/1.98% 与 1.98/2.71/1.01%、rd=200）；
  XSAVE 4 项 3/3 PASS；`rdtscp_cpuid_latency` 500×3、`korkin` 5000×3、`hv_ext` 500×3、`kuser_clock_audit`、
  `multiclock_consistency`、`active_vmi_canary`（spikes=0）、`ept_split_jitter`（outliers=0）均不回归。
- 观察：`microarch_tlb_rsb` 子判据 2/3 轮 >1000（tlb_hit 7312.6(r2)/7684.6(r3)、rsb_post 23094.6(r2)），
  但 severity 仍 PASS 0.84、不扣分（归因交 i3176）；contention 3 轮 1P/1W/1E 记既有 flake 谱系（i3014）。

## 2. 截图（方式 A）12 件入包（`screenshots/`）

| run | png（B） | png sha256 | json sha256 | md sha256 | meta sha256 |
|---|---|---|---|---|---|
| 1（95.65 S） | `ul_final_20261230_211141.png`（63069） | `05753d64f4f722d1c6f6b0641824222b005e6e29373619df41468c9db0f35d90` | `46a61236…` | `7ee69d58…` | `58d05d30…` |
| 2（94.73 S） | `ul_final_20261230_211152.png`（65116） | `95a61d6cb6d1c45bc6ca7fb1bcf306f97cd88b8b1be9ceaa52a141508d001c9a` | `a4794c46…` | `17f50c70…` | `1e247c01…` |
| 3（95.28 S） | `ul_final_20261230_211202.png`（65107） | `a1ee4027ebd7742b04724d84d4089b8f89ff4ec8ef63194e0602d8d7be98cc68` | `691f2454…` | `3efeced1…` | `cbcbb7f9…` |

- 完整 12 件 sha 见 `screenshots/SHA256SUMS`（由 `i3085/90_manifest.py` 重建，screenshots=9 paired=9 unpaired=0）。
- 配对报告：`ul_report_i3164_combo_{1,2,3}.{json,md}`；meta：`ul_final_20261230_2111{41,52}.meta.txt`、`ul_final_20261230_211202.meta.txt`。
- 来源逐字节拷贝自 `tasks/11/i3164/screenshots/`；与 `tasks/11/i3173/01_screenshots_sha256_i3164.txt` 12/12 一致。

## 3. 五工具 / GPU / CUDA / CPU-Z（i3164 窗内实跑）

| 项 | 结果 | 备注 |
|---|---|---|
| nohv33 | 27P / 1F(`vmx_detected_2`，A+ 允许) / 2S（等价 28P/0F/2S） | `cmd-output/03c_fast_three.out` |
| hvdet64 | 3/4 | 既有 `[Profiling CPUID against FYL2XP1]` |
| pafish64 | i3164 未跑（`03c` uptime=5min）→ **i3181 短窗补测：51 OK / 7 traced / 0 FAIL @uptime 15min** | 第 7 条 traced=「Checking mouse speed」（i3155 已知 RTT 鼠标 flake、可接受；非 52/6 基线、记已知偏离，0 FAIL；见 `11_uldetect_hardening.md` §5.3） |
| al-khaser 全量 | 首跑 233 GOOD / 5 BAD（新增 1 BAD `RDTSC which force a VM Exit (cpuid)`）；重跑 **234 GOOD / 4 BAD**（= 基线）；**i3181 短窗再跑 270 行 / 234 GOOD / 4 BAD**（110 s，ALK_ANALYSIS_DONE=1） | 新增 BAD 归因 i3171（120000-tick 负载敏感 flake）；短窗 RDTSC VM-exit 项 GOOD、回 4 BAD 基线 |
| vmpcheck_p1 | i3164 n=1 PASS（EXIT=0；IsProtected=1 / IsVM=0 / IsDebugger=0）；**i3181 短窗补齐 3/3 PASS** | 3 次运行均 EXIT=0、IsProtected=1 / IsVM=0 / IsDebugger=0（输出 sha `706cadca…`×3） |
| GPU | PNP10DE_COUNT=4 全 code=0；nvidia-smi rc=0 | `03f_gpu_cpuz.out` |
| CUDA | `CUDA_OK … mismatches=0` | `03g_cuda.out` |
| CPU-Z 身份 | L5630 / 6.C.2 / Ext 6.2C / B1 / max_basic_leaf=0xD | `03f_gpu_cpuz.out`（新文件 `cpuz_i3164.txt.txt`） |
| CPUID 探针 | leaf1 ebx=0x02080800（LP 0x08）、ecx 0fba2223（XSAVE/OSXSAVE=1）、leaf 0xD eax=3 ebx=0x240、MAX_BASIC=0xd；**i3181 短窗补齐：leaf 0xB sub1 EBX=0x24(36) / ECX=0x201、leaf 0x80000008 EAX=0x3028 ECX=0、leaf 0xD EAX=3 EBX=0x240 ECX=0x240、MAX_BASIC_LEAF=0xD、leaf1 EBX=0x02080800、WMI 18C36T=True** | CPU-Z 新鲜件 `cpuz_i3174.txt.txt` 123444 B sha `9daa3e78…`（L5630/6.C.2/6.2C/B1/VT-x/AES/L3 16MB） |
| guest 还原态 | **i3181 短窗取证**：testsigning=Yes / nointegritychecks=Yes / hypervisorlaunchtype=Off；`UlDetectDrv.sys` 41968 B sha `74A49574A1EAF0DC4388F60A82657934F776A988C80C8E1F32E3358DAF179345`；`sc query UlDetectDrv`=1060（服务未安装）；ROOT_RAYAI_COUNT=0 / PUB_RAYAI_COUNT=0；MACHINE=`DESKTOP-7K2M4Q` | 与 i3164 旁证一致（testsign=Yes）；证据 `i3181/cmd-output/13_restore_state.out` |

## 4. 本次改动（i3177 终值预备副本 vs i3161 rebase 81 文件）

**新增（14）**

| 文件 | 说明 |
|---|---|
| `screenshots/ul_final_20261230_211141.png` / `.meta.txt` | 方式 A 截图 + meta：i3164_combo_1（95.65 S） |
| `screenshots/ul_final_20261230_211152.png` / `.meta.txt` | 方式 A 截图 + meta：i3164_combo_2（94.73 S） |
| `screenshots/ul_final_20261230_211202.png` / `.meta.txt` | 方式 A 截图 + meta：i3164_combo_3（95.28 S） |
| `screenshots/ul_report_i3164_combo_{1,2,3}.{json,md}` | 同轮 ul_detect 报告（6 件） |
| `docs/ADDENDUM_i3164_next_rebuild_window.md` | 本文件 |
| `docs/SHORTWIN_TBD_CHECKLIST.md` | 短窗 `[TBD-SHORTWIN]` 待填清单（取值来源/判据/填法） |

**修改（主要）**

| 文件 | 改动摘要 |
|---|---|
| `docs/11_uldetect_hardening.md` | §0/§1.1/§2 增补 i3164 行与残余/顶棚说明；§10 状态更新；§10.1/§10.2 结论补 i3164 实测；§10.5 补 i3164 实测行；§10.6 8 个 NR 槽位由 `tools/fill_next_rebuild.py --apply` 填实（i3164 实测值）；新增 §10.7 `[TBD-SHORTWIN]` 槽位、§10.8 new kvm pair 台账；§8 索引补 2 件 |
| `README.md` | §3 sha 台账补 next rebuild patch/模块/截图行；§4 时间线补 i3164 行；新增 §9「next rebuild 实测窗与终值预备（i3164 → i3177）」+ 短窗后一键 apply 序 |
| `docs/README_MATERIALS.md` | §1 分数表补 i3164 行；§2 残余补 i3164 顶棚说明；§3 sha 台账补新 pair/截图；§5/§6 补 i3164/i3177 注记；§4 截图路径补 i3164 3 轮 |
| `kvm/KVM_PATCH_NOTES.md` | 新增 §4「next rebuild 应用态实测（i3164）」：整合 patch `ebf9308a`、新 pair sv/sha/zst、必须成对、A2 `9db22d7f`、QEMU `0cbd02ba`、3 轮结果、回滚点 |
| `kvm/NEXT_REBUILD_KVM_PATCH_NOTES.md` | 状态改为「已在 i3164 实测并 reverse 回旧对」，新增 §5 实测结果 |
| `kvm/NEXT_REBUILD_KVM_BUILD_RECORD.txt` | 状态行补 i3164 实测 + 已回滚到 §2 现役 pair |
| `configs/CONFIGS.md` | §2 补 next rebuild 新 pair（i3164 实测后已回旧对）说明 |
| `screenshots/SCREENSHOTS_README.md` | 新增 §4 i3164 3 轮截图表与说明 |
| `screenshots/MANIFEST.md` / `SHA256SUMS` | 由 `i3085/90_manifest.py` 重建（9 截图全配对；含 i3164 3 轮与差异表） |
| `tools/gen_manifest.py` | 登记 12 个新截图 + 2 个新 docs；更新被改文件描述与页眉/来源注 |
| `SECURITY/README.md` / `SECURITY/secret_scan_result.txt` | 追加 i3177 终值预备副本重扫段（`files_scanned=94 hits=0 EXIT_RC=0`）与改动史 |
| `MANIFEST.md` / `MANIFEST.sha256` | 由 `tools/gen_manifest.py` 重算（幂等） |

**未改**：`kvm/FINAL_*`、`kvm/INC_*`、`kvm/base_*`、`kvm/component_*`、`kvm/KVM_BUILD_RECORD.txt`、
`qemu/*`、`configs/run.sh*`、`eval_scripts/*`、`tools/fill_final.py`、`tools/fill_next_rebuild.py`、
`docs/ADDENDUM_i3117_name_sha_audit.md`、`docs/name_sha_ledger_i3116.tsv`、`docs/ebx8_reconcile_i3107.md`、
`docs/ADDENDUM_i31xx_ebx8_reconcile.md`、`docs/ADDENDUM_i3137_final_freeze.md`、`docs/ADDENDUM_i3158_next_rebuild_preset.md`、
`docs/xsave_reconcile_i3083.md`、`docs/ul_detect_72_item_matrix.md`、`SECURITY/verify_no_secrets.py` 等既有原件
（除本节列出的修改项外 sha 与 i3161 rebase 基线一致）。

## 5. fill_next_rebuild 填值台账（§10.6 的 8 个 NR 槽位）

`tools/fill_next_rebuild.py --ledger tasks/11/i3177/i3164_next_rebuild_ledger.json --apply`：
8/8 槽位填入；`NR_SLOTS_AFTER=8 NR_TBD_LEFT=0 TBD_TOTAL_DOC_AFTER=0`；`TBD-SHORTWIN` 槽位不在
`[TBD-FINAL]` 判据内（`fill_next_rebuild.py` 只拒绝值中的 `[TBD-FINAL]`）。输入 dry-run 输出见
`tasks/11/i3177/`（`03_fill_next_rebuild_dryrun.out`、`04_fill_next_rebuild_apply.out`）。

| 槽位 | 填入值（摘要） |
|---|---|
| full72_scores | 95.65 / 94.73 / 95.28（3 轮全 S；mean 95.22、median 95.28、min 94.73、max 95.65=顶棚） |
| kvm_srcversion | `9687B612A8DAC45AAF4083F` |
| kvm_sha256 | `99300396…`（28570552 B） |
| kvm_zst_sha256 | `02b6148e…`（5310669 B） |
| kvm_intel_srcversion | `00EC020E3AC3D0B497347B6` |
| kvm_intel_sha256 | `7a0df2fc…`（12645888 B） |
| kvm_intel_zst_sha256 | `e378665e…`（2218729 B） |
| regress_conclusion | 五工具/GPU/CUDA/CPU-Z 已取证实测 + 4 项 `[TBD-SHORTWIN]`（pafish / al-khaser 归因 / vmpcheck×3 / guest 还原态） |

## 6. 冻结复验（在 `tasks/11/i3177/DELIVERY_FOR_GIT_final_prep/` 副本上）

- `LC_ALL=C sha256sum -c MANIFEST.sha256`：**94/94 OK**（rc=0）。
- `python3 SECURITY/verify_no_secrets.py`：`self_excluded=1 files_scanned=94 hits=0 EXIT_RC=0`。
- `tools/gen_manifest.py` 连续两次运行：MANIFEST.md / MANIFEST.sha256 sha 逐字节一致（幂等）。
- 包内文件数：**95**（含 `MANIFEST.sha256`）；`MANIFEST.sha256` **94 行**（覆盖除自身外全部文件，含 MANIFEST.md）。
- `docs/11_uldetect_hardening.md` sha256 = `a3353ea9847b807ddc631df9a50e646f5cc310c4862061cbe94c33a59f684285`（§10.6 填值后）。
- 最终 `MANIFEST.md` / `MANIFEST.sha256` 的 sha256 以包内文件与 `tasks/11/i3177/` 的冻结输出
  （`16_sha256sum_c_final.out`、`17_verify_no_secrets_final.out`、`15_FREEZE_RECORD_i3177.txt`）为准
  （本文件自身也在 `MANIFEST.sha256` 内，故不在包内自引用最终值）。
- `certs/` 不在包内；pfx/私钥/口令未入包、未回显；未 push。

## 7. 红线

- 未原地改 `tasks/11/DELIVERY_FOR_GIT/`、`i3158/`、`i3161/`、`i3137/` 任何原件；全部改动只在
  `tasks/11/i3177/DELIVERY_FOR_GIT_final_prep/`（自有目录副本）。
- 未启窗、未 WinRM、未触 live 模块/zst/官方 run.sh `62a7c46f`/baseline/门限；未碰
  `/root/vfio541-final-backup-20261230` 与 `/root/vfio541-native`；未复制 1.9G 内核树；未做全盘扫描。
- 不预写未取得数字：i3164 未取证项一律 `[TBD-SHORTWIN]`，取值来源见 `docs/SHORTWIN_TBD_CHECKLIST.md`。

## 8. i3181 短窗补测与 i3188 终值冻结（原 `[TBD-SHORTWIN]` 全部落值）

- **i3181 短窗**（new kvm pair 复装，21:50:26 OPEN → 22:14:28 CLOSED，R6 收窗 + reverse 回旧对 + baseline 10/10 OK）：
  | 项 | 终值 | 证据 |
  |---|---|---|
  | pafish64 | **51 OK / 7 traced / 0 FAIL** @uptime 15min（22:07:11）；第 7 条 traced=「Checking mouse speed」（i3155 已知 flake） | `i3181/cmd-output/04_guest_pafish.out`、`fetched/i3174_pafish.txt` |
  | al-khaser 全量 | **270 行 / 234 GOOD / 4 BAD**（= 基线，无新增；110 s；ALK_ANALYSIS_DONE=1） | `i3181/cmd-output/14_alk_full.out`、`fetched/i3174_alk_full_stdin.txt` |
  | vmpcheck_p1 ×3 | **3/3 PASS**（EXIT=0；IsProtected=1 / IsVM=0 / IsDebugger=0） | `i3181/cmd-output/11_vmpcheck_x3.out` |
  | guest 还原态 | testsigning=Yes / nointegritychecks=Yes / hypervisorlaunchtype=Off；`UlDetectDrv.sys` 41968 B sha `74a49574…`；ROOT_RAYAI_COUNT=0 | `i3181/cmd-output/13_restore_state.out` |
  | CPUID 探针 | leaf 0xB sub1 EBX=0x24(36) / 0x80000008 ECX=0 / leaf 0xD EAX=3 EBX=0x240 ECX=0x240 / MAX_BASIC_LEAF=0xD / leaf1 EBX=0x02080800 / WMI 18C36T=True | `i3181/cmd-output/12_cpuz_leaf.out`、`fetched/cpuz_i3174.txt.txt` |
  | contention 多轮 | 未做（可选；不改门限、不单开窗） | i3173 ledger |
- **残余项口径**（i3176/fact 3184）：`microarch_tlb_rsb` >1000 = gate（diff≥120000）host 抢占残因 → 可接受 flake（PASS 0.84 恒不扣分）；
  pafish 51/7 第 7 条 mouse speed = 已知 flake；详见 `docs/11_uldetect_hardening.md` §5.3。
- **i3188 终值冻结**：本 ADDENDUM 所属包（`tasks/11/i3177/DELIVERY_FOR_GIT_final_prep/`）已按 `docs/SHORTWIN_TBD_CHECKLIST.md`
  逐项填值并重算 MANIFEST（`tools/gen_manifest.py` 幂等）、`sha256sum -c` 全 OK、`verify_no_secrets.py` hits=0，
  随后 **apply 到 `tasks/11/DELIVERY_FOR_GIT/`**（终值 95 文件，supersedes i3137 冻结 76 文件 / `1a69c57e…`；
  旧冻结态备份与 supersedes 记录留 `tasks/11/i3188/`）。复现口径：验收窗用 new kvm pair；当前 live 已 R6 reverse
  回旧对 `95F9EB6F/6584426815` + run.sh `62a7c46f`（见 `docs/11_uldetect_hardening.md` §5.3/§10.8）。
