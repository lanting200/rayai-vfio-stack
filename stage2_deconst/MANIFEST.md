# DELIVERY_FOR_GIT · MANIFEST（逐文件台账 + A–G 分类）

生成：2026-12-30（任务 11 / i3100 骨架 + i3109 收尾补齐 + i3117 审计落包/冻结复验 + i3125 EBX8 对账落包/重冻结 + i3137 最终组合窗 fill_final 冻结 + i3161 rebase 并入 i3158 next rebuild 增补 + i3164 next rebuild 实测窗（新 kvm pair，3 轮 95.65/94.73/95.28）+ i3177 终值预备副本 + i3181 短窗补齐（六项 `[TBD-SHORTWIN]` 落值）+ i3188 终值冻结（apply 到 DELIVERY_FOR_GIT，supersedes i3137）+ i3215 去常数化 v3 交付预备副本（NON-APPLIED，窗测槽位已填 槽位）；工具 `tools/gen_manifest.py`，可重复运行幂等）。
验证：`cd DELIVERY_FOR_GIT && sha256sum -c MANIFEST.sha256`（LC_ALL=C 相对路径；覆盖除 `MANIFEST.sha256` 自身外的全部文件，含本文件）。
红线：`certs/` 不在包内；口令/私钥/pfx 不入包；本台账只列 sha256，不含任何秘密。
审计提示：i3106/fact 3116「名实不符/sha 可追溯」审计**已落盘**（i3117）→ 见 `docs/ADDENDUM_i3117_name_sha_audit.md` + `docs/name_sha_ledger_i3116.tsv`；EBX8 四轮对账已落盘（i3125）→ 见 `docs/ebx8_reconcile_i3107.md` + `docs/ADDENDUM_i31xx_ebx8_reconcile.md`（supersedes i3117 冻结为当前冻结态，i3117 记录保留）；本台账为 **i3215 v3 交付预备副本**版（i3188 终值冻结 95 文件 + i3215 新增 23 个 V3 文件 = 118 文件；窗测槽位已填 槽位未预填，窗后填值须重算本台账），包内任何改动后须重跑本工具并按 SECURITY/README.md §2.2 重扫。

## 1. A–G 分类台账
| 类别 | 说明 | 文件数 | 字节合计 |
|---|---|---:|---:|
| A | KVM 补丁最终版（相对 pristine 单一 patch / 增量 patch / 组件 diff / notes） | 13 | 144520 |
| B | QEMU 补丁（EBX=8）+ BUILD_RECORD | 4 | 7383 |
| C | configs（run.sh 各档 / 候选 diff / modprobe 参数 / 两档说明） | 10 | 67295 |
| D | docs（ul_detect 优化记录 / 72 项矩阵 / xsave 对账 / EBX8 对账 / README 素材 / i3116 名实审计与映射 / i3125 EBX8 落包 ADDENDUM） | 16 | 194583 |
| E | screenshots（方式 A 截图 + 配对报告 + MANIFEST/SHA256SUMS） | 39 | 1567411 |
| F | eval 侧新增脚本（截图/取回/xsave apply-verify-restore/EBX8 构建与起窗/探针）+ 本包工具 | 31 | 351198 |
| G | SECURITY（秘密卫生说明 + 扫描器 + 扫描结果；口令/证书/私钥不入库） | 3 | 20508 |
| TOP | 包顶层（README / MANIFEST） | 1 | 27026 |

## 2. 逐文件台账（文件名 / 字节 / sha256 / 用途 / 来源 / 类别）

| 文件 | 字节 | sha256 | 用途 | 来源 | 类 |
|---|---:|---|---|---|---|
| `README.md` | 27026 | `8b83c1c81d7ff3ee20975c9885266a87d80be6da30cf131aae5aa65f6deda29e` | 交付包总览：A–G 素材清单、sha 台账、最终组合窗（fill_final 已填）、EBX8 对账 (§4.1)、审计落包 (§7)、next rebuild 增补 (§8)、i3164 实测窗 / i3181 短窗补齐 / i3188 终值冻结 (§9)、i3215 去常数化 v3 交付预备 (§10) | i3109/i3117/i3125/i3137/i3161/i3177/i3188/i3215 | TOP |
| `SECURITY/README.md` | 11154 | `3af4728b20c9019125560180bd3fe981d6178593e598853acf88c73fadaf2c53` | 秘密卫生说明（扫描结论 + 命中处置 + i3087 脱敏治理结论 + i3116/i3117 审计落包 + i3125 EBX8 对账落包/重冻结 + i3137 最终冻结 + i3158/i3161 next rebuild 预置重扫 + i3177 终值预备重扫 + i3188 终值冻结重扫 + i3215 v3 预备副本重扫） | i3109/i3117/i3125/i3137/i3161/i3177/i3188/i3215 | G |
| `SECURITY/secret_scan_result.txt` | 6642 | `9c7c59f218bdb035edae73d9bb9f84a46d2352b76ed592cbccab4522e113f6f7` | 扫描结果：i3137 最终冻结 files_scanned=75 hits=0 + i3158 预置/i3161 rebase/i3177 终值预备/i3188 终值冻结重扫段（files_scanned=94 hits=0）+ i3215 v3 预备副本重扫段 + 命中处置史 + 独立复核 | i3109/i3117/i3125/i3137/i3161/i3177/i3188/i3215 | G |
| `SECURITY/verify_no_secrets.py` | 2712 | `42658be964d7fe81b0ae30efdccf63bf91443b9ac8fc91b3eed45c56f7d30bbc` | 只读秘密扫描器（运行期读 certs_pass.txt，不回显；自排除自身） | i3100/i3109 | G |
| `configs/99-kvm-nohv-locky.conf` | 209 | `d3f833bd4c5ee698e387ded6a44c970e600af0662aa577ae1b4efb1aa73f5bff` | modprobe 参数：nohv_locky_B=3000 SLOPE=200 MIN=2300 FLOOR=5000 | i3100 | C |
| `configs/CONFIGS.md` | 4914 | `8340c7347941bd5009946d5d043886cd857e2b7d61c9ac4030912325817d37a3` | configs 说明：run.sh 版本台账 / xsave diff / 8c-36c 两档 / 模块参数 / 脚本（含 next rebuild 新 pair 说明） | i3100/i3177 | C |
| `configs/host_pin_vcpu0_7_i3014.sh` | 3695 | `68bb5c4ddb105f804de29a3d5eabed547db9603d99cd5d44974bbedc282b271d` | i3014 host pinning helper（NON-APPLIED；pin CPU0..7 的 CPU N/KVM 线程到 host 0..7 + renice） | i3014 | C |
| `configs/run.sh.8c_acceptance_05912e22` | 12057 | `05912e22c8139fd738db2abab6320b11d7686cc91cdd48b10289df8fe1f293d2` | 8c 验收档 run.sh（-smp 8,cores=4,threads=2；sha 05912e22…） | i3002/i3100 | C |
| `configs/run.sh.candA2_combo.diff` | 4626 | `4eb8e2365161918ec5a0f380c0f3126c79abf970dfe5351a6b530d2dfcaf8b7c` | A2 run.sh 2-hunk diff（62a7c46f → 9db22d7f；xsave + level=13 + pin） | i3119/i3137 | C |
| `configs/run.sh.candA2_combo_9db22d7f` | 14373 | `9db22d7fafa5d7e633914670baf60fcdfc8d4f2a51be947b3d0cf60082d349e0` | 最终组合 A2 run.sh（+xsave + level=13 + pin；sha 9db22d7f…；i3137 组合窗 5 轮 90.53/95.28/94.35/94.72/95.28） | i3119/i3137 | C |
| `configs/run.sh.orig_62a7c46f` | 12059 | `62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d` | 官方 A+ 36c 日用/复现 run.sh（sha 62a7c46f…，现行 baseline） | i3100 | C |
| `configs/run.sh.pin_candidate_3014.diff` | 1147 | `498ae7b84d411b434d153eccd478e06fbdab47fe1e8bfc84198d7b2e09170d26` | i3014 host pinning 候选 1-hunk diff（NON-APPLIED；81dc…/3c3c6145…） | i3014 | C |
| `configs/run.sh.xsave_candidate.diff` | 2147 | `f6a8fc52eac3b8fa5bc8dc23d9a19967fb25e3dfd32fa458a4c61560744f1be7` | xsave 候选 2-hunk diff（62a7c46f → 88a8ab92；包内字节 = i3067/run.sh.xsave.diff，与 i3024/01 等价） | i3067/i3024 | C |
| `configs/run.sh.xsave_candidate_88a8ab92` | 12068 | `88a8ab92128779316587af478d4e4b0651b70ead98b6cc2b595b2df73b868e52` | xsave 增强档候选 run.sh（+xsave + level=13，sha 88a8ab92…；i3067 五轮全 S） | i3067/i3100 | C |
| `docs/11_uldetect_hardening.md` | 46525 | `378d693175eccfdd858cc7d19fb29c04a0b1b3dc55c531eb1a294fcb1d4c5f5c` | 主文档：ul_detect 63.59→95.65 记录、逐项诊断、候选采纳/证伪、验收口径、回滚（含最终组合窗 §9 与 i3164 next rebuild 行）；§5.3 残余项与已知 flake 口径（i3176 tlb/rsb gate flake、i3181 pafish 51/7 偏离、复现口径）；§10 增补（candA / CAND-RULE / xsave-EBX8-pin / GATE2 fix；§10.6 8 个 NR 槽位已填 i3164 值 + i3188 重填 regress_conclusion；§10.7 短窗槽位已由 i3181/i3188 填值；§10.8 new kvm pair 台账）；§11 i3215 去常数化 v3 指针（窗测槽位已填） | i3100（草稿）/i3137/i3161/i3177/i3188/i3215 | D |
| `docs/ADDENDUM_i3117_name_sha_audit.md` | 8512 | `9e2957ec9a70ec61a36832c37bbfef52f73a2de2ec096b8e0d2a1b846f278d78` | i3116/i3117 名实一致 / sha-数字可追溯审计落包：i3005 映射、84.29=25P/2W/3E、vanguard 扣分 1.14、nohv33 等价口径、对 i3095/05 与 i3047 handoff 的更正 | i3116/i3117 | D |
| `docs/ADDENDUM_i3137_final_freeze.md` | 3364 | `c9291da39d074354e3e3b2ab84bf9dea6bdea4857e20b2ec79503f877f09e779` | i3137 最终组合窗 fill_final 冻结记录：A2 run.sh 9db22d7f + EBX8 QEMU 0cbd02ba，5 轮 90.53/95.28/94.35/94.72/95.28（mean 94.032，median 94.72，best 95.28）；本次改动与重扫 | i3137 | D |
| `docs/ADDENDUM_i3158_next_rebuild_preset.md` | 8853 | `4b3bb57747fda3bc0fb9918c75a6b79610dc91be60c609103d100b02cfaccfed` | i3158 next rebuild 预置副本说明（NON-APPLIED）：与 i3125 冻结基线关系（supersedes 待窗后 apply）、增补台账、占位清单、窗后一键 apply 序；i3161 已对账并入本包 | i3158/i3161 | D |
| `docs/ADDENDUM_i3164_next_rebuild_window.md` | 15293 | `2deded4cf47e9f3b2d669da2f76c8de13568a062c070b65305cce23ca7220e6c` | i3164 next rebuild 实测窗与 i3177 终值预备副本 ADDENDUM：3 轮 95.65/94.73/95.28 全 S、12 件截图 sha、五工具/GPU/CPU-Z、§10.6 填值台账、短窗补测终值（i3181）与 i3188 终值冻结（§8）、冻结复验 | i3177/i3188 | D |
| `docs/ADDENDUM_i31xx_ebx8_reconcile.md` | 8389 | `663c5b361f7d68dd16354261a231e48f627ba1bdae532973b76e290013facefd` | i3125 EBX8 对账落包说明：与 i3117 冻结记录的关系（supersedes 为当前冻结态，保留旧记录）、本次改动台账与重算后 MANIFEST sha | i3125 | D |
| `docs/README_MATERIALS.md` | 14342 | `a921d154c97d526700db1655203e7cab2b655647ee01425c8553e6e1c05b48ee` | GitHub README 素材汇总（分数时间线/残余项与 flake 口径/sha 台账/截图路径/关键结论；含 EBX8 对账摘要 §7、i3164 next rebuild 行、i3181 短窗补齐与 i3188 终值冻结注记） | i3100/i3095/i3125/i3137/i3177/i3188 | D |
| `docs/SHORTWIN_TBD_CHECKLIST.md` | 4373 | `c80e94b551b27abf360b50127f3935c6e74690e523de54ff93c6c755f23cf4e3` | 短窗 `[TBD-SHORTWIN]` 清单已填（i3181 短窗终值：pafish 51/7/0、al-khaser 270/234/4、vmpcheck×3 3/3、guest 还原态、CPUID 探针 0xB sub1 EBX=0x24、contention 未做）与一键 apply 序（i3188 已执行） | i3177/i3188 | D |
| `docs/V3_ADDENDUM_i3215_delivery_v3_prep.md` | 9371 | `bc71e81e5320a6a83aded834b1259c336443ba1036fa8918c52c01d10e874502` | i3215 去常数化 v3 交付预备副本 ADDENDUM：以 i3188 95 文件为基并入 V3 确定性素材（合流 patch / evaluator range / pair 台账 / 参数 CORRIGENDUM / 统计自检 / 对照基线）；窗测槽位已填 策略；窗后收官 | i3215 | D |
| `docs/V3_APPENDIX_NOTE.md` | 4954 | `801be1c72787b9a4ead9369e1030575872505635c77ed5ea909b3a6165365191` | 最终组合窗补录文件（fill_final.py 自动登记） | final combo window (fill_final) | D |
| `docs/V3_COMPARISON_BASELINE_i3137_i3164.md` | 10281 | `72df8daa7ec8eafbf4f134e49c6d41c085ccb594050ba2d0faa992f282b141cc` | V3 对照基线口径：i3137 5 轮（mean 94.032 / 并集 8）与 i3164 3 轮（mean 95.220 / 并集 6）逐项；candA/CAND-RULE 修复项；deconst 预期影响（仿真标仿真）；V3 验收期望 窗测槽位已填 | i3215 | D |
| `docs/V3_WINDOW_TBD_CHECKLIST.md` | 10462 | `fd8c336934e98ca3db9aaaf15458bd7e211e07e33dde5cc04a9d5682712c0af4` | V3 窗测 窗测槽位已填 槽位表 W1–W17（3 轮 full-72 分数/非 PASS 并集/Locky ratio/统计自检输出/方式 A 截图 sha/参数模块读回/五工具/收窗复核）与判据、唯一取值来源、窗后填值步骤；严禁预写 | i3215 | D |
| `docs/ebx8_reconcile_i3107.md` | 17383 | `beb1701f2ba44f097e7ad48b49f55f67bc4a781c92a57c2c89181e34c457fe88` | i3078 EBX8 四轮逐项对账（87.37/92.50/91.58/91.20、顶棚 92.50、失分构成、非PASS并集12==off8、Fisher全p≥0.128、raw_leak亚形态与P2候选、F1 B1–B7 判据/容差/回滚序） | i3107/i3125 | D |
| `docs/name_sha_ledger_i3116.tsv` | 9684 | `9eb5023adcf9b8abe43d3bceb2704c9ef9d9660be6ef68f9825cba1c865dcbf7` | 文件名→实际 sha256→正确来源/正确 sha 的全量映射表（i3005 两件名实不符 + run.sh 各档 + i3101 候选 + kvm/qemu/截图复核） | i3116/i3117 | D |
| `docs/ul_detect_72_item_matrix.md` | 6017 | `7b747886ad1fcc0f00ec562fabef8b33b87544ae836a6a9e575124038f847d0d` | 72 项 × 9 轮逐项矩阵（基线→clampfix→xsave→EBX8） | i3100 | D |
| `docs/xsave_reconcile_i3083.md` | 16780 | `61344357811a080c24feb19f1c99015dcf692943db2a7378df763165aef6f893` | i3067 XSAVE 五轮逐项对账（95.65 顶棚失分构成、flaky 分析） | i3083 | D |
| `eval_scripts/01_guest_capture_ul.ps1` | 14809 | `2f0da69971ad278ea40dd3c95c80fecca59f7bdcf306175ae40570a78c4220eb` | 方式 A 截图脚本（guest CopyFromScreen；-Attach/-Launch） | i3085 | F |
| `eval_scripts/02_host_qmp_screendump.sh` | 8775 | `672811df4b379c8c6901f0cc62cc8760c70e366441951c46ff8f6238f4073427` | 方式 B 兜底：QMP screendump（只读） | i3085 | F |
| `eval_scripts/03_pickup_and_manifest.sh` | 4631 | `53f4388af0ee05054e701ca335583f20c303938c0298661714f2b157530e33a4` | 取回截图 + 生成 screenshots MANIFEST/SHA256SUMS | i3085 | F |
| `eval_scripts/README.md` | 4385 | `9d22bfe2b57d32c7984ab97ad4336856b7456ade50fb4dfd7f9b7874585c226a` | eval_scripts 说明表（工具→原路径→用途；不含秘密；含 V3 evaluator range / stat_check 条目） | i3100/i3215 | F |
| `eval_scripts/V3_EVALUATOR_RANGE_NOTES.md` | 4123 | `8bde8f752ed8ea7ba3be80ae60c1362c6c80f66a2bba53c13a2aeab0c157074c` | V3 evaluator range 说明：身份/diff/apply-reverse 自验/双版本离线判定/pin 影响（L858–859 与旧“L815”说明） | i3215 | F |
| `eval_scripts/V3_evaluator_47e5bf27-range.py` | 61202 | `6770c7ca2f3a41148edfd4662fd8bd7faaf3559d7e0938ff0324af47503dca11` | V3 evaluator 修订副本 47e5bf27-range（sha 6770c7ca…）：仅 nohv33:tail_g_t1 == 500 → 1<=g_t1<=500（1 hunk）；PlanB 窗必须用它重评 | i3200/i3215 | F |
| `eval_scripts/V3_evaluator_47e5bf27_orig_ARCHIVE.py` | 61184 | `47e5bf27d8d29d21742188c3e46ace3cf7311cd9af94fcf61e2d1ce34a15383d` | 旧 evaluator 47e5bf27 原件留档（61184 B / 1336 行，未动；PlanA / 对照用） | i3200/i3215 | F |
| `eval_scripts/V3_evaluator_47e5bf27_range.diff` | 770 | `0c0994db981292637808fb6bd732f17003b4229b95f5c90f4b45e3b6dc396717` | V3 evaluator 1-hunk diff（orig 47e5bf27 → range 6770c7ca，−2 +2，sha 0c0994db…） | i3200/i3215 | F |
| `eval_scripts/V3_stat_check/03_sim_deconst_i3193.py` | 22029 | `c748b6c04f5b2fb18c4ac3802d69a4e9b1385b00c97be083dd36be3fe8f7b557` | i3193 参数域仿真（legacy/planA/planB）；仿真非窗测 | i3193/i3215 | F |
| `eval_scripts/V3_stat_check/03_sim_output_i3193.json` | 15578 | `6a58311c6c4b9d0596146b25a9184838a611eee83f893eac12dfd8eece16123d` | i3193 参数域仿真输出 JSON（SUMMARY PASS=54 FAIL=0） | i3193/i3215 | F |
| `eval_scripts/V3_stat_check/03_sim_output_i3193.txt` | 6302 | `e16e42ecc77de2d32491abf1cfa87f4e93fc820c7e0147403cb539b0a2468435` | i3193 参数域仿真输出文本 | i3193/i3215 | F |
| `eval_scripts/V3_stat_check/04_stat_check_i3193.py` | 11637 | `3b8ff40597585c1856cff28e57f202eb0af308bcf2f693cadb74479c3a94f75e` | i3193 严格统计学自检脚本（std>0/唯一值/直方图/自相关/p95-p50/leaf 一致性） | i3193/i3215 | F |
| `eval_scripts/V3_stat_check/04_stat_check_output_i3193.json` | 8826 | `e58eaf1cac64b8e53939b4bf746bba4ece9372af3909fb407210cc97828f6b38` | i3193 严格统计自检输出 JSON（--mode both：PASS=54 FAIL=0 WARN=1） | i3193/i3215 | F |
| `eval_scripts/V3_stat_check/04_stat_check_output_i3193.txt` | 5583 | `44b33d1030c87350e407625f0d012404f22b439efd4636cc0fd48729f2fb0cdc` | i3193 严格统计自检输出文本 | i3193/i3215 | F |
| `eval_scripts/V3_stat_check/04_stat_check_strict_planA_i3193.json` | 7733 | `0fcf63ec8bcadb947da3bc0d6a3b4f01d462ae2ea1ccb5cec2851f33e25fa616` | i3193 严格统计自检 --mode planA --strict JSON（PASS=39 FAIL=1：有意保留 500 常数） | i3193/i3215 | F |
| `eval_scripts/V3_stat_check/04_stat_check_strict_planA_i3193.txt` | 4225 | `9e44de2b33c89e66ceb6137234e6b36774dafaaaf2a6ce6a15dd7cdbe0081c15` | i3193 严格统计自检 planA strict 文本 | i3193/i3215 | F |
| `eval_scripts/V3_stat_check/04_stat_check_strict_planB_i3193.json` | 7760 | `80b7a45d1cf7d500e4b6efbcbdf8af1630def6c34184aa11de5983cb37c07414` | i3193 严格统计自检 --mode planB --strict JSON（PASS=46 FAIL=0 WARN=0） | i3193/i3215 | F |
| `eval_scripts/V3_stat_check/04_stat_check_strict_planB_i3193.txt` | 4683 | `502d94a031adda17c26f70e30bcfb3c01c8d56ec8ffc4b32b8e8fb53c52521a7` | i3193 严格统计自检 planB strict 文本 | i3193/i3215 | F |
| `eval_scripts/V3_stat_check/README.md` | 3695 | `ecec51b4241e3eec999c914195a5d73299cb26896792d6266b6be77047b42aa8` | V3 统计学自检/仿真说明：脚本、输出、复跑命令、SUMMARY（仿真非窗测） | i3215 | F |
| `eval_scripts/V3_stat_check/_deconst_core_i3193.py` | 7372 | `bec010e3a8f7aff751939bcc64c9a37c99e5fc6373299dc90a4ef1382dc72957` | i3193 去常数化核心模型（splitmix64 / rng_delta / leaf_offset / Timeline / DeconstClamp） | i3193/i3215 | F |
| `eval_scripts/ebx8_01_build_private_qemu_ebx8.sh` | 10560 | `7d8bdd0628cfc1f7d2fb11fc2f2e8dd79f9834578e2186ccda63ab697f237887` | root：EBX8 私有 QEMU 构建（无窗 guard；不覆盖锚点） | i3068 | F |
| `eval_scripts/ebx8_02_revert_build_ebx8.sh` | 7373 | `790a5c2642ea305f27c44ae836ee239b2fa42e7a410101453bc9719e1b4e45cf` | root：还原 cpu.c / 重编回锚点 | i3068 | F |
| `eval_scripts/ebx8_03_open_window_root_fixed.sh` | 9675 | `441accaed13b34fa4b1f152dd27c1a86460c06c8116b9179a6276ab946252fdc` | root：export QEMU_BIN* 后调官方 run.sh + 校验 exe sha（ENV_HITS bug 修正版） | i3078/i3095 | F |
| `eval_scripts/ebx8_04_verify_state.sh` | 5061 | `5a7ecfbff4f3c2a2ca7b72d8a18393ead84494afb5e1565f251d6616432a0d67` | 只读快照/校验（GUARD、进程、sha、双锁、vfio） | i3068 | F |
| `eval_scripts/ebx8_07_cpuid_probe.ps1` | 3296 | `7949195d75e06d79aefcde3cfd7dad7e6cfb3dd576302b74b58b8290a0e69c6a` | guest cpuid_probe（leaf1 EBX bits23:16=0x08 等） | i3068 | F |
| `eval_scripts/xsave_02_apply_runsh_xsave_root.sh` | 2116 | `0965e32a92c8f11653bb3fa6b442467d860e2d3b74709add7dd9d1e7b9c248db` | root：run.sh 62a7c46f → 88a8ab92 apply（窗在跑则拒绝） | i3024 | F |
| `eval_scripts/xsave_03_verify_runsh_state.sh` | 1477 | `c0ffb18da0d5718e24af7ba8eb6764286ea279257d95e07feb921cce926b8e07` | 只读校验 run.sh sha / token / 窗状态 | i3024 | F |
| `eval_scripts/xsave_04_restore_official_runsh_root.sh` | 1561 | `2fbc725d36ea4a749a8ef9ba5f39be20dfd2ba9048e18547f2ed67c5270da4ad` | root：还原 run.sh 回 62a7c46f | i3024 | F |
| `kvm/FINAL_kvm-7.0.0-48-nohv-dvfio_head.patch` | 35378 | `e5d828d2f5c5b13c3ad695a841c43302a96664e766f1a2c58f47ddcf9a655016` | 主交付 KVM 补丁：相对 pristine linux-7.0.0 单一 patch（980 行，含 nohv 集 + RDTSCP clamp + i2964 clampfix） | i3100 | A |
| `kvm/INC_from_nohv-dvfio_to_head.patch` | 11619 | `6a371e8fae3d48303b5b9cee7c6fe57551dcb03f80e7b5aad504040513dee4ad` | 增量 KVM 补丁：基线 nohv-dvfio → head（298 行，含 nested.c / x86.h / clampfix） | i3100 | A |
| `kvm/KVM_BUILD_RECORD.txt` | 833 | `83c39547c5389825c4f95d4aad1f3116c03bda813d6d4e12d7601aa9326650b3` | KVM 构建记录（kvm/kvm-intel ko sha、srcversion 65844268154C8CDC0768CF5） | i3100 | A |
| `kvm/KVM_PATCH_NOTES.md` | 9123 | `c95966e2a7e270c064a023ce8390a90a104ee84fc18a427bb5f082c4b257fe11` | KVM 补丁说明：来源树/文件 sha/内容清单/dry-run 验证；§4 next rebuild 应用态实测（i3164 新 kvm pair sv 9687B612/00EC020E、patch ebf9308a、已 reverse） | i3100/i3177 | A |
| `kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff` | 4289 | `ebf9308a4fd1152530b3ef0a1ec0a6b519556a9c7959f1575f59d9ebc080fa35` | next rebuild 整合补丁（NON-APPLIED 预置）：candA + CAND-RULE 单一 patch，132 行，sha ebf9308a…，基线=上一版 head 四件（vmx.c 630a0b63 等）；真实树 dry-run rc=0 | i3140/i3158 | A |
| `kvm/NEXT_REBUILD_KVM_BUILD_RECORD.txt` | 4043 | `6063e285499efd3c128029712d70af003b582eeb000699de2bc59761f3375d59` | next rebuild 新模块台账（i3152 编译暂存）：kvm sv 9687B612… / kvm-intel sv 00EC020E… + ko/zst sha + size；必须成对替换；kvm-amd 不暂存；i3164 实测并已回滚到现役 pair | i3152/i3158/i3177 | A |
| `kvm/NEXT_REBUILD_KVM_PATCH_NOTES.md` | 8396 | `bb25d5bbc738d0c32bdee0ba8780146a18dda328d2bfcbb821486ac6ae3fff60` | next rebuild 增量说明：基线四件 sha / hunk 摘要 / apply-reverse / dry-run 复验 / GATE2 nice bug 修复引用（i3147 patched 02）；§5 i3164 实测结果（95.65/94.73/95.28，已 reverse） | i3158/i3177 | A |
| `kvm/V3_DECONST_KVM_BUILD_RECORD.txt` | 8510 | `6290271816e4f4f07bcbe3232f0be51c85bd7a8c47a7337754d292abd467255b` | V3 选项 B 新 pair 台账（i3210 编译）：kvm 99300396/9687B612/02b6148e（=i3152 kvm.ko 逐字节相同）+ kvm-intel f1eb2b2f/E393B4094C9C43197B6C01F/75d4154f；必须成对；modversions 证据；拒用旧对/i3196/i3152 kvm-intel；窗测 窗测槽位已填 | i3210/i3215 | A |
| `kvm/V3_DECONST_KVM_PATCH_NOTES.md` | 11046 | `ca7320499d44d27e44ab9b99938b26ec6f18a439fb48fb068875d483002ccd10` | V3 合流补丁说明：基线/应用后 5 件 sha、hunk 表、apply-reverse、PlanA/PlanB 参数开关、三套 pair 身份与拒用清单 | i3215 | A |
| `kvm/V3_DECONST_PARAM_CORRIGENDUM.md` | 4225 | `dc0f793c15f16cdf63bbb0b8be10349a046ebb17c762284f56e005017434934e` | V3 参数口径 CORRIGENDUM：二进制默认 nohv_deconst=1 / nohv_deconst_rdtsc_single=0 → 窗内 PlanB 必须显式 insmod nohv_deconst=1 nohv_deconst_rdtsc_single=1 并 sysfs 读回；回退 PlanA 用 rdtsc_single=0 | i3210/i3215 | A |
| `kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff` | 12345 | `d51f2f25c6c4d369fa8939ea47c7c56646052f3ed7dc0056bbda3131832878ad` | V3 去常数化合流补丁（NON-APPLIED）：deconst i3190 466d6f8c × candA+CAND-RULE i3140 ebf9308a，373 行 / 15 hunk / 5 文件，sha d51f2f25…，base vmx.c 630a0b63；i3210 已编译验证、窗测 窗测槽位已填 | i3205/i3210/i3215 | A |
| `kvm/base_kvm-7.0.0-48-nohv-dvfio.patch` | 30252 | `c4d889c915f19c1cc4c4a599e9325b694fe3e5d8663629c89395a4d74d1164ac` | 基线参考补丁（872 行；非交付补丁，仅供增量对照） | i3100 | A |
| `kvm/component_vmx_clampfix_i2964.diff` | 4461 | `a2d7566463be95b3de5657dbe82cda9aad6715afac8e81b6f698c473791db7fc` | 组件 diff：仅 vmx.c/vmx.h 的 i2964 clampfix（备查） | i3100 | A |
| `qemu/BUILD_RECORD.txt` | 1507 | `7d2f7ad881987a6e43cd70463c7c05e66ed58f58dcc3bbdb14cecd06e30d5cb7` | 私有 QEMU 构建记录（0cbd02ba… / 85,055,808 B；锚点 1007a416… 未动） | i3068/i3078 | B |
| `qemu/ENV_HITS_FIX.patch` | 418 | `0a4c5dea4a577a4ac6437ed51a04bce2e48d6f1bca1c52ac83aaa24e7b8625be` | i3068/03 起窗脚本 ENV_HITS 计数 bug 的 1 行修正（与 i3095 修正版一致） | i3095 | B |
| `qemu/QEMU_PATCH_NOTES.md` | 4549 | `3b79aafc7d8503f285d8249115e91e9506f2ace606af1c2bd3eb25a0674298cf` | QEMU 补丁说明：位置/行号/cpu.c 前→后 sha/机理 | i3100 | B |
| `qemu/nohv_cpuid1_ebx_lp8.diff` | 909 | `5813b025747c51f59291255a6670eaad6f6eabbf526c2846d0e8f25ba104e999` | QEMU 10.2.1 补丁：CPUID.1:EBX[23:16] 夹到 8（19 行，5813b025…） | i3100 | B |
| `screenshots/MANIFEST.md` | 24890 | `38b8ec17653252458a18c37ee7838c1dd95005ef4f0e07c7644866dd652f307c` | 截图 MANIFEST：总表 + ≥8 项扣分/差异 + 报告配对（i3137 5 轮 + i3078 单轮 + i3164 3 轮；9 截图全配对） | i3085 90_manifest.py / i3177 重建 | E |
| `screenshots/SCREENSHOTS_README.md` | 3507 | `265c17a83f788856e033947eb5e92b1834367808afe73bc660a9aaa5d1553867` | 截图目录说明（i3137 组合窗 5 轮 + i3078 单轮 + i3164 next rebuild 3 轮；方式 A） | i3100/i3137/i3177 | E |
| `screenshots/SHA256SUMS` | 3607 | `c137703be2016267799e65f5e4f5a2ff6b5b86b22fe4072d72b5ad1beefc22a5` | 截图目录 sha256 自验清单（相对路径；38 行，含 i3164 12 件） | i3085/i3177 | E |
| `screenshots/ul_final_20261230_175436.meta.txt` | 480 | `58f96f9337c7d1aa4fd07061bed2fcba292bdec3995af21fd578b0bd4ebfa941` | 截图元数据（方式/时间/进程/轮次/对应报告） | i3078 | E |
| `screenshots/ul_final_20261230_175436.png` | 528962 | `e1a7e928855936107536424d8492b312a361a185d8848a67da068b9e8a2cf1fa` | 方式 A 截图：i3078 EBX8 窗 91.20 S 轮（1280×800，528,962 B） | i3078（i3085 工具） | E |
| `screenshots/ul_final_20261230_200456.meta.txt` | 425 | `6f283801b10c893a228851f66845520eb2840b36ee59f6fb90a184270f5f97be` | 截图元数据：combo_1（90.53 S） | i3137 | E |
| `screenshots/ul_final_20261230_200456.png` | 66117 | `5201989d234107be6c70b47cfe469906d7cc20c39d2aab6d028d9d2f04e6793c` | 方式 A 截图：i3137 组合窗 combo_1（90.53 S） | i3137（i3085 工具） | E |
| `screenshots/ul_final_20261230_200507.meta.txt` | 328 | `b367b41bc3e3579cacb6d9a72d77d137140b6f8eff8520aed3bd7cd0f054a851` | 截图元数据：combo_2（95.28 S） | i3137 | E |
| `screenshots/ul_final_20261230_200507.png` | 65141 | `f8c6bb1873935863e656aa2aad28afa87c6c56b5927daaba85d7d890a9f74939` | 方式 A 截图：i3137 组合窗 combo_2（主填 95.28 S） | i3137（i3085 工具） | E |
| `screenshots/ul_final_20261230_200517.meta.txt` | 425 | `daf0b875d615e011b4e72401e628f1fd7db23f89ed0af418f9f9cffa66afd330` | 截图元数据：combo_3（94.35 S） | i3137 | E |
| `screenshots/ul_final_20261230_200517.png` | 66194 | `b4f8c893e488d14ae112bdcd9a12d2af330c95d35f6686718332f8299e2c2150` | 方式 A 截图：i3137 组合窗 combo_3（94.35 S） | i3137（i3085 工具） | E |
| `screenshots/ul_final_20261230_200700.meta.txt` | 425 | `285844e0c6d49cc3ac51e245388454bc486695b68578ba4c2767b9ed61829ef2` | 截图元数据：combo_4（94.72 S） | i3137 | E |
| `screenshots/ul_final_20261230_200700.png` | 65223 | `0d2ed393a106f8e6c37974e0833aa23b5516f5d5a9129088ba2fe7bca6c7cfae` | 方式 A 截图：i3137 组合窗 combo_4（94.72 S） | i3137（i3085 工具） | E |
| `screenshots/ul_final_20261230_200710.meta.txt` | 425 | `125f6de05e9169c59555f3f894731a5318ab34dd65037d1193b6bcd17e7fc824` | 截图元数据：combo_5（95.28 S） | i3137 | E |
| `screenshots/ul_final_20261230_200710.png` | 79998 | `0781c305628602451e2f35ee9864629ab74bda4d3594332ccd820f51b097220b` | 方式 A 截图：i3137 组合窗 combo_5（95.28 S） | i3137（i3085 工具） | E |
| `screenshots/ul_final_20261230_211141.meta.txt` | 425 | `58d05d308ae69cce667c168aee42a5cb5dc4ab72cbb8b9f085c2785e30a25a23` | 截图元数据：i3164_combo_1（95.65 S） | i3164 | E |
| `screenshots/ul_final_20261230_211141.png` | 63069 | `05753d64f4f722d1c6f6b0641824222b005e6e29373619df41468c9db0f35d90` | 方式 A 截图：i3164 next rebuild 窗 combo_1（95.65 S，顶棚） | i3164（i3085 工具） | E |
| `screenshots/ul_final_20261230_211152.meta.txt` | 425 | `1e247c01d1dfeb431a58168f4d67b1be690322e0b3f97b8fc4f9d7b28e1d5f08` | 截图元数据：i3164_combo_2（94.73 S） | i3164 | E |
| `screenshots/ul_final_20261230_211152.png` | 65116 | `95a61d6cb6d1c45bc6ca7fb1bcf306f97cd88b8b1be9ceaa52a141508d001c9a` | 方式 A 截图：i3164 next rebuild 窗 combo_2（94.73 S） | i3164（i3085 工具） | E |
| `screenshots/ul_final_20261230_211202.meta.txt` | 425 | `cbcbb7f9a2caeeb5ab675576086736e328074f68b4e03dd9f903829b9db04996` | 截图元数据：i3164_combo_3（95.28 S） | i3164 | E |
| `screenshots/ul_final_20261230_211202.png` | 65107 | `a1ee4027ebd7742b04724d84d4089b8f89ff4ec8ef63194e0602d8d7be98cc68` | 方式 A 截图：i3164 next rebuild 窗 combo_3（95.28 S） | i3164（i3085 工具） | E |
| `screenshots/ul_report_i3078_shot.json` | 24856 | `4da32da498ec7f9e0aed0c49aed50e87192e95639a3ddf8cd78e2ab06a865e21` | 同轮 ul_detect 报告 JSON（total 91.2，S） | i3078 | E |
| `screenshots/ul_report_i3078_shot.md` | 27932 | `ae4be58368e7fe80d6b879004bfe377c119026aab571725ff4780d7ca288a656` | 同轮 ul_detect 报告 Markdown | i3078 | E |
| `screenshots/ul_report_i3119_combo_1.json` | 24882 | `46f56d3e255b1895d18989cda7a700f076b4807e659e4e98a8f782565b1ace5c` | 同轮 ul_detect 报告 JSON（90.53 S） | i3137 | E |
| `screenshots/ul_report_i3119_combo_1.md` | 27357 | `3aa38ee8c5bedab8dfb8add1d324a145a1b6f481f1bd2d3850dd8f3e917dc254` | 同轮报告 Markdown（90.53 S） | i3137 | E |
| `screenshots/ul_report_i3119_combo_2.json` | 24841 | `29d6354801c0287db28806b68818343810bb0f8c6a91c29ff3a27f7460100a4d` | 同轮 ul_detect 报告 JSON（95.28 S，主填） | i3137 | E |
| `screenshots/ul_report_i3119_combo_2.md` | 26787 | `d753d3df74a353a7824dce937ca6035fd969b22e120af399c9cf21bce2805577` | 同轮报告 Markdown（95.28 S，主填） | i3137 | E |
| `screenshots/ul_report_i3119_combo_3.json` | 24877 | `68e9c3bbe52122ef4525d3d1306fcfba20a52e578ddba0216d407787833c8806` | 同轮 ul_detect 报告 JSON（94.35 S） | i3137 | E |
| `screenshots/ul_report_i3119_combo_3.md` | 27047 | `1049e8248c1eadffb503fddfad62cddec8d09a64ead0937f86e44e11b023bf19` | 同轮报告 Markdown（94.35 S） | i3137 | E |
| `screenshots/ul_report_i3119_combo_4.json` | 24873 | `47f2bc36f4eef674c66d610fbc4d81642b6e1f7ee7448ac5abc89f51f65a4fe9` | 同轮 ul_detect 报告 JSON（94.72 S） | i3137 | E |
| `screenshots/ul_report_i3119_combo_4.md` | 26854 | `710f7df7645123b103b1463b3e5cb70f174cd492c072ae7f84ad66ffc8799849` | 同轮报告 Markdown（94.72 S） | i3137 | E |
| `screenshots/ul_report_i3119_combo_5.json` | 24848 | `e6f861af23e62f31bfb7eb9d33d02200c9bca7543423ad02bc416c77099a3ec2` | 同轮 ul_detect 报告 JSON（95.28 S） | i3137 | E |
| `screenshots/ul_report_i3119_combo_5.md` | 26792 | `e4699307b81aeaa0876e25271253af68ced748a628932dcd51ecbae24613dc03` | 同轮报告 Markdown（95.28 S） | i3137 | E |
| `screenshots/ul_report_i3164_combo_1.json` | 24845 | `46a612366ad16c8188417750628e9a579e702c7d0d9221d84ed2cf58c386c320` | 同轮 ul_detect 报告 JSON（95.65 S） | i3164 | E |
| `screenshots/ul_report_i3164_combo_1.md` | 26595 | `7ee69d589cf592ac6ea6320da2b442f975230554f7d6c5851f9494dd274ba675` | 同轮报告 Markdown（95.65 S） | i3164 | E |
| `screenshots/ul_report_i3164_combo_2.json` | 24859 | `a4794c467dcb9a71f130763d0becaa54bde85bc604e6d73aec1dbb87d9362131` | 同轮 ul_detect 报告 JSON（94.73 S） | i3164 | E |
| `screenshots/ul_report_i3164_combo_2.md` | 26817 | `17f50c703072f6561c029c9415de60a0401024d8b907543029f59e709946db9a` | 同轮报告 Markdown（94.73 S） | i3164 | E |
| `screenshots/ul_report_i3164_combo_3.json` | 24844 | `691f245400176c200a3dc4dc40bb26283a707230a744638641bd2e8bb4173646` | 同轮 ul_detect 报告 JSON（95.28 S） | i3164 | E |
| `screenshots/ul_report_i3164_combo_3.md` | 26791 | `3efeced1a85bf72e2e9d145a503e280d7f16a5708385d01d651b2267db6b63fc` | 同轮报告 Markdown（95.28 S） | i3164 | E |
| `tools/fill_final.py` | 10343 | `2165c72da8f0d220a07864adf9662bc76b88a6a9ccda2f340b7d9bac19e7a506` | 最终组合窗填入脚本：[ul_report JSON+MD+截图] → 填最终组合窗占位 → 重算 MANIFEST/sha（默认 dry-run；--dry-run 显式接受，i3122 25_ 1-hunk 并入 i3125） | i3109/i3122/i3125 | F |
| `tools/fill_next_rebuild.py` | 5241 | `a686fd67cd09cfcd700b7b331b066bf506b5acfc6431685add02dbb103f41e44` | next rebuild 槽位填入脚本（须先于 fill_final）：--ledger <json> 填 docs/11_uldetect_hardening.md §10 的 8 个 NR 槽位并重算 MANIFEST（默认 dry-run） | i3158 | F |
| `tools/gen_manifest.py` | 29193 | `e6c6a2a9a1c6ce0d64b84e5ee75d725f34b1c590b1ec00cca10d5020df1a52bf` | 本包 manifest 生成器（MANIFEST.md + MANIFEST.sha256；fail-closed 拒 certs/禁用扩展名） | i3109 | F |

## 3. 未纳入 MANIFEST.sha256 的文件

- `MANIFEST.sha256` 自身（自校验清单，不能覆盖自身；由 `sha256sum -c` 验证其余全部文件）。
- `MANIFEST.md` 已包含在 `MANIFEST.sha256` 内（其自身 sha 无法写入自身表格，故表格内不列该行）。

## 4. 排除项（fail-closed）

- `certs/`（含 `*.pfx`）、`certs_pass.txt`、`*.pfx/*.p12/*.key/*.kdbx/*.pass`：出现即 abort（退出码 2）。
- 详见 `SECURITY/README.md` 与 `SECURITY/secret_scan_result.txt`。
