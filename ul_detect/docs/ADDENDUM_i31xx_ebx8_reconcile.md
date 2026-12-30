# ADDENDUM · EBX8 四轮逐项对账落包（i3107 → i3125；supersedes i3117 冻结）

生成：2026-12-30 19:5x CST（任务 11；i3125 接 fact 3124 / fact 3120，并并入 i3122 的 fill_final `--dry-run` 1-hunk 修复）。
依据：fact 3124（i3107 零窗口只读对账结论：EBX8 四轮 87.37/92.50/91.58/91.20，顶棚 92.50，
非 PASS 并集 12 == off8 并集，Fisher 全 p≥0.128，raw_leak 亚形态与 P2 候选，F1 B1–B7 判据/容差/回滚序）、
fact 3120（i3117 冻结复验：51 文件、MANIFEST 50/50 OK、扫描 hits=0）、i3122 演练（fact 3130：
fill_final argparse 缺陷 → `--dry-run` 不被接受，25_ 1-hunk 修复；apply 全链已验）。
范围：`DELIVERY_FOR_GIT/` 内新增/更新；**不修改** `xsave_reconcile_i3083.md`、`ul_detect_72_item_matrix.md`、
`11_uldetect_hardening.md`、`screenshots/*`、`configs/*`、`kvm/*`、`qemu/*`、`eval_scripts/*`、
`ADDENDUM_i3117_name_sha_audit.md`、`name_sha_ledger_i3116.tsv` 等既有原件。

## 0. 一句话

i3078 EBX8 四轮 full-72 逐项对账以 README-ready 形态入包 → **`docs/ebx8_reconcile_i3107.md`**；
`docs/README_MATERIALS.md` 与顶层 `README.md` 的「分数时间线 / 残余项」小节已补 EBX8 对账/容差/回滚要点；
并入 i3122 的 `tools/fill_final.py --dry-run` 1-hunk 修复（README §5 示例命令现可原样跑通）；
MANIFEST 重算、秘密扫描重跑（hits=0）并**重新冻结**。
**本文件说明的冻结态 supersedes i3117 冻结记录为当前冻结态**；i3117 的旧冻结记录原样保留
（`tasks/11/i3117/04_FREEZE_RECORD_i3117.txt`，不删不改），其审计结论与数字口径全部沿用、无变更。

## 1. 与 i3117 冻结基线的关系（supersedes）

| 项 | i3117 冻结态（变更前） | i3125 重冻结态（本次） |
|---|---|---|
| 包内文件数 | 51 | **53**（+2 新 docs） |
| MANIFEST.sha256 | 50 行，sha `2bf1c3ad…` | **52 行**（见 `tasks/11/i3125/04_FREEZE_RECORD_i3125.txt`） |
| MANIFEST.md | sha `9a005bf1…` | 由 `tools/gen_manifest.py` 重算（见冻结记录） |
| README.md | sha `b615e02b…` | sha `f5146a5b…`（§4 新增 4.1 EBX8 对账/残余项；§5/§7 补 dry-run 修复与 i3122 收尾件指针） |
| docs/README_MATERIALS.md | sha `b9ab8fe6…` | sha `561fb371…`（§7 EBX8 对账摘要等） |
| tools/gen_manifest.py | sha `367a2ac3…` | sha `97d773b6…`（登记新文件 + 页眉 + fill_final 说明） |
| tools/fill_final.py | sha `054381cb…` | sha `2165c72d…`（= i3122 `25_fill_final.patched.py`；`--dry-run` 显式接受） |
| SECURITY/README.md | sha `da1f95c3…` | sha `aae2053e…`（扫描规模 50→52 / 包 51→53） |
| 扫描结果 | `files_scanned=50 hits=0` | **`files_scanned=52 hits=0`**（见 `SECURITY/secret_scan_result.txt` i3125 段） |

- **动手前基线核对**：i3122 在 19:22 / 19:28 / 19:33 三次核对 DELIVERY_FOR_GIT 冻结基线一致
  （`tasks/11/i3122/00_BASELINE_i3122.txt`）；i3125 动手前独立复核 `LC_ALL=C sha256sum -c MANIFEST.sha256`
  → **50/50 OK**，MANIFEST.sha256 sha = `2bf1c3ad…` 与 i3117 冻结记录一致 → **基线一致，无漂移，故按计划改**。
- i3117 的审计口径结论（84.29=25P/2W/3E、vanguard 扣分 1.14、i3005 映射、nohv33 等价口径）**原样保留**，
  本 ADDENDUM 不改任何数字口径。

## 2. 本次改动台账（i3117 → i3125）

**新增（2）**

| 文件 | 字节 | sha256 | 说明 |
|---|---:|---|---|
| `docs/ebx8_reconcile_i3107.md` | 17383 | `beb1701f2ba44f097e7ad48b49f55f67bc4a781c92a57c2c89181e34c457fe88` | `tasks/11/i3107/REPORT_i3107.md` 提炼的 README-ready 版：EBX8 4 轮 87.37/92.50/91.58/91.20、顶棚 92.50、失分构成 87.37=92.50−5.13、非 PASS 并集 12 == off8 并集、Fisher 全 p≥0.128、hpet pull/raw_leak 亚形态与 P2 候选（不进 F1）、F1 B1–B7 判据/容差/回滚序、分数时间线/残余项表 |
| `docs/ADDENDUM_i31xx_ebx8_reconcile.md` | （见 MANIFEST.md） | （见 MANIFEST.md） | 本文件：与 i3117 冻结记录的关系（supersedes）、改动台账、重算后台账 |

**修改（7）**

| 文件 | before sha | after sha | 改动摘要 |
|---|---|---|---|
| `README.md` | `b615e02b…` | `f5146a5b…` | §1 files_scanned 50→52；§2 D/G 行补 EBX8 对账件与扫描数；§4 新增「4.1 EBX8 对账与残余项」（4 轮表/顶棚/并集/Fisher/容差/raw_leak P2/F1 判据）；§5 标 `--dry-run` 现为显式标志并指向 i3122 的 20/21/22 收尾件；§7 加 i3125 EBX8 落包 + supersedes 说明。**3 处最终组合窗占位原样保留（后由 i3137 fill_final 填入，见 ADDENDUM_i3137_final_freeze.md）** |
| `docs/README_MATERIALS.md` | `b9ab8fe6…` | `561fb371…` | §1 EBX8 行补对账口径（4 轮含 shot、并集、Fisher）；§2 加 EBX8 残余与容差要点；§4 路径列表加对账件；§5 EBX=8 结论补对账；§6 加 i3125 注记；新增 §7 EBX8 对账摘要。**1 处最终组合窗占位原样保留（后由 i3137 fill_final 填入）** |
| `tools/gen_manifest.py` | `367a2ac3…` | `97d773b6…` | 登记 2 个新 docs；README/README_MATERIALS/SECURITY/fill_final 源注更新；A–G 分类说明 D 行更新；页眉生成/审计提示更新 |
| `tools/fill_final.py` | `054381cb…` | `2165c72d…` | **并入 i3122 的 25_ 1-hunk 修复**：新增 `--dry-run` 标志（默认即 dry-run；显式给定时 `apply=False`，优先于 `--apply`）。apply↔reverse 已自验（054381cb ⇄ 2165c72d，与 i3122 patched 副本逐字节一致） |
| `SECURITY/README.md` | `da1f95c3…` | `aae2053e…` | 结论 50→52 / 包 51→53；最终结果行更新；命中史加第 6 行（i3125）；§3 加 i3125 行 |
| `SECURITY/secret_scan_result.txt` | `2950203e…` | 见 MANIFEST.md | generated_at 刷新至 i3125；加 i3125 段（files_scanned=52 hits=0） |
| `MANIFEST.md` / `MANIFEST.sha256` | `9a005bf1…` / `2bf1c3ad…` | 见冻结记录 | `tools/gen_manifest.py` 重算（幂等） |

**未改（既有原件，sha 与 i3117 pin 一致）**：`docs/xsave_reconcile_i3083.md`、`docs/ul_detect_72_item_matrix.md`、
`docs/11_uldetect_hardening.md`、`docs/ADDENDUM_i3117_name_sha_audit.md`、`docs/name_sha_ledger_i3116.tsv`、
`screenshots/` 全部文件（png/json/md/meta/MANIFEST/SHA256SUMS）、`configs/*`、`kvm/*`、`qemu/*`、
`eval_scripts/*`、`SECURITY/verify_no_secrets.py`；`tasks/11/` 其它目录原件一律未动。

## 3. 占位与 fill_final 兼容

- `PLACEHOLDER_FILES` 内最终组合窗占位计数保持 **9**（i3137 fill_final 已填清零）（`docs/11_uldetect_hardening.md` 4 +
  `docs/README_MATERIALS.md` 1 + `screenshots/SCREENSHOTS_README.md` 1 + `README.md` 3）；本次新增/修改的
  `docs/ebx8_reconcile_i3107.md` 与本文件**不含**该标记；`docs/ADDENDUM_i3117_name_sha_audit.md` 的
  1 处历史提及未动（不在 `PLACEHOLDER_FILES`，fill_final 不处理），`tools/fill_final.py` 2 处模式字面量未动。
- 在包副本（`tasks/11/i3125/pkg_copy/`）上跑 `tools/fill_final.py --dry-run`：PLAN 显示同基线
  （11_uldetect_hardening 4 / README_MATERIALS 1 / SCREENSHOTS_README 1 / README 3）且 dry-run 不改文件；
  `tools/gen_manifest.py` 重跑幂等（逐字节一致）。记录见 `tasks/11/i3125/`。
- **i3122 遗留 argparse 缺陷已闭环**：合并前 `--dry-run` 会 rc=2；合并后 README §5 示例命令原样可跑
  （默认仍为 dry-run，`--dry-run` 与 `--apply` 同时给出时 `--dry-run` 优先）。i3122 的
  `20_post_window_closing.sh` / `21_RUNBOOK_final_window_closing.md` / `22_PLACEHOLDERS_AND_MATERIALS.md`
  在 README §5 第 6 条指向（在 `tasks/11/i3122/`，未拷入包）。
- 新文档不含口令/私钥/pfx；仅以 sha256 指代产物。

## 4. 落盘与复核（任务 11 i3125 工作目录）

- `04_FREEZE_RECORD_i3125.txt`：新冻结台账（文件数 / MANIFEST 行数与 sha / 校验输出 / 扫描输出）。
- `05_sha256sum_c.out`（52/52 OK）、`06_verify_no_secrets.out`（hits=0）、
  `07_fill_final_dryrun.out`、`08_gen_manifest_idempotent.out`、`09_pkg_copy_verify.out`。
- 告警：**`DELIVERY_FOR_GIT/` 已重冻结（i3125），可经操作者 push**（本任务不 push）；
  最终组合窗占位已由 `tools/fill_final.py` 于 i3137 补齐并重算 MANIFEST/重扫（见 `ADDENDUM_i3137_final_freeze.md`）。
