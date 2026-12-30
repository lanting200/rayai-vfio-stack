# DELIVERY_FOR_GIT · 任务 11 交付素材包（UnderLens ul_detect 去虚拟化加固）

本目录是供操作者 push 到 GitHub `lanting200/rayai-vfio-stack` 的**交付素材整包**
（任务 11，2026-12-30；i3100 建骨架 → i3109 收尾补齐 → i3137 最终组合窗 → i3161 rebase → i3164 next rebuild 实测 → i3177 终值预备 → i3181 短窗补齐 → **i3188 终值冻结** → **i3215 去常数化 v3 交付预备（本次副本，NON-APPLIED）**）。**push 由操作者执行**；本包只备素材。

> **【阶段二 · 去常数化实验 / 附录交付（v3）】** 本目录是 `ul_detect/` 的**阶段二（goal 2979 去常数化）实验附录**，**非正式验收交付**；主交付仍为 v2（`DELIVERY_FOR_GIT`：full-72 顶棚 95.65、五工具干净）。
> - **去常数化实测成立**：ul_detect 全 72 项 3 轮 **95.65 / 95.65 / 94.73（全 S；mean 95.34、median 95.65、min 94.73）**；`rdtscp_cpuid_latency` p50=92；`korkin_10x_cpuid_stats` std≈60（60.3/61.1/61.9）；`r3_kuser_clock_audit` / `multiclock_consistency` 3/3 PASS；vmpcheck 3/3 PASS；nohv33 27P/1F(`vmx_detected_2`, A+ 允许)/2S，`tail_g_t1=56`（range `1<=g_t1<=500` 内）、`tail_g_t3=204`。
> - **仍为 experimental**：① al-khaser 第 5 条 BAD = `RDTSC which force a VM Exit` 已知 flake（静窗重跑因窗已关未成，未复核）；② 统计自检 G11 FAIL=13 属 host 抢占尖峰 + 采样量设计（i3236 归因：0 真实机制缺陷，待下一轮采样量补丁重测）；③ v3 自家 acceptance gate 10 FAIL 均为非机制项（G11 / G14a–f apply-log 证据缺口 / G16a A+ 允许项 / G16e 已知 flake / G16i fill 解析 bug）。
> - **未以 `--allow-acceptance-fail` 静默成“已验收”**；W13/W14 为 GAP（module-swap apply log 未 tee，open_state sv 可证），W11/W16 逐条见 `docs/V3_APPENDIX_NOTE.md`。

> **红线**：`certs/` 目录不拷入本包；pfx / 私钥 / 口令 / 脱敏清单一律不入 git；
> 包内仅以 sha256 指代证书/口令（无明文）。详见 `SECURITY/README.md`。
> 本包所有脚本均为 **NON-APPLIED**（可移植参考，不含宿主私有凭据与真实口令）。

## 1. 快速自验

```bash
cd DELIVERY_FOR_GIT
sha256sum -c MANIFEST.sha256          # LC_ALL=C 相对路径，逐文件校验（含 MANIFEST.md）
python3 SECURITY/verify_no_secrets.py # 只读秘密扫描；预期 self_excluded=1 files_scanned=117 hits=0 rc=0（i3215 v3 预备副本 118 文件；i3188 终值冻结时为 94 / 95 文件）
```

> 本目录相对 i3188 终值冻结包新增 23 个 V3 文件（去常数化合流 patch / evaluator range / 统计自检 / 对照基线），
> 详见 §10 与 `docs/V3_ADDENDUM_i3215_delivery_v3_prep.md`。W1–W17 槽位已按 i3213 PlanB 合流窗实测填入（`docs/V3_WINDOW_TBD_CHECKLIST.md`；非验收口径见 `docs/V3_APPENDIX_NOTE.md`）。

- `MANIFEST.sha256`：整包逐文件 sha256 清单（排除 `certs/`；覆盖除自身外全部文件）。
- `MANIFEST.md`：逐文件台账（文件名 / 字节 / sha256 / 用途 / 来源）+ **A–G 分类台账**。
- 台账由 `tools/gen_manifest.py` 生成；最终组合窗补齐由 `tools/fill_final.py` 自动完成（见 §5）。

## 2. 交付素材清单（A–G）

| 类 | 目录 | 内容 | 状态 |
|---|---|---|---|
| **A** | `kvm/` | **KVM 补丁最终版**（相对 pristine linux-7.0.0 单一 patch `FINAL_…head.patch`，980 行 sha `e5d828d2…`；增量 patch `INC_…`，298 行 sha `6a371e8f…`；基线参考 `base_…`；组件 diff；`KVM_PATCH_NOTES.md`；`KVM_BUILD_RECORD.txt`：kvm-intel sv `65844268154C8CDC0768CF5`、kvm/kvm-intel ko sha） | 就绪（`patch -p1 --dry-run` rc=0） |
| **B** | `qemu/` | **QEMU 补丁** `nohv_cpuid1_ebx_lp8.diff`（19 行 sha `5813b025…`，CPUID.1:EBX[23:16]→8）+ **BUILD_RECORD**（私有 QEMU sha `0cbd02ba…` / 85,055,808 B；锚点 `1007a416…` 未动）+ `QEMU_PATCH_NOTES.md` + `ENV_HITS_FIX.patch` | 就绪 |
| **C** | `configs/` | 官方 run.sh `62a7c46f` / xsave 候选 `88a8ab92`（+xsave & level=13）/ **最终组合 A2 run.sh `9db22d7f`（+xsave + level=13 + pin）** / 8c 验收档 `05912e22`；xsave diff；A2 diff；i3014 pin 候选 diff+helper；`99-kvm-nohv-locky.conf`（`B=3000 SLOPE=200 MIN=2300 FLOOR=5000`）；`CONFIGS.md`（含 A+ 8c/36c 两档说明） | 就绪 |
| **D** | `docs/` | `11_uldetect_hardening.md`（主文档草稿：63.59→95.65 时间线、逐项诊断、候选采纳/证伪、验收口径、回滚）；`ul_detect_72_item_matrix.md`；`xsave_reconcile_i3083.md`；**`ebx8_reconcile_i3107.md`**（EBX8 四轮逐项对账：失分构成/Fisher/容差/F1 B1–B7 判据与回滚序）；`README_MATERIALS.md`（GitHub README 素材）；`ADDENDUM_i3117_name_sha_audit.md` + `name_sha_ledger_i3116.tsv`（i3116 名实一致/数字可追溯审计落包）；**`ADDENDUM_i31xx_ebx8_reconcile.md`**（i3125 EBX8 对账落包，supersedes i3117 冻结记录）；**`ADDENDUM_i3137_final_freeze.md`**（i3137 最终组合窗 fill_final 冻结） | 最终组合窗已填（§4/§5/§9）；审计已入（§7）；EBX8 对账已入（§4.1/§7） |
| **E** | `screenshots/` | 方式 A 截图：i3137 最终组合窗 5 轮 `ul_final_20261230_200456.png` / `200507.png` / `200517.png` / `200700.png` / `200710.png`（90.53/95.28/94.35/94.72/95.28 S，主填 combo_2）+ 配对 `ul_report_i3119_combo_{1..5}.{json,md}` + meta；i3078 EBX8 窗 `ul_final_20261230_175436.png`（**91.20 S**，528,962 B，sha `e1a7e928…`）+ 配对 `ul_report_i3078_shot.{json,md}` + meta；`MANIFEST.md`/`SHA256SUMS`；`SCREENSHOTS_README.md` | 就绪（最终组合窗截图已入） |
| **F** | `eval_scripts/` + `tools/` | 截图（`01_guest_capture_ul.ps1` 方式 A / `02_host_qmp_screendump.sh` 兜底）、取回 `03_pickup_and_manifest.sh`；xsave apply/verify/restore；EBX8 build/revert/open-window/verify/cpuid_probe；`eval_scripts/README.md`；本包工具 `tools/gen_manifest.py`、`tools/fill_final.py` | 就绪（脱敏，无口令/凭据） |
| **G** | `SECURITY/` | `verify_no_secrets.py`（运行期读 certs_pass.txt、不回显）、`secret_scan_result.txt`（`files_scanned=94 hits=0`，i3188 终值冻结包；i3177 终值预备 94、i3161 rebase 80、i3137 冻结复验 75、i3125 为 52）、`README.md`（含 i3087 脱敏治理结论） | 就绪 |

## 3. 关键 sha256 台账（完整见 `MANIFEST.md`）

| 项 | sha256（前缀） | 备注 |
|---|---|---|
| KVM 主补丁 `FINAL_kvm-7.0.0-48-nohv-dvfio_head.patch` | `e5d828d2` | 980 行 / 35,378 B，相对 pristine 单一 patch |
| KVM 增量补丁 `INC_from_nohv-dvfio_to_head.patch` | `6a371e8f` | 298 行 / 11,619 B，相对 `base_…` 基线 |
| KVM 基线补丁 `base_kvm-7.0.0-48-nohv-dvfio.patch` | `c4d889c9` | 872 行，参考副本 |
| QEMU 补丁 `nohv_cpuid1_ebx_lp8.diff` | `5813b025` | 19 行 / 909 B |
| 私有 QEMU（EBX8） | `0cbd02ba` | 85,055,808 B；锚点 `1007a416` 未动 |
| run.sh 官方（36c 日用/复现） | `62a7c46f` | `configs/run.sh.orig_62a7c46f` |
| run.sh xsave 候选 | `88a8ab92` | `configs/run.sh.xsave_candidate_88a8ab92` |
| run.sh 最终组合 A2（+xsave + level=13 + pin） | `9db22d7f` | `configs/run.sh.candA2_combo_9db22d7f` |
| run.sh 8c 验收档 | `05912e22` | `configs/run.sh.8c_acceptance_05912e22` |
| kvm-intel srcversion | `65844268154C8CDC0768CF5` | 见 `kvm/KVM_BUILD_RECORD.txt` |
| 截图（i3078，91.20 S） | `e1a7e928` | 528,962 B，`screenshots/ul_final_20261230_175436.png` |
| 截图（i3137 组合窗，主填 combo_2 95.28 S） | `f8c6bb18` | 65,141 B，`screenshots/ul_final_20261230_200507.png`（另 4 轮截图见 screenshots/MANIFEST.md） |
| next rebuild 整合 patch `NEXT_REBUILD_02_combined_next_kvm_rebuild.diff` | `ebf9308a` | 132 行（candA + CAND-RULE） |
| next rebuild 新 `kvm.ko` srcversion / sha256 / zst | `9687B612…` / `99300396…` / `02b6148e…` | 须与 kvm-intel **成对**替换；i3164 实测后已 reverse 回旧对 |
| next rebuild 新 `kvm-intel.ko` srcversion / sha256 / zst | `00EC020E…` / `7a0df2fc…` / `e378665e…` | 详见 `kvm/NEXT_REBUILD_KVM_BUILD_RECORD.txt` |
| 截图（i3164 next rebuild 窗 3 轮，95.65/94.73/95.28 S） | `05753d64` / `95a61d6c` / `a1ee4027` | `screenshots/ul_final_20261230_211141.png` / `211152.png` / `211202.png` |

## 4. 分数时间线（ul_detect v1.1.0-p8，full-72 主口径）

| 阶段 | 轮次总分 / 评级 | 备注 |
|---|---|---|
| 基线 | 63.59 C（44P/5W/23E） | R3-only 64.89 C |
| RDTSCP clamp（i2957） | 75.17 B | |
| clampfix（i2964→i2977） | 88.67 / 92.13 / 92.50 S | R3-only 84.29 A（25P/2W/3E，含 contention 2.31） |
| xsave（i3067，88a8ab92） | 90.91 / 95.65 / 95.65 / 94.73 / 94.72 S（mean 94.33） | 顶棚 95.65，净 +3.15 |
| EBX8（i3078，0cbd02ba） | 87.37 / 92.50 / 91.58 S；截图轮 91.20 S（4 轮 mean 90.66） | vmpcheck 36c 4/4 PASS |
| 最终组合窗（A2 run.sh `9db22d7f` + EBX8 QEMU `0cbd02ba`，i3137） | 90.53 / 95.28 / 94.35 / 94.72 / 95.28（5 轮全 S；mean 94.032、median 94.72、best 95.28） | 主填 combo_2：`95.28 S（label=i3119_combo_2，ts=20261230_200507，截图 ul_final_20261230_200507.png，报告 ul_report_i3119_combo_2.json）`；见 §5 |
| R3-only 降级（testsign off，备档） | 89.84 A（27P/1W/2E） | 分支已放弃（与 84.29 非同一次运行；见 §7 审计） |
| **next rebuild（i3164，新 kvm pair `9687B612`/`00EC020E` + A2 `9db22d7f` + EBX8 `0cbd02ba`）** | 95.65 / 94.73 / 95.28（3 轮全 S；mean 95.22、median 95.28、min 94.73、max 95.65=顶棚） | 非 PASS 并集 6 ⊂ i3137 8 项；XSAVE 4 项 3/3 PASS；hpet 0/3 EXPOSED；窗后已 reverse 回旧对（见 §9） |

### 4.1 EBX8 对账与残余项（i3107 → i3125 落包，详见 `docs/ebx8_reconcile_i3107.md`）

**EBX8 四轮对账（36c + QEMU 0cbd02ba，run.sh 62a7c46f xsave-off，testsign=Yes）**

| 轮 | total | 评级 | P/W/E | 相对 92.50 顶棚 | 失分构成 |
|---|---:|---|---|---:|---|
| eb1 | 87.37 | A | 60/4/8 | −5.13 | PMU cp0 崩塌族 3.83（p7 0.93 + p8 3.27）+ hpet 0.93（pull）+ contention WARN 0.37 |
| eb2 | **92.50** | S | 63/4/5 | 0（顶棚） | —（100 − 恒定 7.13 − p7 稳态 WARN 0.37） |
| eb3 | 91.58 | S | 62/4/6 | −0.92 | contention EXPOSED 0.92（4.18x） |
| shot | 91.20 | S | 61/5/6 | −1.30 | hpet 0.93（raw_leak：2,585,656 kHz）+ contention WARN 0.37 |

- **顶棚 92.50 = 100 − 7.50**（恒定 8 项 7.13 + p7 稳态 WARN 0.37）；相对 95.65 的恒定差 3.15
  即 4 个 XSAVE 目标项（EBX8 是 xsave-off 同面）。
- **非 PASS 并集 12 == off8 并集**（8 恒定 + p7/p8/contention/hpet）；60/72 项 4/4 PASS 满分；
  **Fisher（ebx vs off8 / vs xs5）全部 p ≥ 0.128** → EBX8 不引入新计分 flake、也不修计分项。
- **残余项/容差要点**（5 轮，跨 17 轮口径）：
  - 崩塌族（p7/p8/pmu_root_freeze）：任一 EXPOSED ≤1/5；p8 PASS ≥4/5；p7 WARN ≥4/5（p7 PASS 未出现）。
  - hpet：EXPOSED ≤1/5（P0 容许 −0.93）；≥2/5 或 raw_leak 仅记异常观察、不据此回滚。
  - contention：max/solo<4.0 全程、EXPOSED ≤2/5、PASS ≥3/5。
  - `microarch_tlb_rsb` 大值（10104–25626，正常 ~200）为非计分观察，只记录不设回滚。
- **hpet raw_leak 亚形态与 P2 候选**：shot 轮 hpet_khz=2,585,656（1.126× kuser_tsc_khz，err 1314.85%）
  归因（inferred）= `nohv_clamp_tsc` 的 RDTSCP 迁移 skip 洞 → `out=real`（跨配置同源、非 EBX8 专属）；
  P2 non-applied 候选（skip 改合成 anchor / 截断跳变），**不进 F1**。
- **F1 组合窗 EBX8 判据/回滚序**：B1 exe sha=0cbd02ba → B2 CPUID（LP=0x08/max_basic_leaf=0xD）→
  B3 拓扑 18C36T → B4 CPU-Z 身份 → B5 vmpcheck 4/4 PASS（含 xsave 组合第一优先）→ B6 无 12 项外新非 PASS →
  B7 分数（≥4/5 轮 ≥94.5 等）；回滚先 xsave 再 EBX8 再 kvm 备份，F1 证据不得回灌 1408 gate。
  完整 B1–B7 表与回滚触发序见 `docs/ebx8_reconcile_i3107.md` §5。

五工具（nohv33 27P/1F(vmx_detected_2 允许)/2S、pafish 52/6/0（uptime≥15min）、hvdet 3/4、
al-khaser 234G/4B 无新增、vmpcheck 8c 2/2 + 36c EBX8 4/4 PASS）、GPU/CUDA、CPU-Z 身份均无回归；
1408/1409 既有 met 证据链保持可复现（详见 `docs/11_uldetect_hardening.md` §1.3/§5）。

## 5. 最终组合窗补齐记录与补齐步骤

- **最终值**：i3137 组合窗 5 轮 90.53 / 95.28 / 94.35 / 94.72 / 95.28（全 S；mean 94.032、median 94.72、best 95.28）；
  主填轮（combo_2）`95.28 S（label=i3119_combo_2，ts=20261230_200507，截图 ul_final_20261230_200507.png，报告 ul_report_i3119_combo_2.json）`；已由 `tools/fill_final.py` 填入并重算 MANIFEST/sha。

**填入位置**：`docs/11_uldetect_hardening.md`（§0/§2/§9）、`docs/README_MATERIALS.md`、
`screenshots/SCREENSHOTS_README.md`、本文件（§4）；占位标记已在正文清零（仅余工具/说明文字）。

**补齐步骤**（最终组合窗 = A2 run.sh（+xsave + level=13 + pin，`9db22d7f`）+ EBX8 私有 QEMU `0cbd02ba`，full-72 + 方式 A 截图；已执行）：

1. 按 §6 的窗纪律跑完最终组合窗，从 guest 取回：`ul_report_*.json`、`ul_report_*.md`、方式 A 截图 `ul_final_*.png`。
2. 在宿主（拿一份临时副本或直接对包）先干跑（`--dry-run` 为显式干跑标志，默认即干跑；i3122 的 1-hunk 修复已并入，i3125）：
   ```bash
   python3 tools/fill_final.py \
     --report-json <最终轮 ul_report_*.json> \
     --report-md   <最终轮 ul_report_*.md> \
     --png         <最终轮 ul_final_*.png> \
     --label final_combo --dry-run
   ```
3. 确认 PLAN 无误后加 `--apply`（幂等；重跑同输入字节一致）：
   - 拷贝截图/报告进 `screenshots/` + 写 `.meta.txt`；
   - 把 4 个文件里的全部占位标记替换为 `分数 评级（label=…，ts=…，截图 …，报告 …）`；
   - 在 `docs/11_uldetect_hardening.md` 追加 `<!-- FILL_FINAL:BEGIN -->` 块（总分 + ≥8 项扣分）；
   - 重算 `screenshots/SHA256SUMS`，再跑 `tools/gen_manifest.py` 重算 `MANIFEST.md` + `MANIFEST.sha256`。
4. 复核：`sha256sum -c MANIFEST.sha256`（全 OK）、`python3 SECURITY/verify_no_secrets.py`（hits=0）、
   `grep -rn 'TBD-FINAL' .` 仅应命中本说明文字与工具模式串，正文档中应无占位标记。
5. `tools/fill_final.py` 的 dry-run + apply 自验记录：`/var/lib/rayai/data/tasks/11/i3109/` 与
   `/var/lib/rayai/data/tasks/11/i3122/`（均在包副本上跑，未写已封原件；i3122 演练确认 apply 全链：
   9 处占位 → 幂等 → MANIFEST 全 OK → 扫描 hits=0）。
6. 最终窗收尾一键脚本与 runbook（i3122，可直接引用、无需重造）：
   `tasks/11/i3122/20_post_window_closing.sh`（mock 自测 `POST_WINDOW_CLOSING_OK`）、
   `21_RUNBOOK_final_window_closing.md`（一页式 runbook）、
   `22_PLACEHOLDERS_AND_MATERIALS.md`（占位符清单 + 最终窗交回素材清单）。

## 6. 窗口与纪律（执行最终组合窗时照此）

- 单窗口、root 起窗、watchdog 硬 deadline、R6 收窗（TERM qemu/swtpm → unlink GUARD → 核双锁 FREE /
  vfio 4× / 端口仅回环 / baseline OK）；收窗后还原官方 run.sh `62a7c46f`。
- 不改 evaluator/门限、不开 HVCI/VBS、不动锚点 QEMU `1007a416` 与 `/root/vfio541-final-backup-20261230`、
  `/root/vfio541-native`。
- 截图统一方式 A（`eval_scripts/01_guest_capture_ul.ps1`）。

## 7. 审计落包（i3116/fact 3116 → i3117）与待入事项

- **名实一致 / sha-数字可追溯审计（已入）**：详见 **`docs/ADDENDUM_i3117_name_sha_audit.md`** 与
  `docs/name_sha_ledger_i3116.tsv`（i3106 零窗口只读审计 fact 3116 的落盘形态，i3117 冻结复验）。
  要点：
  - i3005 两件名实不符副本（`evaluator_47e5bf27_readonly.py` 实为 `0c6264d3`/orig evaluator 0xD；
    `run.sh.orig.readonly` 实为 `88a8ab92`/xsave 候选）**不在本包内**（全树 grep 0 命中、`0c6264d3` 0 命中），无需移除/替换；
    真 `47e5bf27` = i2080（0xB），官方 `62a7c46f` 权威副本 = `i3024/run.sh.orig`。
  - 其余候选/只读件 sha 与文档一致；19 份 ul_report JSON 重解析与 72×9 矩阵 0 不一致。
  - 口径更正已按 ADDENDUM 落包：**84.29 = 25P/2W/3E**（含 `r3_multicore_cpuid_contention` 2.31；扣分合计 15.71）；
    **vanguard full-72 扣分 = 1.14**（score 1.70/2.84，非 1.70）；
    `27P/1W/2E` 仅适用于 testsign-off 89.84（另一运行），不与 84.29 混用。
  - 包内不含 `i3005` 两个名实不符副本；不得直接拷入 git（如只读引用按 ADDENDUM §1 另名）。
- **EBX8 对账落包（i3125，本包当前冻结基线）**：`docs/ebx8_reconcile_i3107.md`（i3107 四轮逐项对账的
  README-ready 版：87.37/92.50/91.58/91.20、顶棚 92.50、失分构成 87.37=92.50−5.13、非 PASS 并集 12==off8、
  Fisher 全 p≥0.128、raw_leak 亚形态与 P2 候选、F1 B1–B7 判据/容差/回滚序）+ `docs/ADDENDUM_i31xx_ebx8_reconcile.md`
  （说明与 i3117 冻结记录的关系：**supersedes i3117 冻结为当前冻结态**；i3117 冻结记录原样保留在
  `tasks/11/i3117/04_FREEZE_RECORD_i3117.txt`，旧 MANIFEST sha `2bf1c3ad…` 记录在新 ADDENDUM 中）。
  另并入 i3122 的 1-hunk 修复：`tools/fill_final.py` 现显式接受 `--dry-run`（与 README §5 示例命令一致；
  i3122 的 20/21/22 收尾脚本/runbook 可直接引用）；重跑 `tools/gen_manifest.py` 并重扫（hits=0）。
- **最终组合窗已补齐（i3137 → fill_final 冻结）**：A2 run.sh（+xsave + level=13 + pin，`9db22d7f`）+ EBX8 QEMU `0cbd02ba`，
  5 轮 90.53/95.28/94.35/94.72/95.28（全 S；mean 94.032、median 94.72、best 95.28）；主填 combo_2 `95.28 S（label=i3119_combo_2，ts=20261230_200507，截图 ul_final_20261230_200507.png，报告 ul_report_i3119_combo_2.json）`；
  5 轮方式 A 截图入 `screenshots/`，`tools/fill_final.py` 已填并重算 MANIFEST/sha + 重扫；详见 `docs/ADDENDUM_i3137_final_freeze.md`。
- `docs/11_uldetect_hardening.md` 仍为「draft（可提交稿）」，可由操作者审后 commit。
- 候选A（i3000/3030）**已否决（fact 3112；13 轮 PMU 对账+仿真：修不掉 p7/p8 塌缩、反把正常轮 cp0 推到门限边沿）**，
  最终组合窗未含候选A；contention pinning（i3014，A2 组合 = +xsave + level=13 + pin，run.sh `9db22d7f`）
  已用于最终组合窗（未改 KVM 补丁）。KVM 补丁（`kvm/FINAL_*`）仍对应 kvm-intel sv `65844268154C8CDC0768CF5`。
- 本包路径中的宿主机绝对路径（`/var/lib/rayai/data/tasks/11/...`）为原任务环境路径，移植时自行替换。

## 8. next rebuild 增补（i3158 预置 + i3161 对账并入；NON-APPLIED 槽位）

- 本节为 i3158 next-rebuild 预置条目，由 i3161 零窗口只读对账后并入 i3137 最终冻结包（合并基线 76 文件 /
  `MANIFEST.sha256` `1a69c57e…`）：新增 5 个文件（`kvm/NEXT_REBUILD_*` ×3、
  `docs/ADDENDUM_i3158_next_rebuild_preset.md`、`tools/fill_next_rebuild.py`）+ `docs/11_uldetect_hardening.md` §10。
  原预置副本仍留在 `tasks/11/i3158/DELIVERY_FOR_GIT_next_rebuild/`。
  - `kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff`（candA + CAND-RULE 单一整合 patch，
    132 行，sha `ebf9308a…`；`patch -p1 --dry-run` rc=0）；
  - `kvm/NEXT_REBUILD_KVM_PATCH_NOTES.md`（增量说明：基线四件 sha、apply/reverse、GATE2 引用）；
  - `kvm/NEXT_REBUILD_KVM_BUILD_RECORD.txt`（i3152 新模块台账：kvm / kvm-intel 成对替换 + zst sha）；
  - `docs/11_uldetect_hardening.md` §10（candA / CAND-RULE / xsave-EBX8-pin / GATE2 fix 章节，
    8 个 NR 槽位留 `TBD-FINAL` 占位）；
  - `docs/ADDENDUM_i3158_next_rebuild_preset.md`、`tools/fill_next_rebuild.py`。
- **窗后一键 apply 序**（next rebuild 窗完成后）：
  `tools/fill_next_rebuild.py --ledger <json> --apply`（先，消费 §10 的 8 个 NR 槽位）
  → `tools/gen_manifest.py` → `sha256sum -c MANIFEST.sha256`
  → `python3 SECURITY/verify_no_secrets.py`（hits=0）→ 更新冻结记录。
  （最终组合窗占位已由 i3137 `fill_final.py` 填完；**不要**在 `fill_next_rebuild` 之前重跑
  `fill_final.py`——它会把 §10 的 8 个 NR 占位也一并替换成最终组合窗分数文本。）
- 完整台账/占位清单/校验输出见 `tasks/11/i3158/04_FREEZE_RECORD_DRAFT_i3158.txt` 与
  `tasks/11/i3158/05_ONE_PAGER_HANDOFF_i3158.md`；rebase 对账见 `tasks/11/i3161/`。

## 9. next rebuild 实测窗与终值冻结（i3164 → i3177 → i3181 短窗 → i3188）

- **i3164 next rebuild 窗已跑并收窗**（21:06:08–21:23:59 CST）：新 kvm pair（kvm sv `9687B612A8DAC45AAF4083F` /
  kvm-intel sv `00EC020E3AC3D0B497347B6`，zst `02b6148e…`/`e378665e…`；整合 patch `ebf9308a…`）
  + A2 run.sh `9db22d7f` + private_ebx8 QEMU `0cbd02ba`；3 轮 full-72 **95.65 / 94.73 / 95.28** 全 S
  （mean 95.22、median 95.28、min 94.73、max 95.65=顶棚）；窗后已 `reverse` 回旧对（95F9EB6F/6584426815）。
- **i3181 短窗补齐（new kvm pair 复装 → 22:14:28 干净收窗）**：
  - pafish64 **51 OK / 7 traced / 0 FAIL** @uptime 15min（第 7 条 traced=「Checking mouse speed」，
    i3155 已知 RTT 鼠标 flake、可接受；**非 52/6 基线，记已知偏离**，0 FAIL）；
  - al-khaser 全量 **270 行 / 234 GOOD / 4 BAD**（= 基线，无新增；110 s；BAD 4 项=基线；
    「RDTSC Locky trick」「RDTSC which force a VM Exit (cpuid)」GOOD → 不复现 i3164 首跑 5 BAD，印证 i3171 负载敏感 flake）；
  - vmpcheck_p1 **3/3 PASS**（EXIT=0；IsProtected=1 / IsVM=0 / IsDebugger=0）；
  - guest 还原态：testsigning=Yes / nointegritychecks=Yes / hypervisorlaunchtype=Off；`UlDetectDrv.sys` 41968 B sha `74a49574…`；
    `sc query UlDetectDrv`=1060；ROOT_RAYAI_COUNT=0；
  - CPUID 探针：leaf 0xB sub1 EBX=0x24(36) / 0x80000008 ECX=0 / leaf 0xD EAX=3 EBX=0x240 ECX=0x240 / MAX_BASIC_LEAF=0xD /
    leaf1 EBX=0x02080800 / WMI 18C36T=True；
  - 收窗复核（22:14:40）：run.sh 回 `62a7c46f`、kvm pair 回 `95F9EB6F/6584426815`、zst `da50b22b…/f7ea9fac…`、
    baseline `06851ee2…` `-c` 10/10 OK，窗口 CLOSED；见 `tasks/11/i3181/30_LEDGER_i3186_SHORTWIN_CLOSE.md`。
- **终值冻结（i3188）**：本包为 i3177 终值预备副本填满 `[TBD-SHORTWIN]` 后的**终值交付包**（95 文件）；
  **supersedes i3137 冻结**（原 76 文件 / MANIFEST `1a69c57e…` 备份于
  `tasks/11/i3188/DELIVERY_FOR_GIT_superseded_i3137_frozen/`，记录 `00_SUPERSEDES_RECORD_i3137.md`）。
- **残余项与已知 flake 口径**（详见 `docs/11_uldetect_hardening.md` §5.3）：顶棚 95.65 = 100 − 4.35 固定残余
  （smp 1.85 + vanguard 1.14 + xcore 0.62 + ipi 0.37 + p7 0.37）；`microarch_tlb_rsb` 子判据 >1000 属
  gate（diff≥120000）host 抢占残因 → **可接受 flake**（PASS 0.84 恒不扣分）；pafish 51/7 第 7 条 mouse speed 为已知 flake。
- **复现口径（验收窗 → 当前 live）**：验收窗用 **new kvm pair**（kvm sv `9687B612A8DAC45AAF4083F` / kvm-intel sv
  `00EC020E3AC3D0B497347B6`，zst `02b6148e…`/`e378665e…`，**必须成对**；整合 patch `ebf9308a…`）+ A2 run.sh `9db22d7f`
  + private_ebx8 QEMU `0cbd02ba`；**当前 live 已 R6 收窗并 reverse 回旧对**（kvm sv `95F9EB6F1AC8658C1FB9B0D` /
  kvm-intel sv `65844268154C8CDC0768CF5`，zst `da50b22b…`/`f7ea9fac…`）+ 官方 run.sh `62a7c46f` +
  baseline `06851ee2…` 10/10 OK。复现序：apply 新 pair → apply A2 run.sh（62a7c46f→9db22d7f）→ export QEMU_BIN=private_ebx8
  → 3 轮 full-72 → R6 收窗（`02_05` patched --module-state new）→ `01` reverse 回旧对 → baseline -c 10/10 → 终检。
- **一键 apply 序已执行（i3188）**：`docs/SHORTWIN_TBD_CHECKLIST.md` 已全部填值 → `tools/gen_manifest.py` 重算 MANIFEST
  → `LC_ALL=C sha256sum -c MANIFEST.sha256` 全 OK → `python3 SECURITY/verify_no_secrets.py` hits=0；
  **未重跑 `tools/fill_final.py`**（本副本已无 `[TBD-FINAL]` 占位）；push 由操作者执行。

## 10. 去常数化 v3 交付预备（i3215，NON-APPLIED）

- **背景**：goal 2979 第二阶段（消除 RDTSCP/RDTSC clamp 的常数化伪造特征）；Owner 裁定 O-UL-DECONST 选 **PlanB（全量去常数）**，
  并批准**唯一一处门限修订**（evaluator `47e5bf27` 的 `nohv33:tail_g_t1 == 500` → `1 ≤ g_t1 ≤ 500`，在副本 `47e5bf27-range` 内）。
- **本次（i3215）在 i3188 终值冻结 95 文件（`MANIFEST.sha256` `b97d37c4…`）的副本上并入确定性素材**（原 `DELIVERY_FOR_GIT/` 未动）：
  - `kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff` —— **合流 patch** `d51f2f25…`
    （deconst i3190 `466d6f8c` × candA+CAND-RULE i3140 `ebf9308a`；373 行 / 15 hunk / 5 文件；base vmx.c `630a0b63`），
    说明见 `kvm/V3_DECONST_KVM_PATCH_NOTES.md`（含 PlanA/PlanB 参数开关）；
  - `kvm/V3_DECONST_KVM_BUILD_RECORD.txt` —— **选项 B 新 pair 台账**（必须成对）：
    kvm.ko `99300396` / sv `9687B612` / zst `02b6148e`（= i3152 kvm.ko 逐字节相同）+
    kvm-intel.ko `f1eb2b2f` / sv `E393B4094C9C43197B6C01F` / zst `75d4154f`；
    拒用旧对 `95F9EB6F`/`6584426815`、i3196 deconst-only `3F3C3968`、i3152 kvm-intel `7a0df2fc`/`00EC020E`；
  - `kvm/V3_DECONST_PARAM_CORRIGENDUM.md` —— **参数口径更正**：二进制默认 `nohv_deconst=1` / `nohv_deconst_rdtsc_single=0`
    （= PlanA）→ 窗内 PlanB 必须**显式** `insmod nohv_deconst=1 nohv_deconst_rdtsc_single=1` 并 sysfs 读回；
    回退 PlanA 用 `rdtsc_single=0`；
  - `eval_scripts/V3_evaluator_47e5bf27-range.py`（sha `6770c7ca…`，1-hunk `01_evaluator_47e5bf27_range.diff` `0c0994db…`，
    旧原件留档 `V3_evaluator_47e5bf27_orig_ARCHIVE.py` `47e5bf27`）与 `V3_EVALUATOR_RANGE_NOTES.md`；
  - `eval_scripts/V3_stat_check/` —— i3193 统计学自检脚本与仿真结果（`04_stat_check` strict PlanB PASS=46/0；
    仿真 `03_sim` PASS=54/0；**仿真非窗测**）；
  - `docs/V3_COMPARISON_BASELINE_i3137_i3164.md` —— 对照基线（i3137 5 轮 mean 94.032 / 并集 8；i3164 3 轮 mean 95.220 / 并集 6；deconst 预期影响）；
  - `docs/V3_WINDOW_TBD_CHECKLIST.md` —— **W1–W17 槽位（已按 i3213 PlanB 窗实测填入）**（3 轮 full-72 分数/非 PASS 并集/Locky ratio/统计自检输出/
    方式 A 截图 sha 等，**禁预写未取得数字**；窗后填值步骤）；
  - `docs/V3_ADDENDUM_i3215_delivery_v3_prep.md` —— 本 ADDENDUM（新增/修改文件台账 + 纪律）。
- **本副本为预备（NON-APPLIED）**：未启窗、未 WinRM、未触 live/run.sh/baseline/门限/交付包原件；
  窗测数值已按 i3213 PlanB 窗实测填入；本包为阶段二实验附录，不并入 v2 主证据。
