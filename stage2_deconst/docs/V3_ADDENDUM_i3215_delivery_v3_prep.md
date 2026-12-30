# ADDENDUM_i3215 · 去常数化 v3 交付预备副本（goal 2979 stage2 · 选项 B · NON-APPLIED）

生成：2026-12-31（任务 11 / i3215，**零窗口只读 prep**）
状态：**预备副本**。未启窗、未 WinRM、未触 live / run.sh / baseline / 门限 / 交付包原件；窗测数值一律 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）`。

---

## 0. 本副本是什么

- **基**：i3188 终值冻结的 `tasks/11/DELIVERY_FOR_GIT/`（95 文件；`MANIFEST.sha256` `b97d37c4…` / 94 行 / 94/94 OK；
  `MANIFEST.md` `014e4338…`）→ 逐字节拷贝到本副本 `tasks/11/i3215/DELIVERY_v3_PREP/`（拷后先验 94/94 OK + sha 一致）。
- **并入**：goal 2979 第二阶段（去常数化）已确认的**确定性素材**（补丁/修订/台账/口径/自检），并把**窗测相关**数值
  统一留 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）`（`docs/V3_WINDOW_TBD_CHECKLIST.md`，W1–W17），**不预写任何未取得数字**。
- **不动原件**：`tasks/11/DELIVERY_FOR_GIT/`（95 文件 / `b97d37c4…`）、`i3137` / `i3188` / `i3200` / `i3210` 等全部未改；
  `DELIVERY_FOR_GIT` 本副本之外无任何写入。
- 规模：95 → **118 文件**（新增 23 个 V3 文件 + 修改 README / 主文档 / eval_scripts README / tools/gen_manifest.py /
  SECURITY 两件 / MANIFEST 重算）；详见 §2 与 `MANIFEST.md`。

## 1. 确定性素材（已确认，可直接入包）

| 素材 | 包内文件 | 身份 / sha256 |
|---|---|---|
| **KVM 合流 patch**（deconst i3190 `466d6f8c` × candA+CAND-RULE i3140 `ebf9308a`；373 行 / 15 hunk / 5 文件；base vmx.c `630a0b63`） | `kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff` | `d51f2f25c6c4d369fa8939ea47c7c56646052f3ed7dc0056bbda3131832878ad`（逐字节 = i3205 02） |
| KVM 合流说明（来源/基线 5 件 sha/应用后 5 件 sha/hunk/apply-reverse/PlanA-PlanB 开关/三套 pair 身份/拒用清单） | `kvm/V3_DECONST_KVM_PATCH_NOTES.md` | 见 MANIFEST |
| **选项 B 新 pair 台账**（kvm `99300396`/`9687B612`/`02b6148e`（与 i3152 kvm.ko 逐字节相同）+ kvm-intel `f1eb2b2f`/`E393B4094C9C43197B6C01F`/`75d4154f`；必须成对；拒用旧对 `95F9EB6F`/`6584426815`、i3196 deconst-only `3F3C3968`、i3152 kvm-intel `7a0df2fc`/`00EC020E`；modversions 成对证据；编译/offsets/reverse；回滚点） | `kvm/V3_DECONST_KVM_BUILD_RECORD.txt` | 见 MANIFEST |
| **参数口径 CORRIGENDUM**（二进制默认 `nohv_deconst=1` / `nohv_deconst_rdtsc_single=0` → 窗内必须显式 insmod `nohv_deconst=1 nohv_deconst_rdtsc_single=1` 并 sysfs 读回；回退 PlanA 用 `rdtsc_single=0`；legacy `nohv_deconst=0`） | `kvm/V3_DECONST_PARAM_CORRIGENDUM.md` | 见 MANIFEST |
| **evaluator 修订副本 `47e5bf27-range`**（仅 `nohv33:tail_g_t1 == 500` → `1 ≤ g_t1 ≤ 500`，1 hunk −2 +2，L858–859） | `eval_scripts/V3_evaluator_47e5bf27-range.py` | `6770c7ca2f3a41148edfd4662fd8bd7faaf3559d7e0938ff0324af47503dca11`（= i3200 copy） |
| 上述修订的 diff | `eval_scripts/V3_evaluator_47e5bf27_range.diff` | `0c0994db981292637808fb6bd732f17003b4229b95f5c90f4b45e3b6dc396717` |
| 旧 evaluator `47e5bf27` 留档 | `eval_scripts/V3_evaluator_47e5bf27_orig_ARCHIVE.py` | `47e5bf27d8d29d21742188c3e46ace3cf7311cd9af94fcf61e2d1ce34a15383d` |
| evaluator 说明（apply↔reverse 自验、双版本离线判定、pin 影响） | `eval_scripts/V3_EVALUATOR_RANGE_NOTES.md` | 见 MANIFEST |
| **i3193 统计学自检脚本 + 仿真结果**（11 件：`_deconst_core_i3193.py`、`03_sim_deconst_i3193.py`、`04_stat_check_i3193.py`、输出 json/txt ×4 组） | `eval_scripts/V3_stat_check/` + `README.md` | 逐件 sha 见 `eval_scripts/V3_stat_check/README.md`（= i3193 逐字节副本） |
| **i3164 / i3137 对照基线口径**（两窗分布、并集 6 / 8 逐项、candA/CAND-RULE 修复项、deconst 预期影响（仿真标「仿真」）、V3 验收期望） | `docs/V3_COMPARISON_BASELINE_i3137_i3164.md` | 见 MANIFEST |
| **`窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` 槽位清单**（W1–W17，含判据与唯一取值来源；窗后填值步骤） | `docs/V3_WINDOW_TBD_CHECKLIST.md` | 见 MANIFEST |

> 说明：i3193 的统计自检/仿真结果**只作判据预期**（非窗测）；窗口真实采样输出、Locky ratio、3 轮分数、
> 非 PASS 并集、方式 A 截图 sha 等全部留 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）`。

## 2. 新增 / 修改文件清单（相对 i3188 冻结包）

**新增 23 件**

| 文件 | 字节 | 说明 |
|---|---:|---|
| `kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff` | 12345 | 合流 patch（d51f2f25） |
| `kvm/V3_DECONST_KVM_PATCH_NOTES.md` | — | KVM 合流说明 |
| `kvm/V3_DECONST_KVM_BUILD_RECORD.txt` | — | 选项 B pair 台账 |
| `kvm/V3_DECONST_PARAM_CORRIGENDUM.md` | — | 参数口径更正 |
| `eval_scripts/V3_evaluator_47e5bf27-range.py` | 61202 | range 修订副本（6770c7ca） |
| `eval_scripts/V3_evaluator_47e5bf27_range.diff` | 770 | 1-hunk diff |
| `eval_scripts/V3_evaluator_47e5bf27_orig_ARCHIVE.py` | 61184 | 旧原件留档（47e5bf27） |
| `eval_scripts/V3_EVALUATOR_RANGE_NOTES.md` | — | evaluator 说明 |
| `eval_scripts/V3_stat_check/`（12 件） | — | i3193 脚本 + 仿真结果 + README |
| `docs/V3_ADDENDUM_i3215_delivery_v3_prep.md` | — | 本 ADDENDUM |
| `docs/V3_WINDOW_TBD_CHECKLIST.md` | — | `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` 槽位表 |
| `docs/V3_COMPARISON_BASELINE_i3137_i3164.md` | — | 对照基线口径 |

**修改件（相对 i3188 冻结态）**

| 文件 | 改动 |
|---|---|
| `README.md` | 新增 §10「去常数化 v3 交付预备（i3215）」；§1 快速自验数字更新（118 文件 / 117 行 / files_scanned=117） |
| `docs/11_uldetect_hardening.md` | 末尾追加 §11 指针（v3 文件与 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` 槽位；不改既有 §0–§10 文字） |
| `eval_scripts/README.md` | 追加 V3 说明（V3 evaluator / stat_check 条目） |
| `tools/gen_manifest.py` | 登记 23 个新文件的用途/来源 + 页眉（i3215）；生成器逻辑不变 |
| `SECURITY/README.md` / `SECURITY/secret_scan_result.txt` | 追加 i3215 重扫段（files_scanned / hits=0） |
| `MANIFEST.md` / `MANIFEST.sha256` | 由 `tools/gen_manifest.py` 重算（LC_ALL=C 相对路径） |

## 3. `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` 槽位（详见 `docs/V3_WINDOW_TBD_CHECKLIST.md`）

| 类别 | 槽位 | 取值来源 |
|---|---|---|
| 3 轮 full-72 分数 / 评级 / PWE / 均值 | W1–W4 | 窗内 3 个 `ul_report_*.json` |
| 逐项非 PASS 并集 | W5 | `findings[]`（对照 i3164 并集 6 / i3137 并集 8） |
| 首轮 PMU 塌缩 / hpet | W6–W7 | r1 JSON + hpet detail |
| 风险点：kuser/multiclock、nohv33 g_t1/g_t3/timing_6、Locky ratio | W8–W10 | 窗内实测输出（不得以仿真代填） |
| 真实统计自检输出 | W11 | 窗测采样实跑 |
| 方式 A 截图 sha + 配对 | W12 | 截图 + `screenshots/MANIFEST.md` + `SHA256SUMS` |
| 参数 / 模块 / evaluator 读回 | W13–W15 | 窗内 sysfs 读回 + 模块 readback + 重评日志 |
| 五工具 / GPU / CPU-Z 回归 | W16 | 窗内实测 |
| R6 收窗与回滚复核 | W17 | 收窗日志 + 独立复核 |

`grep -rn 'TBD-WIN' .` 在本副本中命中位置（均为槽位/说明文字）：主要槽位在 `docs/V3_WINDOW_TBD_CHECKLIST.md`
（W1–W17 表 + 说明）；其余为说明文字（本 ADDENDUM、`docs/V3_COMPARISON_BASELINE_i3137_i3164.md` §4、
`kvm/V3_DECONST_KVM_PATCH_NOTES.md` §5、`kvm/V3_DECONST_KVM_BUILD_RECORD.txt` §6、`eval_scripts/V3_stat_check/README.md`、
`README.md` §10、`docs/11_uldetect_hardening.md` §11、`eval_scripts/README.md`、`tools/gen_manifest.py`、`MANIFEST.md`、
`SECURITY/secret_scan_result.txt`）。**无数字槽位被预填**（`grep -rn '| [TBD' .` = 0）。

## 4. 本副本已完成的干跑校验（非 applied 到原件）

见 `tasks/11/i3215/` 输出：`01_copy_base_verify.out`、`02_gen_manifest_1.out`、`03_gen_manifest_2_idem.out`、
`04_sha256sum_c.out`、`05_verify_no_secrets.out`、`06_screenshots_sha256sum_c.out`、`07_tbd_win_grep.out`、
`08_independent_checks.out`、`09_originals_untouched.out`、`10_workdir_sha256sum_c.out`、`11_FREEZE_RECORD_i3215.txt`。
（数值待生成后由 FREEZE_RECORD 记录；本文件不预写。）

## 5. 窗后收官（操作者/下一轮照此）

1. 按 `docs/V3_WINDOW_TBD_CHECKLIST.md` §1 用窗测实测值替换 W1–W17（禁预写）。
2. 窗内截图/报告并入 `screenshots/` 并重建 `screenshots/MANIFEST.md` + `SHA256SUMS`（`eval_scripts/03_pickup_and_manifest.sh`）。
3. `python3 tools/gen_manifest.py --root .`（跑两次确认幂等）→ `LC_ALL=C sha256sum -c MANIFEST.sha256` →
   `python3 SECURITY/verify_no_secrets.py`（hits=0）→ `grep -rn 'TBD-WIN' .`（仅说明文字）。
4. 更新本 ADDENDUM 与 `11_FREEZE_RECORD`，由操作者决定是否 apply 到 `tasks/11/DELIVERY_FOR_GIT/`（**本副本未 apply**）并 push（**本副本未 push**）。
5. 红线：不改既有 evaluator 门限（range 副本已是唯一批准修订）；不启 HVCI/VBS；不碰
   `/root/vfio541-final-backup-20261230` 与 `/root/vfio541-native`；不复制 1.9G 树；pfx/私钥/口令不入包。
