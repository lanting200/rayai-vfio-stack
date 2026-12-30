# DELIVERY_FOR_GIT · MANIFEST（逐文件台账 + A–G 分类）

生成：2026-12-30（任务 11 / i3100 骨架 + i3109 收尾补齐 + i3117 审计落包/冻结复验 + i3125 EBX8 对账落包/重冻结 + i3137 最终组合窗 fill_final 冻结；工具 `tools/gen_manifest.py`，可重复运行幂等）。
验证：`cd DELIVERY_FOR_GIT && sha256sum -c MANIFEST.sha256`（LC_ALL=C 相对路径；覆盖除 `MANIFEST.sha256` 自身外的全部文件，含本文件）。
红线：`certs/` 不在包内；口令/私钥/pfx 不入包；本台账只列 sha256，不含任何秘密。
审计提示：i3106/fact 3116「名实不符/sha 可追溯」审计**已落盘**（i3117）→ 见 `docs/ADDENDUM_i3117_name_sha_audit.md` + `docs/name_sha_ledger_i3116.tsv`；EBX8 四轮对账已落盘（i3125）→ 见 `docs/ebx8_reconcile_i3107.md` + `docs/ADDENDUM_i31xx_ebx8_reconcile.md`（supersedes i3117 冻结为当前冻结态，i3117 记录保留）；本台账为 i3125 重冻结版，包内任何改动后须重跑本工具并按 SECURITY/README.md §2.2 重扫。

## 1. A–G 分类台账
| 类别 | 说明 | 文件数 | 字节合计 |
|---|---|---:|---:|
| A | KVM 补丁最终版（相对 pristine 单一 patch / 增量 patch / 组件 diff / notes） | 6 | 89499 |
| B | QEMU 补丁（EBX=8）+ BUILD_RECORD | 4 | 7383 |
| C | configs（run.sh 各档 / 候选 diff / modprobe 参数 / 两档说明） | 10 | 67041 |
| D | docs（ul_detect 优化记录 / 72 项矩阵 / xsave 对账 / EBX8 对账 / README 素材 / i3116 名实审计与映射 / i3125 EBX8 落包 ADDENDUM） | 9 | 101752 |
| E | screenshots（方式 A 截图 + 配对报告 + MANIFEST/SHA256SUMS） | 27 | 1208290 |
| F | eval 侧新增脚本（截图/取回/xsave apply-verify-restore/EBX8 构建与起窗/探针）+ 本包工具 | 14 | 102013 |
| G | SECURITY（秘密卫生说明 + 扫描器 + 扫描结果；口令/证书/私钥不入库） | 3 | 13209 |
| TOP | 包顶层（README / MANIFEST） | 1 | 15811 |

## 2. 逐文件台账（文件名 / 字节 / sha256 / 用途 / 来源 / 类别）

| 文件 | 字节 | sha256 | 用途 | 来源 | 类 |
|---|---:|---|---|---|---|
| `README.md` | 15811 | `a6ceffa3c52179d8021c8dd6b917bb9fcee860cbb1e6bfe17b5d542568678296` | 交付包总览：A–G 素材清单、sha 台账、最终组合窗（fill_final 已填）、EBX8 对账 (§4.1)、审计落包 (§7) | i3109/i3117/i3125/i3137 | TOP |
| `SECURITY/README.md` | 7170 | `09b3bc7b05b2f83335382e196cbb3bb837ee2c81bf4a5b14d64aabe3ae393845` | 秘密卫生说明（扫描结论 + 命中处置 + i3087 脱敏治理结论 + i3116/i3117 审计落包 + i3125 EBX8 对账落包/重冻结） | i3109/i3117/i3125 | G |
| `SECURITY/secret_scan_result.txt` | 3327 | `3064f7fe1a134976cf319534d329ad60dd18a7173a9bcb7c931ab7a0b9c1c36c` | 扫描结果：i3125 冻结复验 files_scanned=52 hits=0 + 命中处置史 + 独立复核 | i3109/i3117/i3125 | G |
| `SECURITY/verify_no_secrets.py` | 2712 | `42658be964d7fe81b0ae30efdccf63bf91443b9ac8fc91b3eed45c56f7d30bbc` | 只读秘密扫描器（运行期读 certs_pass.txt，不回显；自排除自身） | i3100/i3109 | G |
| `configs/99-kvm-nohv-locky.conf` | 209 | `d3f833bd4c5ee698e387ded6a44c970e600af0662aa577ae1b4efb1aa73f5bff` | modprobe 参数：nohv_locky_B=3000 SLOPE=200 MIN=2300 FLOOR=5000 | i3100 | C |
| `configs/CONFIGS.md` | 4660 | `b8a12dcc5af983cc35daa18d13d737458f1804f0964d8bb69b62e9c5d917a27c` | configs 说明：run.sh 版本台账 / xsave diff / 8c-36c 两档 / 模块参数 / 脚本 | i3100 | C |
| `configs/host_pin_vcpu0_7_i3014.sh` | 3695 | `68bb5c4ddb105f804de29a3d5eabed547db9603d99cd5d44974bbedc282b271d` | i3014 host pinning helper（NON-APPLIED；pin CPU0..7 的 CPU N/KVM 线程到 host 0..7 + renice） | i3014 | C |
| `configs/run.sh.8c_acceptance_05912e22` | 12057 | `05912e22c8139fd738db2abab6320b11d7686cc91cdd48b10289df8fe1f293d2` | 8c 验收档 run.sh（-smp 8,cores=4,threads=2；sha 05912e22…） | i3002/i3100 | C |
| `configs/run.sh.candA2_combo.diff` | 4626 | `4eb8e2365161918ec5a0f380c0f3126c79abf970dfe5351a6b530d2dfcaf8b7c` | A2 run.sh 2-hunk diff（62a7c46f → 9db22d7f；xsave + level=13 + pin） | i3119/i3137 | C |
| `configs/run.sh.candA2_combo_9db22d7f` | 14373 | `9db22d7fafa5d7e633914670baf60fcdfc8d4f2a51be947b3d0cf60082d349e0` | 最终组合 A2 run.sh（+xsave + level=13 + pin；sha 9db22d7f…；i3137 组合窗 5 轮 90.53/95.28/94.35/94.72/95.28） | i3119/i3137 | C |
| `configs/run.sh.orig_62a7c46f` | 12059 | `62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d` | 官方 A+ 36c 日用/复现 run.sh（sha 62a7c46f…，现行 baseline） | i3100 | C |
| `configs/run.sh.pin_candidate_3014.diff` | 1147 | `498ae7b84d411b434d153eccd478e06fbdab47fe1e8bfc84198d7b2e09170d26` | i3014 host pinning 候选 1-hunk diff（NON-APPLIED；81dc…/3c3c6145…） | i3014 | C |
| `configs/run.sh.xsave_candidate.diff` | 2147 | `f6a8fc52eac3b8fa5bc8dc23d9a19967fb25e3dfd32fa458a4c61560744f1be7` | xsave 候选 2-hunk diff（62a7c46f → 88a8ab92；包内字节 = i3067/run.sh.xsave.diff，与 i3024/01 等价） | i3067/i3024 | C |
| `configs/run.sh.xsave_candidate_88a8ab92` | 12068 | `88a8ab92128779316587af478d4e4b0651b70ead98b6cc2b595b2df73b868e52` | xsave 增强档候选 run.sh（+xsave + level=13，sha 88a8ab92…；i3067 五轮全 S） | i3067/i3100 | C |
| `docs/11_uldetect_hardening.md` | 21696 | `710bca27357c90d7358efb2ede832cc1bc49a23cb62eaf396107231d031076f2` | 主文档：ul_detect 63.59→95.65 记录、逐项诊断、候选采纳/证伪、验收口径、回滚（含最终组合窗最终值 §9） | i3100（草稿）/i3137 | D |
| `docs/ADDENDUM_i3117_name_sha_audit.md` | 8512 | `9e2957ec9a70ec61a36832c37bbfef52f73a2de2ec096b8e0d2a1b846f278d78` | i3116/i3117 名实一致 / sha-数字可追溯审计落包：i3005 映射、84.29=25P/2W/3E、vanguard 扣分 1.14、nohv33 等价口径、对 i3095/05 与 i3047 handoff 的更正 | i3116/i3117 | D |
| `docs/ADDENDUM_i3137_final_freeze.md` | 3364 | `c9291da39d074354e3e3b2ab84bf9dea6bdea4857e20b2ec79503f877f09e779` | i3137 最终组合窗 fill_final 冻结记录：A2 run.sh 9db22d7f + EBX8 QEMU 0cbd02ba，5 轮 90.53/95.28/94.35/94.72/95.28（mean 94.032，median 94.72，best 95.28）；本次改动与重扫 | i3137 | D |
| `docs/ADDENDUM_i31xx_ebx8_reconcile.md` | 8389 | `663c5b361f7d68dd16354261a231e48f627ba1bdae532973b76e290013facefd` | i3125 EBX8 对账落包说明：与 i3117 冻结记录的关系（supersedes 为当前冻结态，保留旧记录）、本次改动台账与重算后 MANIFEST sha | i3125 | D |
| `docs/README_MATERIALS.md` | 9927 | `860c4c9274fbe80f2d1cbb725ea927a295743c01ad014054df1911c6e021e3cf` | GitHub README 素材汇总（分数时间线/残余项/sha 台账/截图路径/关键结论；含 EBX8 对账摘要 §7） | i3100/i3095/i3125 | D |
| `docs/ebx8_reconcile_i3107.md` | 17383 | `beb1701f2ba44f097e7ad48b49f55f67bc4a781c92a57c2c89181e34c457fe88` | i3078 EBX8 四轮逐项对账（87.37/92.50/91.58/91.20、顶棚 92.50、失分构成、非PASS并集12==off8、Fisher全p≥0.128、raw_leak亚形态与P2候选、F1 B1–B7 判据/容差/回滚序） | i3107/i3125 | D |
| `docs/name_sha_ledger_i3116.tsv` | 9684 | `9eb5023adcf9b8abe43d3bceb2704c9ef9d9660be6ef68f9825cba1c865dcbf7` | 文件名→实际 sha256→正确来源/正确 sha 的全量映射表（i3005 两件名实不符 + run.sh 各档 + i3101 候选 + kvm/qemu/截图复核） | i3116/i3117 | D |
| `docs/ul_detect_72_item_matrix.md` | 6017 | `7b747886ad1fcc0f00ec562fabef8b33b87544ae836a6a9e575124038f847d0d` | 72 项 × 9 轮逐项矩阵（基线→clampfix→xsave→EBX8） | i3100 | D |
| `docs/xsave_reconcile_i3083.md` | 16780 | `61344357811a080c24feb19f1c99015dcf692943db2a7378df763165aef6f893` | i3067 XSAVE 五轮逐项对账（95.65 顶棚失分构成、flaky 分析） | i3083 | D |
| `eval_scripts/01_guest_capture_ul.ps1` | 14809 | `2f0da69971ad278ea40dd3c95c80fecca59f7bdcf306175ae40570a78c4220eb` | 方式 A 截图脚本（guest CopyFromScreen；-Attach/-Launch） | i3085 | F |
| `eval_scripts/02_host_qmp_screendump.sh` | 8775 | `672811df4b379c8c6901f0cc62cc8760c70e366441951c46ff8f6238f4073427` | 方式 B 兜底：QMP screendump（只读） | i3085 | F |
| `eval_scripts/03_pickup_and_manifest.sh` | 4631 | `53f4388af0ee05054e701ca335583f20c303938c0298661714f2b157530e33a4` | 取回截图 + 生成 screenshots MANIFEST/SHA256SUMS | i3085 | F |
| `eval_scripts/README.md` | 3113 | `14650e9800da4493224e26348e5873ebc9ff19d99490e7ffd421455b88b8e021` | eval_scripts 说明表（工具→原路径→用途；不含秘密） | i3100 | F |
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
| `kvm/KVM_PATCH_NOTES.md` | 6956 | `88566279e57b02ff07e4d6d6a17b68efdcdc36ea972f14989b3ed5d09f8ee275` | KVM 补丁说明：来源树/文件 sha/内容清单/dry-run 验证 | i3100 | A |
| `kvm/base_kvm-7.0.0-48-nohv-dvfio.patch` | 30252 | `c4d889c915f19c1cc4c4a599e9325b694fe3e5d8663629c89395a4d74d1164ac` | 基线参考补丁（872 行；非交付补丁，仅供增量对照） | i3100 | A |
| `kvm/component_vmx_clampfix_i2964.diff` | 4461 | `a2d7566463be95b3de5657dbe82cda9aad6715afac8e81b6f698c473791db7fc` | 组件 diff：仅 vmx.c/vmx.h 的 i2964 clampfix（备查） | i3100 | A |
| `qemu/BUILD_RECORD.txt` | 1507 | `7d2f7ad881987a6e43cd70463c7c05e66ed58f58dcc3bbdb14cecd06e30d5cb7` | 私有 QEMU 构建记录（0cbd02ba… / 85,055,808 B；锚点 1007a416… 未动） | i3068/i3078 | B |
| `qemu/ENV_HITS_FIX.patch` | 418 | `0a4c5dea4a577a4ac6437ed51a04bce2e48d6f1bca1c52ac83aaa24e7b8625be` | i3068/03 起窗脚本 ENV_HITS 计数 bug 的 1 行修正（与 i3095 修正版一致） | i3095 | B |
| `qemu/QEMU_PATCH_NOTES.md` | 4549 | `3b79aafc7d8503f285d8249115e91e9506f2ace606af1c2bd3eb25a0674298cf` | QEMU 补丁说明：位置/行号/cpu.c 前→后 sha/机理 | i3100 | B |
| `qemu/nohv_cpuid1_ebx_lp8.diff` | 909 | `5813b025747c51f59291255a6670eaad6f6eabbf526c2846d0e8f25ba104e999` | QEMU 10.2.1 补丁：CPUID.1:EBX[23:16] 夹到 8（19 行，5813b025…） | i3100 | B |
| `screenshots/MANIFEST.md` | 17405 | `54b88c48175070c2060e9f8b01afd6f765ebb8a7d3071a2cc3126738fca14c94` | 截图 MANIFEST：总表 + ≥8 项扣分/差异 + 报告配对（i3137 5 轮 + i3078 单轮） | i3085 90_manifest.py | E |
| `screenshots/SCREENSHOTS_README.md` | 2338 | `b76f445e017c97b98c98ae9be02acd8d912ba797fb2275960bf3fb1a83eef0ad` | 截图目录说明（i3137 组合窗 5 轮 + i3078 单轮；方式 A） | i3100/i3137 | E |
| `screenshots/SHA256SUMS` | 2458 | `95cf6fb9457b63a20dee5b52beded23e6672c54d837aa017e6c67266781d38a3` | 截图目录 sha256 自验清单（相对路径） | i3085 | E |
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
| `tools/fill_final.py` | 10343 | `2165c72da8f0d220a07864adf9662bc76b88a6a9ccda2f340b7d9bac19e7a506` | 最终组合窗填入脚本：[ul_report JSON+MD+截图] → 填最终组合窗占位 → 重算 MANIFEST/sha（默认 dry-run；--dry-run 显式接受，i3122 25_ 1-hunk 并入 i3125） | i3109/i3122/i3125 | F |
| `tools/gen_manifest.py` | 19223 | `00df7b093949bdcd839f5a8e59cbad5dfeb12de79471c22c1e42e9baf3ebf7a4` | 本包 manifest 生成器（MANIFEST.md + MANIFEST.sha256；fail-closed 拒 certs/禁用扩展名） | i3109 | F |

## 3. 未纳入 MANIFEST.sha256 的文件

- `MANIFEST.sha256` 自身（自校验清单，不能覆盖自身；由 `sha256sum -c` 验证其余全部文件）。
- `MANIFEST.md` 已包含在 `MANIFEST.sha256` 内（其自身 sha 无法写入自身表格，故表格内不列该行）。

## 4. 排除项（fail-closed）

- `certs/`（含 `*.pfx`）、`certs_pass.txt`、`*.pfx/*.p12/*.key/*.kdbx/*.pass`：出现即 abort（退出码 2）。
- 详见 `SECURITY/README.md` 与 `SECURITY/secret_scan_result.txt`。
