# SECURITY · 交付包秘密卫生说明（口令 / 证书 / 私钥一律不入库）

生成：2026-12-30（任务 11 / i3109 接续 i3100 交付包收尾）。
适用对象：`tasks/11/DELIVERY_FOR_GIT/` 整包（拟由操作者 push 到 `lanting200/rayai-vfio-stack`）。

## 1. 结论（一句话）

**本包 CLEAN**：全包 118 个文件（扫描器自身自排除后 117 文件；i3215 v3 交付预备副本 = i3188 终值冻结 95 文件 + 23 个 V3 文件 + 重算 MANIFEST；i3188 终值冻结时为 95 文件 / 94 扫描）扫描 **0 命中** ——
无 pfx 口令字节、无 pfx/证书容器、无 PEM/PKCS12 私钥内容、无 `*.pfx/*.p12/*.key/*.kdbx/*.pass` 文件名。
`certs/` 目录**从未拷入本包**；`certs_pass.txt` 只在任务 11 顶层（600），不在包内。

## 2. 扫描器与结果

| 项 | 内容 |
|---|---|
| 扫描器 | `verify_no_secrets.py`（只读；运行时从 `/var/lib/rayai/data/tasks/11/certs_pass.txt` 读入口令字节做内存比对，**从不打印/写回口令**；只输出 token 的 sha256 前缀 `edda45b55249…`） |
| 运行方式 | `python3 DELIVERY_FOR_GIT/SECURITY/verify_no_secrets.py` |
| 扫描范围 | `DELIVERY_FOR_GIT/` 全树全部文件（含二进制 png/json），`SECURITY/` 自身也在扫描范围内（仅排除扫描器本文件，见 §2.1） |
| 排除项 | `certs/` —— 本就不在包内，不拷；`certs_pass.txt` —— 不在包内；无其它排除 |
| 结果文件 | `secret_scan_result.txt`（完整命令输出 + 扫描历史/处置 + 独立复核 + verdict） |
| 最终结果 | `self_excluded=1 files_scanned=117 hits=0 EXIT_RC=0`（i3215 v3 交付预备副本 118 文件；i3188 终值冻结包 94；i3177 终值预备 94；i3161 rebase 80；i3137 冻结复验 75；i3158 预置 57；i3125 为 52；i3117 为 50；i3109 收尾为 48） |

### 2.1 命中历史与处置（全部为假阳性，已闭环）

| # | 时点 | 结果 | 判定/处置 |
|---|---|---|---|
| 1 | 首次运行（42 文件，扫描器尚无自排除） | `files_scanned=42 hits=1` → `HIT SECURITY/verify_no_secrets.py :: key_marker:BEGIN_<ALGO>_PRIVATE_KEY` | **自命中/假阳性**：该字面量是扫描器自己的 `KEY_MARKERS` 模式列表，不是私钥。处置：加自排除（`SELF`/`self_excluded=1`，跳过 `verify_no_secrets.py` 自身），`KEY_MARKERS` 原样保留 |
| 2 | 自排除后（41 文件） | `files_scanned=41 hits=0` | 干净 |
| 3 | 加入本 README 与 secret_scan_result 后（48 文件） | `hits=2`（本 README 与结果文件引用了完整 PEM 头字面量） | **文档字面量假阳性**：改写为 `BEGIN_<ALGO>_PRIVATE_KEY`（不改变扫描器模式）；无真实秘密 |
| 4 | i3109 收尾运行（48 文件） | `files_scanned=48 hits=0 EXIT_RC=0` | 干净（结果见 `secret_scan_result.txt`） |
| 5 | **i3117 冻结复验**（新增 ADDENDUM + ledger 后 50 文件） | `files_scanned=50 hits=0 EXIT_RC=0` | 干净（结果见 `secret_scan_result.txt` 末尾 i3117 段） |
| 6 | **i3125 EBX8 对账落包/重冻结**（新增 `docs/ebx8_reconcile_i3107.md` + `docs/ADDENDUM_i31xx_ebx8_reconcile.md`，并更新 README/README_MATERIALS/gen_manifest/SECURITY 后包内 53 文件） | `files_scanned=52 hits=0 EXIT_RC=0` | 干净（结果见 `secret_scan_result.txt` 末尾 i3125 段） |
| 7 | **i3137 最终组合窗 fill_final 冻结**（新增 A2 run.sh/diff + 5 轮截图/报告/meta + ADDENDUM_i3137，更新 README/docs/configs/screenshots/tools/SECURITY；包内 76 文件） | `files_scanned=75 hits=0 EXIT_RC=0` | 干净（结果见 `secret_scan_result.txt` 末尾 i3137 段） |
| 8 | **i3158 next rebuild 预置副本（NON-APPLIED，独立目录）重扫**（53 冻结基线 + 5 新增 = 58 文件；冻结包未改） | `files_scanned=57 hits=0 EXIT_RC=0` | 干净（结果见 `secret_scan_result.txt` 末尾 i3158 段） |
| 9 | **i3161 rebase 副本重扫**（i3137 冻结 76 + i3158 增补 5 = 81 文件；在 `tasks/11/i3161/rebase_dryrun/` 副本上干跑，原 `DELIVERY_FOR_GIT/` 未改） | `files_scanned=80 hits=0 EXIT_RC=0` | 干净（结果见 `secret_scan_result.txt` 末尾 i3161 段） |
| 10 | **i3177 终值预备副本重扫**（i3161 rebase 81 + i3164 12 件截图/报告/meta + 2 新 docs = 95 文件；自有目录副本 `tasks/11/i3177/DELIVERY_FOR_GIT_final_prep/`，原 `DELIVERY_FOR_GIT/` 76 文件未改） | `files_scanned=94 hits=0 EXIT_RC=0` | 干净（结果见 `secret_scan_result.txt` 末尾 i3177 段） |
| 11 | **i3188 终值冻结重扫**（i3177 终值预备 95 文件填满 `[TBD-SHORTWIN]` 并重算 MANIFEST；先副本后 apply 到 `tasks/11/DELIVERY_FOR_GIT/`，supersedes i3137 冻结） | `files_scanned=94 hits=0 EXIT_RC=0` | 干净（结果见 `secret_scan_result.txt` 末尾 i3188 段） |
| 12 | **i3215 去常数化 v3 交付预备副本重扫**（i3188 终值冻结 95 文件 + 23 个 V3 文件（合流 patch / evaluator range / stat_check / 对照基线 / `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` 清单）= 118 文件；自有目录副本 `tasks/11/i3215/DELIVERY_v3_PREP/`，原 `tasks/11/DELIVERY_FOR_GIT/` 未改） | `files_scanned=117 hits=0 EXIT_RC=0` | 干净（结果见 `secret_scan_result.txt` 末尾 i3215 段） |

- 独立复核（不同实现，`i3109/independent_scan.py`）：49 文件全扫
  → token 命中 0、pfx sha256 命中 0、PEM 私钥 0、禁用扩展名 0、
  仅 `key_marker_literal_hits=1`（= 扫描器模式字面量，同上）。两次结果一致。

### 2.2 若后续改动再次命中：处置规则

1. **严禁回显秘密**：任何报告/日志/fact 只允许用 sha256 前缀指代
   （口令 stripped token sha256 前缀 `edda45b55249…`、pfx sha256 `98ce9798…`）；
2. 先定位命中文件/行号并判定是「真泄漏」还是「模式字面量/文档描述」；
3. 真泄漏 → 立即从交付包删除该文件（或换脱敏副本），不得原地改已 pin 的原件；
4. 处置后重跑本扫描器 + 独立复核，并重算整包 `MANIFEST.sha256` / `MANIFEST.md`；
5. 若怀疑秘密已随 git 历史流出 → 轮换口令/证书（由操作者处理，不在本包范围）。

## 3. 脱敏治理结论（引用 i3087 / fact 3104，零窗口只读盘点）

| 项 | 结论 |
|---|---|
| tasks/10 明文口令命中 | **265 文件 / 736 处 / 719 行**（`*.md/*.sh/*.ps1/*.txt`，389,749 文件全扫，sudo 复扫一致）；分类 signing 17 + evidence 10 + status_copy 215 + cmd_trace 23。**全部不进入交付 / 不入 git**（属任务 10 历史证据树，不在本包） |
| 被 pin 情况 | 143/265 被同树 `SHA256SUMS` 直接 pin（含 17/17 signing 源文件），且含 1409 冻结证据 live `STATUS.md` sha `ff47d8f8…`；**原地脱敏会破坏 1408/1409 可复现性** → 判定**不得原地改写** |
| `certs/` 目录 | **不拷**：`certs/Beijing Huxin Hutong … Co.pfx`（6984 B，sha256 `98ce9798…6e8b`）与 `certs_pass.txt` 永远不进入 `DELIVERY_FOR_GIT/` 与 git |
| pfx / 私钥 / 口令 / 脱敏清单 | **一律不入 git**；i3087 的 `06_REDACT_MANIFEST.tsv` / `redact_manifest_full.json` / `01_HITS_*.tsv`（含掩码上下文）也不拷入本包 |
| i2985/cmd-output 唯一命中 | `tasks/11/i2985/cmd-output/output-1798614020-225.txt` 第 2 行 1 处（worker trace 里带口令字面的 grep 命令行；文件 30084 B sha256 前缀 `e4c82177…`）。**非交付物、未 pin、无引用** → 处置：**不入包**（保持原样留在内部 tasks/11 目录，可选 `i3087/05_REDACT_nonapplied.py --copies-out` 生成脱敏副本；当前判定不建议 in-place） |
| tasks/11 全量扫（i3087） | 790 文件（含 26 个 root-only 窗口目录）除秘密本体外 **0 泄漏**；本包为其子集 → 0 泄漏 |
| i3106/i3116 审计（名实不符/替换告警） | **已入**（fact 3116 → i3117 落包）：`DELIVERY_FOR_GIT` 内**不含** i3005 两件名实不符副本（全树 grep 0 命中、sha `0c6264d3` 0 命中）→ 移除/替换 0 项；说明见 `docs/ADDENDUM_i3117_name_sha_audit.md` 与 `docs/name_sha_ledger_i3116.tsv`；i3117 冻结后重扫 hits=0 并重算 MANIFEST |
| i3125 EBX8 对账落包 | **已入**：新增 `docs/ebx8_reconcile_i3107.md`（i3107 四轮对账 README-ready）+ `docs/ADDENDUM_i31xx_ebx8_reconcile.md`（supersedes i3117 冻结为当前冻结态，旧记录保留在 `tasks/11/i3117/`）；重算 MANIFEST 并重扫 hits=0 |
| i3137 最终组合窗补录 | **已入**：`docs/ADDENDUM_i3137_final_freeze.md` + 5 轮截图/报告/meta + `configs/run.sh.candA2_combo*`；`fill_final.py` 填 9 处占位并重算 MANIFEST（`1a69c57e…`/75 行）；重扫 hits=0（files_scanned=75） |
| i3158 / i3161 next rebuild 增补 | **NON-APPLIED 槽位**：i3158 预置副本（58 文件）→ i3161 对账 rebase 并入本包（81 文件）；新增 5 文件（`kvm/NEXT_REBUILD_*` ×3、`docs/ADDENDUM_i3158_next_rebuild_preset.md`、`tools/fill_next_rebuild.py`）+ §10（8 个 NR 占位，窗后由 fill_next_rebuild 填）；重扫 `files_scanned=80 hits=0` |
| i3164 → i3177 终值预备副本 | **已实测并填值**：i3161 rebase 81 → 并入 i3164 next rebuild 窗 12 件截图/报告/meta（3 轮 95.65/94.73/95.28 S）+ 2 新 docs（`ADDENDUM_i3164_next_rebuild_window.md`、`SHORTWIN_TBD_CHECKLIST.md`），§10.6 的 8 个 NR 槽位由 `fill_next_rebuild.py` 填值，短窗待填原留 `[TBD-SHORTWIN]`；包内 95 文件；重扫 `files_scanned=94 hits=0` |
| i3181 → i3188 终值冻结 | **已落值并 apply**：`[TBD-SHORTWIN]` 6 项由 i3181 短窗实测值填满（pafish 51/7/0、al-khaser 270/234/4、vmpcheck×3 3/3、guest 还原态、CPUID 探针、contention 未做）；`fill_next_rebuild.py` 重填 §10.6 `regress_conclusion` + `gen_manifest.py` 重算 MANIFEST；`sha256sum -c` 94/94 OK、`verify_no_secrets.py` hits=0；95 文件 apply 到 `tasks/11/DELIVERY_FOR_GIT`（supersedes i3137 冻结，备份 `tasks/11/i3188/DELIVERY_FOR_GIT_superseded_i3137_frozen/`） |
| i3215 v3 交付预备（NON-APPLIED） | **已并入确定性素材（未 apply 原件）**：以 i3188 冻结 95 文件为基新增 23 个 V3 文件（`kvm/V3_DECONST_*` ×4、`eval_scripts/V3_evaluator_47e5bf27-range.py` + diff + 旧档 + notes、`eval_scripts/V3_stat_check/` ×12、`docs/V3_*` ×3；另更新 README/主文档 §11/eval_scripts README/gen_manifest/SECURITY/MANIFEST）；V3 确定性素材不含任何秘密；重扫 `files_scanned=117 hits=0`；窗测数值一律 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` |

## 4. 本目录文件

| 文件 | 用途 |
|---|---|
| `verify_no_secrets.py` | 只读秘密扫描器（自排除自身；退出码 0=clean / 2=hit） |
| `secret_scan_result.txt` | 扫描运行结果（含扫描历史/命中处置 + 独立复核 + verdict） |
| `README.md` | 本文件 |

## 5. 不做的事（红线）

- 不拷 `certs/`、不拷 `certs_pass.txt`、不拷任何 pfx/私钥/签名副本；
- 不在任何报告/日志/fact/README 中回显口令或私钥；
- 不原地改 tasks/10 被 pin 的历史证据（会破坏 1408/1409 可复现性）；
- 不 push（push 由操作者执行）。
