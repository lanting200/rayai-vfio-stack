# ADDENDUM · 名实一致 / sha-数字可追溯审计（i3116 落包 + i3117 冻结复验）

生成：2026-12-30 19:1x CST（任务 11；i3117 接续 i3106（exhausted）落盘）。
依据：fact 3116（i3106 零窗口只读审计结论）、fact 3114（i3109 交付包状态）。
范围：tasks/11 下与交付相关的只读副本/候选件，以及 `DELIVERY_FOR_GIT/` 内的引用与数字。
本文件**不修改任何原件**（i3005 / i3095 / i3047 等目录原件保持原样，保可复现），只做映射与更正落包。

## 0. 结论（一句话）

`DELIVERY_FOR_GIT/` **未含** i3005 的两件名实不符副本（全树 grep 名称 0 命中、全树 sha `0c6264d3` 0 命中），无需移除/替换；
其余候选/只读件 sha 与文档一致；19 份 `ul_report` JSON 重解析与 72×9 矩阵 **0 不一致**；
全部交付数字可追溯，仅两处口径需更正并在包内引用处按本文件处理：
**84.29 的 P/W/E = 25P/2W/3E（含 contention 2.31）**、**vanguard full-72 扣分 = 1.14（score 1.70/2.84）**。

## 1. 名实不符映射（i3005 两件；不原地改名、不覆盖原件）

| i3005 中的文件名 | 实际字节 | 实际 sha256 | 它真正是什么 | 正确来源（正确名/路径） | 正确 sha256 |
|---|---:|---|---|---|---|
| `evaluator_47e5bf27_readonly.py` | 58837 | `0c6264d3a642628bb907fc663330a456c2993afd0c8ea86423ea8d1f5065486f` | orig evaluator（= `tasks/10/i1920/drafts/evaluator_orig_0c6264d3.py`，`GATE_MAX_BASIC_LEAF=0xD`） | 真 `47e5bf27` = `/var/lib/rayai/data/tasks/10/i2080/drafts/evaluator_combo_cb4_identity_i2080.py`（61184 B，`GATE_MAX_BASIC_LEAF=0xB`、`GATE_SMP=8c`、`GATE_NAME=win11-vfio541`） | `47e5bf27d8d29d21742188c3e46ace3cf7311cd9af94fcf61e2d1ce34a15383d` |
| `run.sh.orig.readonly` | 12068 | `88a8ab92128779316587af478d4e4b0651b70ead98b6cc2b595b2df73b868e52` | xsave 候选 run.sh（`+xsave` + `level=13`，= `i3024/run.sh.xsave_cand` = `i3067/run.sh.xsave`） | 官方 `62a7c46f` 权威只读副本 = `tasks/11/i3024/run.sh.orig`（12059 B）；包内 `configs/run.sh.orig_62a7c46f` | `62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d` |

- 说明：`i3005/SHA256SUMS` 自身与实算一致（记录 `0c6264d3` / `88a8ab92`），即目录自洽但**文件名误导**；`i3005/00_ONE_PAGER` 文字写 0xB，所附 evaluator 副本却是 0xD，引用会错。
- 如确需只读引用这两件，按“另名副本”原则：`evaluator_orig_0c6264d3_readonly.py` / `run.sh.xsave_88a8ab92.readonly`（原件不动）。
- 机器可读全量映射表：`docs/name_sha_ledger_i3116.tsv`（含 30+ 条：run.sh 各档、i3101 候选、kvm ko/zst、QEMU 锚点/EBX8、diff、截图等）。
- i3106 原计划的 `00_AUDIT_README/01_NAME_SHA_LEDGER.tsv/02_ADDENDUM/03_TRACE/04_WARNINGS` 因预算耗尽未落盘 → 本文件 + TSV（以及 `tasks/11/i3117/` 工作记录）即其落盘形态（内容出自 fact 3116）。

## 2. 数字更正

### 2.1 R3-only **84.29 = 25P/2W/3E**（含 `r3_multicore_cpuid_contention` 2.31）

来源：`tasks/11/i2977/ul_report_clampfix_r3only_1.json`（30 项，`summary={pass:25, warn:2, exposed:3}`，total 84.29，A）。

| 扣分项 | 状态 | score / max | 扣分 |
|---|---|---|---:|
| `smp_dual_core_counter` | EXPOSED | 0.00 / 6.93 | 6.93 |
| `r3_vanguard_platform_audit` | WARN | 4.85 / 8.09 | 3.24 |
| `r3_cpuid_prefix_edge` | EXPOSED | 0.00 / 2.31 | 2.31 |
| `r3_multicore_cpuid_contention` | EXPOSED | 0.00 / 2.31 | 2.31 |
| `seh_and_antidebug` | WARN | 1.39 / 2.31 | 0.92 |
| **合计** | | | **15.71 → 100 − 15.71 = 84.29** |

- **更正对象**：`tasks/11/i3095/05_README_MATERIALS_INPUT.md` §2 把 84.29 写成「27P/1W/2E；vanguard WARN 3.24、smp EXPOSED 6.93、cpuid_prefix_edge 2.31、seh WARN 0.92」——错在漏了 `r3_multicore_cpuid_contention` EXPOSED 2.31，实为 **25P/2W/3E**。以本表为准（不改 i3095 原件）。
- **区分口径**：`89.84 = 27P/1W/2E` 是 **testsign-off**（`tasks/11/i3021/ul_report_sigcert_admin_1.json`，vanguard PASS 8.09/8.09，ci=0x1）的正确口径，与 84.29 不是同一次运行，**不可互换**；包内凡以 89.84 配对 `27P/1W/2E` 的引用保持正确，不改。

### 2.2 vanguard full-72 **扣分 1.14**（不是 1.70）

- `r3_vanguard_platform_audit` 在 full-72 下 **score 1.70 / max 2.84 → 扣分 1.14**（i3067 五轮 JSON 均为 `1.70/2.84`；`screenshots/MANIFEST.md` 记为 `-1.14`）。
- **更正对象**：`tasks/11/i3047/04_DELIVERY_HANDOFF_3015.md` §1「剩余扣分：vanguard WARN 1.70」→ 应为「**vanguard WARN 扣分 1.14（score 1.70/2.84）**」（1.70 是得分不是扣分）；`smp` EXPOSED 扣分 1.85 不变（不改 i3047 原件）。
- 95.65 顶棚失分 4.35 = smp 1.85 + vanguard 1.14 + xcore_tsc_skew 0.62 + ipi 0.37 + p7 0.37（自洽）。

### 2.3 nohv33 等价口径（避免误读为回归）

- `28P/0F/2S（A+ 档允许 vmx_detected_2）` 与实测 `27P/1F(vmx_detected_2)/2S` 是**同一语义**（该条被记 FAIL 但属 A+ 允许项），非回归。

### 2.4 evaluator 常量引用

- 1408 A 档 gate evaluator `47e5bf27` 的权威源 = `tasks/10/i2080/drafts/evaluator_combo_cb4_identity_i2080.py`（61184 B，`GATE_MAX_BASIC_LEAF=0xB`、`GATE_SMP=8c`）；**勿**引用 i3005 副本 `0c6264d3`（0xD，会与 0xB gate 混淆）。

### 2.5 其它来源 / 口径注记（非错误，备查）

- `configs/run.sh.xsave_candidate.diff`（sha `f6a8fc52`）的字节 = `i3067/run.sh.xsave.diff`，与 `i3024/01_runsh_xsave_level13.diff`（`1ffd001f`）**等价**（两者均 62a7c46f→88a8ab92）；MANIFEST 来源列的 i3024 指候选来源。
- `kvm/component_vmx_clampfix_i2964.diff`（sha `a2d75664`）内容是 **i2970 合并态（final_merged）**，非 i2964 原始 `d9476b7b`（文件名沿用备查）。
- PMU cp0 崩塌族频次：3/13 = 23.1%（off8 + xs5）；含 i3078 4 轮则 4/17 = 23.5%。hpet flaky：off 1/8、xs 1/5。
- `tasks/11/i3100/work/` 的 `final_pristine_to_head.patch`（`c8c2da7b`）等中间件**未入包**；该目录 `work/pristine` 实为 base 态（3eb495da）、`work/baseCheck` 实为 head（630a0b63），`KVM_PATCH_NOTES.md` 指的 `/tmp/kpatch/pristine` 才是真 pristine。

## 3. 复核与证据（fact 3116 / i3117）

- 19 份 `ul_report` JSON 全量重解析：`sum(score)==total`、P/W/E 与 `summary` 全对齐；`docs/ul_detect_72_item_matrix.md` 72×9 与 JSON findings 自动比对 **0 mismatch**（含 84.29 行的 P25/W2/E3）。
- 补丁 apply↔reverse：KVM `FINAL`/`INC`/`base`、QEMU `nohv_cpuid1_ebx_lp8.diff` 均往返一致（`tasks/11/i3106/07_apply_reverse_selftest.out`）。
- 包内 i3117 冻结复验：`tools/gen_manifest.py` 重算 → `sha256sum -c MANIFEST.sha256` **全 OK**；`python3 SECURITY/verify_no_secrets.py` → **hits=0**（明细见 fact 3117 与 `tasks/11/i3117/04_FREEZE_RECORD_i3117.txt`）。

## 4. 包内引用更新（i3117）

| 文件 | 更新 |
|---|---|
| `README.md` | §4 84.29 行补 `(25P/2W/3E)`（并注明含 contention 2.31）；§7 的 i3106「待入」旧标注 → 已入审计小节（指向本文件 + TSV） |
| `docs/README_MATERIALS.md` | 84.29 行补 `(25P/2W/3E)`；89.84 行保留 `27P/1W/2E` 并标注为另一运行；§5 增审计引用 |
| `docs/11_uldetect_hardening.md` | 84.29 出现处补 `(25P/2W/3E)`；§1.2/§6 evaluator 行补 `47e5bf27`=i2080(0xB) 权威源注；§7 增审计引用 |
| `SECURITY/README.md` | §3 i3106「尚未落盘/待入」→ i3116 审计已入（包内无比副本、替换 0 项、扫描刷新） |
| `tools/gen_manifest.py` | 登记本文件 + `docs/name_sha_ledger_i3116.tsv`；页眉审计提示与 secret_scan 描述更新；源注修正 |
| `MANIFEST.md` / `MANIFEST.sha256` | 由 `tools/gen_manifest.py` 重算（冻结版） |

**未改**：`screenshots/ul_report_i3078_shot.{json,md}`、`screenshots/ul_final_20261230_175436.png`（其 sha 被 `screenshots/SHA256SUMS` 与 MANIFEST pin）、`screenshots/SHA256SUMS`、以及 `tasks/11/` 下任何其它目录原件。

## 5. 冻结与告警

- **`DELIVERY_FOR_GIT/` 已冻结**，可经操作者 push（本任务不 push）；最终组合窗占位已由 `tools/fill_final.py` 于 i3137 窗口后补齐（见 `ADDENDUM_i3137_final_freeze.md`；已重算 MANIFEST + 重扫 hits=0）。
- i3005 两件名实不符副本**不得**直接拷入 git；若需只读引用，按 §1 另名。
- 冻结后任何对包内文件的改动都必须重跑 `tools/gen_manifest.py` 与 `SECURITY/verify_no_secrets.py`。
