# ADDENDUM · next rebuild 预置副本（i3158；NON-APPLIED；supersedes i3125 待窗后 apply）

生成：2026-12-30（任务 11；i3158 零窗口只读 prep，接 fact 3148 / 3153 / 3155 / 3156 / 3157）
状态：**NON-APPLIED 预置副本** —— 本文件所在副本 `tasks/11/i3158/DELIVERY_FOR_GIT_next_rebuild/`
**未进入** i3125 冻结包 `tasks/11/DELIVERY_FOR_GIT/`（其 53 文件与 `MANIFEST.sha256` `6707b95d…` 原样未动）。
窗口（next kvm rebuild）跑完后，按 §6 的一键 apply 序在副本上补齐占位并重算 MANIFEST，**届时本副本
supersedes i3125 冻结为当前冻结态**；i3117 / i3125 的冻结记录原样保留、不删不改。

## 0. 一句话

在 i3125 冻结包（53 文件 / `MANIFEST.sha256` `6707b95d…`）的**副本**上追加 **next rebuild 增补**：
i3140 整合 patch（candA + CAND-RULE，sha `ebf9308a…`）与 i3152 新模块台账（kvm / kvm-intel，**必须成对替换**）
入包；`docs/11_uldetect_hardening.md` 增补 §10（candA 48-bit 回绕塌缩 / CAND-RULE RDTSCP 迁移 skip 洞 /
xsave-EBX8-debug-threads pin 变更 / GATE2 nice fix 引用）；最终分数与新模块 sha 槽位一律留 `[TBD-FINAL]` 占位；
MANIFEST 重算、秘密扫描 hits=0、gen_manifest 幂等，并产新冻结记录草稿（`tasks/11/i3158/04_FREEZE_RECORD_DRAFT_i3158.txt`）。

## 1. 与 i3125 冻结基线的关系（supersedes 待窗后生效）

| 项 | i3125 冻结包（未动） | i3158 next rebuild 预置副本（本文件所在） |
|---|---|---|
| 位置 | `tasks/11/DELIVERY_FOR_GIT/` | `tasks/11/i3158/DELIVERY_FOR_GIT_next_rebuild/` |
| 文件数 | 53 | 见 `tasks/11/i3158/04_FREEZE_RECORD_DRAFT_i3158.txt` |
| MANIFEST.sha256 | `6707b95d0f9934d1ed4cc6d8d8472ca76f31d53de8f3373c3ac2119e8e171427`（52 行） | 由 `tools/gen_manifest.py` 重算（见冻结记录草稿） |
| 状态 | 冻结（i3125） | **NON-APPLIED / 非冻结**（窗后 apply 才生效） |

- **动手前基线核对**：复制后 `LC_ALL=C sha256sum -c MANIFEST.sha256` → **52/52 OK**，`MANIFEST.sha256` sha 与
  i3125 冻结记录一致的 `6707b95d…`（输出：`tasks/11/i3158/02_preset_copy_baseline_c.out`）→ 基线无漂移。
- 本 ADDENDUM 不改 i3117 / i3125 的任何数字口径（84.29=25P/2W/3E、vanguard 扣分 1.14 等原样沿用）。

## 2. 本次增补台账（副本内）

**新增（6）**

| 文件 | 说明 |
|---|---|
| `kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff` | i3140 整合 single patch（candA + CAND-RULE），132 行，sha `ebf9308a…`（= `tasks/11/i3140/02_combined_next_kvm_rebuild.diff` 逐字节拷贝）；基线=上一版 head 四件 sha |
| `kvm/NEXT_REBUILD_KVM_PATCH_NOTES.md` | next rebuild 增量说明：基线四件 sha（vmx.c `630a0b63…` 等）、hunk 摘要、apply/reverse、dry-run 复验、**GATE2 nice bug 修复引用（i3147 → i3119 patched 02）** |
| `kvm/NEXT_REBUILD_KVM_BUILD_RECORD.txt` | i3152 新模块台账：kvm sv `9687B612…` / ko sha `99300396…` / zst sha `02b6148e…`；kvm-intel sv `00EC020E…` / ko sha `7a0df2fc…` / zst sha `e378665e…`；size、vermagic、**必须成对替换**、kvm-amd 不暂存、回滚点 |
| `docs/ADDENDUM_i3158_next_rebuild_preset.md` | 本文件 |
| `tools/fill_next_rebuild.py` | next rebuild 槽位填入脚本（`--ledger <json>`，默认 dry-run；填 §10 的 8 个 NR 槽位并重算 MANIFEST；**须先于 `tools/fill_final.py` 运行**） |
| （见 §3） | `docs/11_uldetect_hardening.md` §10 为修改，非新增 |

**修改（5）**

| 文件 | 改动摘要 |
|---|---|
| `docs/11_uldetect_hardening.md` | 追加 **§10 next rebuild 预置增补**：candA（PMU 固定计数器 48-bit 回绕塌缩）、CAND-RULE（RDTSCP 迁移 skip 洞）、xsave(level=0xD)/EBX8/debug-threads pin 变更汇总、GATE2 `nice` bug 修复（i3147）、next rebuild 增补条目、§10.6 的 8 个 `[TBD-FINAL]` 槽位（+ 既有 4 个最终组合窗占位不动） |
| `README.md` | 追加 §8「next rebuild 预置（i3158，NON-APPLIED 副本）」：副本位置、增补条目、窗后一键 apply 序、未改冻结包声明 |
| `tools/gen_manifest.py` | 登记 5 个新增文件（3 kvm + 1 docs + 1 tools）+ 更新 README/docs/SECURITY 描述与页眉/来源注；标识本台账为 i3158 预置副本 |
| `SECURITY/README.md` | 扫描规模更新至 i3158 预置副本（见 §5 扫描结果）；命中史加 i3158 行 |
| `SECURITY/secret_scan_result.txt` | 追加 i3158 预置副本重扫段（`files_scanned` / `hits=0` / `EXIT_RC=0`） |
| `MANIFEST.md` / `MANIFEST.sha256` | 由 `tools/gen_manifest.py` 重算（幂等） |

**未改**：`kvm/FINAL_*`、`kvm/INC_*`、`kvm/base_*`、`kvm/KVM_PATCH_NOTES.md`、`kvm/KVM_BUILD_RECORD.txt`、
`qemu/*`、`configs/*`、`screenshots/*`、`eval_scripts/*`、`tools/fill_final.py`、
`docs/ADDENDUM_i3117_name_sha_audit.md`、`docs/name_sha_ledger_i3116.tsv`、`docs/ebx8_reconcile_i3107.md`、
`docs/ADDENDUM_i31xx_ebx8_reconcile.md`、`docs/xsave_reconcile_i3083.md`、`docs/ul_detect_72_item_matrix.md`、
`docs/README_MATERIALS.md`、`SECURITY/verify_no_secrets.py` 等既有原件（sha 与 i3125 冻结基线一致）。

## 3. patch 验证（i3158 独立复验，零窗口只读）

- 基线四件 sha（真实树 `tasks/10/i2688/build/sandbox_v3_F`，**读前读后一致**）：
  `x86.c 48ed4923…`、`pmu.c 3b2b488a…`、`kvm_host.h a55ffbda…`、`vmx.c 630a0b63…`（`vmx.h e6f0f01d…` 未涉及）。
- `patch -p1 --batch --dry-run < kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff` → **DRYRUN_RC=0**
  （4 文件 8 hunk；完整输出 `tasks/11/i3158/03_combined_patch_dryrun_reverify_i3158.out`）。
- 未改树、未编译、未触 live 模块 / live zst / 官方 run.sh `62a7c46f` / 锚点 `1007a416`。

## 4. 占位清单（`[TBD-FINAL]`，不预写数字）

- **既有 4 个**（`docs/11_uldetect_hardening.md`，最终组合窗，`fill_final.py` 消费；全包共 9 个，其余在
  `docs/README_MATERIALS.md` 1 / `screenshots/SCREENSHOTS_README.md` 1 / `README.md` 3）——原样保留。
- **新增 8 个**（`docs/11_uldetect_hardening.md` §10.6，NR 槽位，`tools/fill_next_rebuild.py` 消费）：
  `full72_scores`、`kvm_srcversion`、`kvm_sha256`、`kvm_zst_sha256`、`kvm_intel_srcversion`、
  `kvm_intel_sha256`、`kvm_intel_zst_sha256`、`regress_conclusion`。
- 注：`fill_final.py` 会把该文件内**所有** `[TBD-FINAL]` 统一替换为最终组合窗分数文本，故**必须先**跑
  `fill_next_rebuild.py --apply` 消费 §10.6 槽位（脚本断言 NR 槽位内不残留 TBD），**再**跑 `fill_final.py`。

## 5. 校验输出（详见 `tasks/11/i3158/`）

- `02_preset_copy_baseline_c.out`：副本复制后 `sha256sum -c MANIFEST.sha256` → 52/52 OK（`6707b95d…`）。
- `04_FREEZE_RECORD_DRAFT_i3158.txt`：副本冻结态草稿（文件数 / MANIFEST 行数与 sha / 扫描数 / 幂等）。
- `06_gen_manifest.out`、`07_gen_manifest_idempotent.out`：`tools/gen_manifest.py` 重算 + 连续两次逐字节一致。
- `08_sha256sum_c.out`：`LC_ALL=C sha256sum -c MANIFEST.sha256` 全 OK。
- `09_verify_no_secrets.out`：`SECURITY/verify_no_secrets.py` → `hits=0 EXIT_RC=0`。
- `10_fill_next_rebuild_dryrun.out` / `11_fill_final_dryrun.out`：两个 fill 工具的 dry-run 兼容（不改文件）。
- `12_fill_next_rebuild_selftest.out`：在 scratch 副本上 `fill_next_rebuild --apply` → 8/8 槽位填入、NR 内 TBD 残留 0、幂等。

## 6. 窗后一键 apply 序（在预置副本上执行）

1. next kvm rebuild 窗完成，取回：新模块 readback（`modinfo` srcversion、ko/zst sha256）、full-72 多轮分数、
   五工具/GPU/CPU-Z 回归结论；
2. `python3 tools/fill_next_rebuild.py --ledger <ledger.json> --apply`
   （ledger 含 §4 的 8 个 key；单据先 `--dry-run` 看 PLAN；脚本自动重跑 `gen_manifest.py`）；
3. `python3 tools/fill_final.py --report-json <json> --report-md <md> --png <png> --apply`
   （最终组合窗分数/截图，填既有 9 个占位并重算 MANIFEST）；
4. `python3 tools/gen_manifest.py`（幂等复核）；
5. `LC_ALL=C sha256sum -c MANIFEST.sha256`（全 OK）
   + `python3 SECURITY/verify_no_secrets.py`（`hits=0 rc=0`）；
6. 复核 `grep -rn 'TBD-FINAL' .` 仅命中说明文字/工具模式串；
7. 更新冻结记录（本副本 supersedes i3125 冻结；i3117/i3125 记录保留）；
8. push 由操作者执行（本任务不 push）。

## 7. 红线

- `certs/` 未拷入；pfx / 私钥 / 口令不入包、不回显（仅 sha 前缀指代）；
- 未改 live 模块 / zst / 官方 run.sh `62a7c46f` / 锚点 `1007a416` / evaluator 门限 / 锚点与 baseline；
- 未启窗、未 WinRM、未编译、未复制 1.9G 内核树、未碰 `/root/vfio541-final-backup-20261230` 与 `/root/vfio541-native`；
- 不 push。
