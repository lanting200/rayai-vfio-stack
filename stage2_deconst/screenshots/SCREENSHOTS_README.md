# screenshots · 方式 A 截图 + MANIFEST

来源：`/var/lib/rayai/data/tasks/11/i3137/screenshots/`（最终组合窗 i3137/i3146，5 轮）、
`/var/lib/rayai/data/tasks/11/i3078/screenshots/`（EBX8 窗单轮）与
`/var/lib/rayai/data/tasks/11/i3164/screenshots/`（next rebuild 窗，新 kvm pair，3 轮）；均为 R6 收窗后的取证副本，
拷贝未改内容。

## 1. 最终组合窗（i3137，A2 run.sh `9db22d7f` + EBX8 QEMU `0cbd02ba`，full-72）

| # | 文件 | 字节 | sha256 | 对应轮次 / label | total / grade |
|---|---|---:|---|---|---:|
| 1 | `ul_final_20261230_200456.png` | 66,117 | `5201989d234107be6c70b47cfe469906d7cc20c39d2aab6d028d9d2f04e6793c` | i3119_combo_1 | 90.53 S |
| 2 | `ul_final_20261230_200507.png` | 65,141 | `f8c6bb1873935863e656aa2aad28afa87c6c56b5927daaba85d7d890a9f74939` | **i3119_combo_2（主填）** | **95.28 S** |
| 3 | `ul_final_20261230_200517.png` | 66,194 | `b4f8c893e488d14ae112bdcd9a12d2af330c95d35f6686718332f8299e2c2150` | i3119_combo_3 | 94.35 S |
| 4 | `ul_final_20261230_200700.png` | 65,223 | `0d2ed393a106f8e6c37974e0833aa23b5516f5d5a9129088ba2fe7bca6c7cfae` | i3119_combo_4 | 94.72 S |
| 5 | `ul_final_20261230_200710.png` | 79,998 | `0781c305628602451e2f35ee9864629ab74bda4d3594332ccd820f51b097220b` | i3119_combo_5 | 95.28 S |

- 5 轮合计：90.53 / **95.28** / 94.35 / 94.72 / **95.28**（全 S）；mean **94.032**、median **94.72**、best **95.28**。
- 每张均配对同轮 `ul_report_i3119_combo_<n>.{json,md}` 与 `ul_final_*.meta.txt`（WayA_CopyFromScreen）。
- 方式 A 截图脚本：`../eval_scripts/01_guest_capture_ul.ps1`（guest 内 Win32 定位 ul_detect 控制台 + CopyFromScreen）。

## 2. EBX8 窗历史截图（i3078）

| 文件 | 说明 |
|---|---|
| `ul_final_20261230_175436.png` | 方式 A，1280×800，528,962 B，sha256 `e1a7e928855936107536424d8492b312a361a185d8848a67da068b9e8a2cf1fa`；对应轮 **91.20 S**（P61/W5/E6），i3078 EBX8 窗 |
| `ul_final_20261230_175436.meta.txt` | 截图元数据 |
| `ul_report_i3078_shot.json` / `.md` | 同轮 ul_detect 报告（total 91.2，S） |

## 3. next rebuild 窗截图（i3164，新 kvm pair `9687B612`/`00EC020E` + A2 `9db22d7f` + EBX8 `0cbd02ba`，full-72）

| # | 文件 | 字节 | sha256 | 对应轮次 / label | total / grade |
|---|---|---:|---|---|---:|
| 1 | `ul_final_20261230_211141.png` | 63,069 | `05753d64f4f722d1c6f6b0641824222b005e6e29373619df41468c9db0f35d90` | i3164_combo_1 | **95.65 S**（顶棚） |
| 2 | `ul_final_20261230_211152.png` | 65,116 | `95a61d6cb6d1c45bc6ca7fb1bcf306f97cd88b8b1be9ceaa52a141508d001c9a` | i3164_combo_2 | 94.73 S |
| 3 | `ul_final_20261230_211202.png` | 65,107 | `a1ee4027ebd7742b04724d84d4089b8f89ff4ec8ef63194e0602d8d7be98cc68` | i3164_combo_3 | 95.28 S |

- 3 轮合计：95.65 / 94.73 / 95.28（全 S）；mean **95.22**、median **95.28**、min **94.73**、max **95.65**。
- 每张均配对同轮 `ul_report_i3164_combo_<n>.{json,md}` 与 `ul_final_20261230_2111*.meta.txt`（WayA_CopyFromScreen）。
- 窗 21:06:08–21:23:59 CST，窗后已 reverse 回旧对（`95F9EB6F`/`6584426815`）；对账见
  `../docs/ADDENDUM_i3164_next_rebuild_window.md`。

## 4. 汇总文件

- `MANIFEST.md`：截图总表 + ≥8 项扣分/差异 + 报告配对（由 `i3085/90_manifest.py` 生成）。
- `SHA256SUMS`：本目录全部文件的相对路径 sha256（`sha256sum -c SHA256SUMS` 可自验）。
- 截图为 guest 桌面画面（可能含主机名/用户名），不含口令/私钥/pfx。
