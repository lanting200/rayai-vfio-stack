# V3 · evaluator 修订副本 `47e5bf27-range` 说明（NON-APPLIED）

生成：2026-12-31（任务 11 / i3215 v3 交付预备副本，零窗口只读）
依据：i3200（Owner 裁定 O-UL-DECONST 批准的**唯一一处**门限修订，23:20 CST）；i3190 / i3193 仿真。

---

## 1. 身份与文件

| 对象 | 包内文件 | 大小 / 行数 | sha256 |
|---|---|---:|---|
| A 档 evaluator 权威原件 `47e5bf27`（留档） | `eval_scripts/V3_evaluator_47e5bf27_orig_ARCHIVE.py` | 61184 B / 1336 行 | `47e5bf27d8d29d21742188c3e46ace3cf7311cd9af94fcf61e2d1ce34a15383d` |
| **修订副本 `47e5bf27-range`** | `eval_scripts/V3_evaluator_47e5bf27-range.py` | 61202 B / 1336 行 | **`6770c7ca2f3a41148edfd4662fd8bd7faaf3559d7e0938ff0324af47503dca11`** |
| unified diff（orig → range） | `eval_scripts/V3_evaluator_47e5bf27_range.diff` | 13 行 / 1 hunk（−2 +2） | `0c0994db981292637808fb6bd732f17003b4229b95f5c90f4b45e3b6dc396717` |

- 原件权威路径（任务 10，未动）：`/var/lib/rayai/data/tasks/10/i2080/drafts/evaluator_combo_cb4_identity_i2080.py`。
- 行号说明：该断言在权威 47e5bf27（1336 行）中位于 **L858–859**（`@@ -855,8 +855,8 @@`）；
  旧提法「L815」来自 i3005 目录误名副本（实为 `0c6264d3`），文本相同，本文件以 47e5bf27 为准。
- 与 i3200 逐字节一致（`eval_scripts/V3_evaluator_47e5bf27-range.py` = `i3200/evaluator_47e5bf27-range.py`，`cmp` OK）。

## 2. 修订内容（唯一一处；其余门限/期望一字不动）

```diff
--- evaluator_47e5bf27_orig_ARCHIVE.py	2026-12-28 23:44:27.595183328 +0800
+++ evaluator_47e5bf27-range.py	2026-12-30 23:24:18.772638816 +0800
@@ -855,8 +855,8 @@
                   "; ".join((n["fail_lines"] + n["skip_lines"])[:3]))
         tail = n.get("tail") or {}
         if "g_t1" in tail:
-            R.add(sec, "nohv33:tail_g_t1", "PASS" if tail["g_t1"] == 500 else "FAIL",
-                  "500", str(tail["g_t1"]))
+            R.add(sec, "nohv33:tail_g_t1", "PASS" if 1 <= tail["g_t1"] <= 500 else "FAIL",
+                  "1 <= g_t1 <= 500", str(tail["g_t1"]))
             g3 = tail.get("g_t3")
             R.add(sec, "nohv33:tail_g_t3_range", "PASS" if g3 is not None and 1 <= g3 <= 500 else "FAIL",
                   "1 <= g_t3 <= 500", str(g3))
```

- 语义：`nohv33:tail_g_t1` 断言由 `== 500` 改为 `1 <= g_t1 <= 500`（expected 显示串同步），
  下界 1 与上界 500 仍强制（g_t1=0 或 501 仍 FAIL）。
- 其余所有 check / 门限 / expected 未动（1 hunk，−2 +2）。

## 3. 自验与离线判定（i3200 实测记录，引用）

- **apply↔reverse 逐字节自验**（`tasks/11/i3200/03_apply_reverse_selftest_i3200.out`）：
  - 从真实原件复制到 scratch：sha_before = `47e5bf27…` → `patch --dry-run` rc=0 → apply → sha_after = `6770c7ca…`
    （APPLY_BYTE_IDENTICAL_TO_RANGE=yes）→ `-R` → sha 回 `47e5bf27…`（REVERSE_BYTE_IDENTICAL_TO_ORIG=yes）；
    真原件未动（sha 复核 `47e5bf27…`）。
- **双版本离线判定**（`tasks/11/i3200/02_offline_verdict_i3200.txt` / `05_independent_verdict_check_i3200.txt`）：
  - legacy（g_t1=500）：old 与 range 均 PASS，无 check 差异；
  - PlanA（g_t1=500）：old 与 range 均 PASS，无 check 差异；
  - PlanB（g_t1=74）：old → 仅 `nohv33:tail_g_t1` FAIL（派生 `five_tool_verdict` FAIL）；range → PASS，无非 PASS；
  - 负对照 g_t1=0 / g_t1=501：range 下仍 FAIL。

## 4. 窗口使用与 pin 影响

- **PlanB 窗口**（`nohv_deconst=1 nohv_deconst_rdtsc_single=1`，`tail_g_t1` ~74–126）：必须用本 range 副本（`6770c7ca…`）重评；
- **PlanA 回退**（`nohv_deconst_rdtsc_single=0`，`tail_g_t1=500`）：旧 `47e5bf27` 与 range 均可；
- 既有窗口脚本若 pin 旧 `47e5bf27` sha，须在窗口执行包中同步替换为 `6770c7ca…`（本轮 **未** 改动任何执行包/原件）；
  不得在窗口现场再改任何门限或修 evaluator 正文。
- 本副本仅换 evaluator 判读，不改 ul_detect / 模块 / 门限其它项；「旧 47e5bf27 留档」以便审计对比。
