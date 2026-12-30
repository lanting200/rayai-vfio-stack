# ADDENDUM · i3137 最终组合窗 fill_final 冻结（2026-12-30 20:5x CST）

> 说明：本文件是对 `DELIVERY_FOR_GIT/` 在 i3125 冻结之后的**最终组合窗补齐**记录；
> supersedes i3125 冻结为当前冻结态（i3117/i3125 记录原样保留）。

## 1. 源窗与最终口径（i3137 / i3146）

- 配置：**A2 run.sh**（+xsave + level=13 + host pinning；sha256 `9db22d7fafa5d7e633914670baf60fcdfc8d4f2a51be947b3d0cf60082d349e0`）
  + **EBX8 私有 QEMU**（sha256 `0cbd02babb83cc4674e6adcfe27fd0c16d24a3da15eba8d5bf3031f2ed950c0c`）
  + kvm-intel srcversion `65844268154C8CDC0768CF5`（zst `f7ea9fac…`）
  + guest testsigning=Yes、全量 72 项主口径。
- 5 轮 full-72 结果（方式 A 截图 5/5）：

| 轮 | label | total | grade | P/W/E | 截图 |
|---|---|---:|---|---|---|
| 1 | `i3119_combo_1` | 90.53 | S | 64/3/5 | `ul_final_20261230_200456.png` |
| 2 | `i3119_combo_2` | **95.28** | S | 66/4/2 | `ul_final_20261230_200507.png`（**主填**） |
| 3 | `i3119_combo_3` | 94.35 | S | 65/4/3 | `ul_final_20261230_200517.png` |
| 4 | `i3119_combo_4` | 94.72 | S | 66/3/3 | `ul_final_20261230_200700.png` |
| 5 | `i3119_combo_5` | **95.28** | S | 66/4/2 | `ul_final_20261230_200710.png` |

- 汇总：**mean 94.032、median 94.72、best 95.28**（全 S）。
- 候选A（i3000/3030）已于 fact 3112 被否，**最终组合窗不含候选A**；正文旧措辞已更正为
  “A2 run.sh（+xsave + level=13 + pin）+ EBX8 QEMU”。

## 2. 本次改动（fill_final 主填 combo_2 + 人工补齐）

1. `tools/fill_final.py --apply`（label=`i3119_combo_2`，ts=`20261230_200507`）：
   - 拷贝主填轮截图/报告/meta 到 `screenshots/`；
   - 填实 `README.md`、`docs/11_uldetect_hardening.md` 正文占位（并追加 §9 补录块）；
   - 重算 `screenshots/SHA256SUMS` 与整包 `MANIFEST.md` / `MANIFEST.sha256`。
2. 5 轮截图/报告/meta 全部入 `screenshots/`；`i3085/90_manifest.py` 重建
   `screenshots/MANIFEST.md`（screenshots=6 paired=6 unpaired=0）。
3. 新增 `configs/run.sh.candA2_combo_9db22d7f` 与 `configs/run.sh.candA2_combo.diff`；`configs/CONFIGS.md` 增补 A2 行。
4. `docs/11_uldetect_hardening.md`、`docs/README_MATERIALS.md`、`README.md` 更新：5 轮分数/均值/中位/最好、
   “A2 run.sh + EBX8 QEMU”措辞、候选A 否决（fact 3112）、收尾状态与截图清单。
5. 历史 ADDENDUM 中关于“待填占位”的叙述改为已由 i3137 补齐；正文占位标记清零
   （仅余 `tools/fill_final.py` 工具模式串与 README 的 grep 说明文字）。
6. 新增本 ADDENDUM；`SECURITY/README.md` 与 `SECURITY/secret_scan_result.txt` 刷新：`files_scanned=75 hits=0 EXIT_RC=0`。

## 3. 冻结复验

- `sha256sum -c MANIFEST.sha256`：全 OK（见 4）。
- `python3 SECURITY/verify_no_secrets.py`：`self_excluded=1 files_scanned=75 hits=0 rc=0`。
- `certs/` 不在包内；pfx/私钥/口令未入包。

## 4. 冻结 hash

- `files_in_manifest=74`（另有 `MANIFEST.md` 计入 `MANIFEST.sha256`，共 75 行；包内共 76 文件含 `MANIFEST.sha256` 自身）；
  `MANIFEST.md` sha256 与 `MANIFEST.sha256` sha256 以最终 `MANIFEST.sha256` / `sha256sum -c MANIFEST.sha256` 为准。
- 本次冻结复验：`sha256sum -c MANIFEST.sha256` → 75/75 OK，rc=0；`verify_no_secrets.py` → `files_scanned=75 hits=0 rc=0`。
