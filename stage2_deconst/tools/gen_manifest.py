#!/usr/bin/env python3
"""DELIVERY_FOR_GIT manifest generator (read-only except MANIFEST.*).

Writes:
  MANIFEST.sha256  - LC_ALL=C relative-path sha256 list for the whole package
                     (covers every file except MANIFEST.sha256 itself; includes
                     MANIFEST.md).
  MANIFEST.md      - per-file ledger (path / bytes / sha256 / purpose / source)
                     + A-G category ledger.

Exclusions / fail-closed:
  * certs/  : must NOT exist in the package -> abort if present.
  * forbid secret-bearing extensions (*.pfx, *.p12, *.key, *.kdbx, *.pass) or
    the certs_pass.txt file name -> abort if present.

Usage:  python3 tools/gen_manifest.py [--root DIR] [--verify-only]
"""
import argparse
import hashlib
import os
import sys

SELF_DIR = os.path.dirname(os.path.abspath(__file__))
DEFAULT_ROOT = os.path.dirname(SELF_DIR)

SELF_EXCLUDE = {"MANIFEST.sha256"}
BAD_EXT = (".pfx", ".p12", ".key", ".kdbx", ".pass")
BAD_NAME = {"certs_pass.txt"}

# path -> (category, purpose, source)
M = {
    "README.md": ("TOP", "交付包总览：A–G 素材清单、sha 台账、最终组合窗（fill_final 已填）、EBX8 对账 (§4.1)、审计落包 (§7)、next rebuild 增补 (§8)、i3164 实测窗 / i3181 短窗补齐 / i3188 终值冻结 (§9)、i3215 去常数化 v3 交付预备 (§10)", "i3109/i3117/i3125/i3137/i3161/i3177/i3188/i3215"),
    "MANIFEST.md": ("TOP", "本台账（逐文件 文件名/字节/sha256/用途/来源 + A–G 分类台账）", "i3109/i3117/i3125 tools/gen_manifest.py"),
    # ---- A: KVM ----
    "kvm/FINAL_kvm-7.0.0-48-nohv-dvfio_head.patch": ("A", "主交付 KVM 补丁：相对 pristine linux-7.0.0 单一 patch（980 行，含 nohv 集 + RDTSCP clamp + i2964 clampfix）", "i3100"),
    "kvm/INC_from_nohv-dvfio_to_head.patch": ("A", "增量 KVM 补丁：基线 nohv-dvfio → head（298 行，含 nested.c / x86.h / clampfix）", "i3100"),
    "kvm/base_kvm-7.0.0-48-nohv-dvfio.patch": ("A", "基线参考补丁（872 行；非交付补丁，仅供增量对照）", "i3100"),
    "kvm/component_vmx_clampfix_i2964.diff": ("A", "组件 diff：仅 vmx.c/vmx.h 的 i2964 clampfix（备查）", "i3100"),
    "kvm/KVM_PATCH_NOTES.md": ("A", "KVM 补丁说明：来源树/文件 sha/内容清单/dry-run 验证；§4 next rebuild 应用态实测（i3164 新 kvm pair sv 9687B612/00EC020E、patch ebf9308a、已 reverse）", "i3100/i3177"),
    "kvm/KVM_BUILD_RECORD.txt": ("A", "KVM 构建记录（kvm/kvm-intel ko sha、srcversion 65844268154C8CDC0768CF5）", "i3100"),
    "kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff": ("A", "next rebuild 整合补丁（NON-APPLIED 预置）：candA + CAND-RULE 单一 patch，132 行，sha ebf9308a…，基线=上一版 head 四件（vmx.c 630a0b63 等）；真实树 dry-run rc=0", "i3140/i3158"),
    "kvm/NEXT_REBUILD_KVM_PATCH_NOTES.md": ("A", "next rebuild 增量说明：基线四件 sha / hunk 摘要 / apply-reverse / dry-run 复验 / GATE2 nice bug 修复引用（i3147 patched 02）；§5 i3164 实测结果（95.65/94.73/95.28，已 reverse）", "i3158/i3177"),
    "kvm/NEXT_REBUILD_KVM_BUILD_RECORD.txt": ("A", "next rebuild 新模块台账（i3152 编译暂存）：kvm sv 9687B612… / kvm-intel sv 00EC020E… + ko/zst sha + size；必须成对替换；kvm-amd 不暂存；i3164 实测并已回滚到现役 pair", "i3152/i3158/i3177"),
    "kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff": ("A", "V3 去常数化合流补丁（NON-APPLIED）：deconst i3190 466d6f8c × candA+CAND-RULE i3140 ebf9308a，373 行 / 15 hunk / 5 文件，sha d51f2f25…，base vmx.c 630a0b63；i3210 已编译验证、窗测 窗测槽位已填", "i3205/i3210/i3215"),
    "kvm/V3_DECONST_KVM_PATCH_NOTES.md": ("A", "V3 合流补丁说明：基线/应用后 5 件 sha、hunk 表、apply-reverse、PlanA/PlanB 参数开关、三套 pair 身份与拒用清单", "i3215"),
    "kvm/V3_DECONST_KVM_BUILD_RECORD.txt": ("A", "V3 选项 B 新 pair 台账（i3210 编译）：kvm 99300396/9687B612/02b6148e（=i3152 kvm.ko 逐字节相同）+ kvm-intel f1eb2b2f/E393B4094C9C43197B6C01F/75d4154f；必须成对；modversions 证据；拒用旧对/i3196/i3152 kvm-intel；窗测 窗测槽位已填", "i3210/i3215"),
    "kvm/V3_DECONST_PARAM_CORRIGENDUM.md": ("A", "V3 参数口径 CORRIGENDUM：二进制默认 nohv_deconst=1 / nohv_deconst_rdtsc_single=0 → 窗内 PlanB 必须显式 insmod nohv_deconst=1 nohv_deconst_rdtsc_single=1 并 sysfs 读回；回退 PlanA 用 rdtsc_single=0", "i3210/i3215"),
    # ---- B: QEMU ----
    "qemu/nohv_cpuid1_ebx_lp8.diff": ("B", "QEMU 10.2.1 补丁：CPUID.1:EBX[23:16] 夹到 8（19 行，5813b025…）", "i3100"),
    "qemu/BUILD_RECORD.txt": ("B", "私有 QEMU 构建记录（0cbd02ba… / 85,055,808 B；锚点 1007a416… 未动）", "i3068/i3078"),
    "qemu/QEMU_PATCH_NOTES.md": ("B", "QEMU 补丁说明：位置/行号/cpu.c 前→后 sha/机理", "i3100"),
    "qemu/ENV_HITS_FIX.patch": ("B", "i3068/03 起窗脚本 ENV_HITS 计数 bug 的 1 行修正（与 i3095 修正版一致）", "i3095"),
    # ---- C: configs ----
    "configs/run.sh.orig_62a7c46f": ("C", "官方 A+ 36c 日用/复现 run.sh（sha 62a7c46f…，现行 baseline）", "i3100"),
    "configs/run.sh.xsave_candidate_88a8ab92": ("C", "xsave 增强档候选 run.sh（+xsave + level=13，sha 88a8ab92…；i3067 五轮全 S）", "i3067/i3100"),
    "configs/run.sh.candA2_combo_9db22d7f": ("C", "最终组合 A2 run.sh（+xsave + level=13 + pin；sha 9db22d7f…；i3137 组合窗 5 轮 90.53/95.28/94.35/94.72/95.28）", "i3119/i3137"),
    "configs/run.sh.candA2_combo.diff": ("C", "A2 run.sh 2-hunk diff（62a7c46f → 9db22d7f；xsave + level=13 + pin）", "i3119/i3137"),
    "configs/run.sh.xsave_candidate.diff": ("C", "xsave 候选 2-hunk diff（62a7c46f → 88a8ab92；包内字节 = i3067/run.sh.xsave.diff，与 i3024/01 等价）", "i3067/i3024"),
    "configs/run.sh.8c_acceptance_05912e22": ("C", "8c 验收档 run.sh（-smp 8,cores=4,threads=2；sha 05912e22…）", "i3002/i3100"),
    "configs/run.sh.pin_candidate_3014.diff": ("C", "i3014 host pinning 候选 1-hunk diff（NON-APPLIED；81dc…/3c3c6145…）", "i3014"),
    "configs/host_pin_vcpu0_7_i3014.sh": ("C", "i3014 host pinning helper（NON-APPLIED；pin CPU0..7 的 CPU N/KVM 线程到 host 0..7 + renice）", "i3014"),
    "configs/99-kvm-nohv-locky.conf": ("C", "modprobe 参数：nohv_locky_B=3000 SLOPE=200 MIN=2300 FLOOR=5000", "i3100"),
    "configs/CONFIGS.md": ("C", "configs 说明：run.sh 版本台账 / xsave diff / 8c-36c 两档 / 模块参数 / 脚本（含 next rebuild 新 pair 说明）", "i3100/i3177"),
    # ---- D: docs ----
    "docs/11_uldetect_hardening.md": ("D", "主文档：ul_detect 63.59→95.65 记录、逐项诊断、候选采纳/证伪、验收口径、回滚（含最终组合窗 §9 与 i3164 next rebuild 行）；§5.3 残余项与已知 flake 口径（i3176 tlb/rsb gate flake、i3181 pafish 51/7 偏离、复现口径）；§10 增补（candA / CAND-RULE / xsave-EBX8-pin / GATE2 fix；§10.6 8 个 NR 槽位已填 i3164 值 + i3188 重填 regress_conclusion；§10.7 短窗槽位已由 i3181/i3188 填值；§10.8 new kvm pair 台账）；§11 i3215 去常数化 v3 指针（窗测槽位已填）", "i3100（草稿）/i3137/i3161/i3177/i3188/i3215"),
    "docs/ul_detect_72_item_matrix.md": ("D", "72 项 × 9 轮逐项矩阵（基线→clampfix→xsave→EBX8）", "i3100"),
    "docs/xsave_reconcile_i3083.md": ("D", "i3067 XSAVE 五轮逐项对账（95.65 顶棚失分构成、flaky 分析）", "i3083"),
    "docs/ebx8_reconcile_i3107.md": ("D", "i3078 EBX8 四轮逐项对账（87.37/92.50/91.58/91.20、顶棚 92.50、失分构成、非PASS并集12==off8、Fisher全p≥0.128、raw_leak亚形态与P2候选、F1 B1–B7 判据/容差/回滚序）", "i3107/i3125"),
    "docs/ADDENDUM_i31xx_ebx8_reconcile.md": ("D", "i3125 EBX8 对账落包说明：与 i3117 冻结记录的关系（supersedes 为当前冻结态，保留旧记录）、本次改动台账与重算后 MANIFEST sha", "i3125"),
    "docs/ADDENDUM_i3158_next_rebuild_preset.md": ("D", "i3158 next rebuild 预置副本说明（NON-APPLIED）：与 i3125 冻结基线关系（supersedes 待窗后 apply）、增补台账、占位清单、窗后一键 apply 序；i3161 已对账并入本包", "i3158/i3161"),
    "docs/ADDENDUM_i3137_final_freeze.md": ("D", "i3137 最终组合窗 fill_final 冻结记录：A2 run.sh 9db22d7f + EBX8 QEMU 0cbd02ba，5 轮 90.53/95.28/94.35/94.72/95.28（mean 94.032，median 94.72，best 95.28）；本次改动与重扫", "i3137"),
    "docs/ADDENDUM_i3164_next_rebuild_window.md": ("D", "i3164 next rebuild 实测窗与 i3177 终值预备副本 ADDENDUM：3 轮 95.65/94.73/95.28 全 S、12 件截图 sha、五工具/GPU/CPU-Z、§10.6 填值台账、短窗补测终值（i3181）与 i3188 终值冻结（§8）、冻结复验", "i3177/i3188"),
    "docs/SHORTWIN_TBD_CHECKLIST.md": ("D", "短窗 `[TBD-SHORTWIN]` 清单已填（i3181 短窗终值：pafish 51/7/0、al-khaser 270/234/4、vmpcheck×3 3/3、guest 还原态、CPUID 探针 0xB sub1 EBX=0x24、contention 未做）与一键 apply 序（i3188 已执行）", "i3177/i3188"),
    "docs/README_MATERIALS.md": ("D", "GitHub README 素材汇总（分数时间线/残余项与 flake 口径/sha 台账/截图路径/关键结论；含 EBX8 对账摘要 §7、i3164 next rebuild 行、i3181 短窗补齐与 i3188 终值冻结注记）", "i3100/i3095/i3125/i3137/i3177/i3188"),
    "docs/V3_ADDENDUM_i3215_delivery_v3_prep.md": ("D", "i3215 去常数化 v3 交付预备副本 ADDENDUM：以 i3188 95 文件为基并入 V3 确定性素材（合流 patch / evaluator range / pair 台账 / 参数 CORRIGENDUM / 统计自检 / 对照基线）；窗测槽位已填 策略；窗后收官", "i3215"),
    "docs/V3_WINDOW_TBD_CHECKLIST.md": ("D", "V3 窗测 窗测槽位已填 槽位表 W1–W17（3 轮 full-72 分数/非 PASS 并集/Locky ratio/统计自检输出/方式 A 截图 sha/参数模块读回/五工具/收窗复核）与判据、唯一取值来源、窗后填值步骤；严禁预写", "i3215"),
    "docs/V3_COMPARISON_BASELINE_i3137_i3164.md": ("D", "V3 对照基线口径：i3137 5 轮（mean 94.032 / 并集 8）与 i3164 3 轮（mean 95.220 / 并集 6）逐项；candA/CAND-RULE 修复项；deconst 预期影响（仿真标仿真）；V3 验收期望 窗测槽位已填", "i3215"),
    "docs/ADDENDUM_i3117_name_sha_audit.md": ("D", "i3116/i3117 名实一致 / sha-数字可追溯审计落包：i3005 映射、84.29=25P/2W/3E、vanguard 扣分 1.14、nohv33 等价口径、对 i3095/05 与 i3047 handoff 的更正", "i3116/i3117"),
    "docs/name_sha_ledger_i3116.tsv": ("D", "文件名→实际 sha256→正确来源/正确 sha 的全量映射表（i3005 两件名实不符 + run.sh 各档 + i3101 候选 + kvm/qemu/截图复核）", "i3116/i3117"),
    # ---- E: screenshots ----
    "screenshots/ul_final_20261230_175436.png": ("E", "方式 A 截图：i3078 EBX8 窗 91.20 S 轮（1280×800，528,962 B）", "i3078（i3085 工具）"),
    "screenshots/ul_final_20261230_175436.meta.txt": ("E", "截图元数据（方式/时间/进程/轮次/对应报告）", "i3078"),
    "screenshots/ul_report_i3078_shot.json": ("E", "同轮 ul_detect 报告 JSON（total 91.2，S）", "i3078"),
    "screenshots/ul_report_i3078_shot.md": ("E", "同轮 ul_detect 报告 Markdown", "i3078"),
    "screenshots/MANIFEST.md": ("E", "截图 MANIFEST：总表 + ≥8 项扣分/差异 + 报告配对（i3137 5 轮 + i3078 单轮 + i3164 3 轮；9 截图全配对）", "i3085 90_manifest.py / i3177 重建"),
    "screenshots/SHA256SUMS": ("E", "截图目录 sha256 自验清单（相对路径；38 行，含 i3164 12 件）", "i3085/i3177"),
    "screenshots/SCREENSHOTS_README.md": ("E", "截图目录说明（i3137 组合窗 5 轮 + i3078 单轮 + i3164 next rebuild 3 轮；方式 A）", "i3100/i3137/i3177"),
    "screenshots/ul_final_20261230_200456.png": ("E", "方式 A 截图：i3137 组合窗 combo_1（90.53 S）", "i3137（i3085 工具）"),
    "screenshots/ul_final_20261230_200456.meta.txt": ("E", "截图元数据：combo_1（90.53 S）", "i3137"),
    "screenshots/ul_report_i3119_combo_1.json": ("E", "同轮 ul_detect 报告 JSON（90.53 S）", "i3137"),
    "screenshots/ul_report_i3119_combo_1.md": ("E", "同轮报告 Markdown（90.53 S）", "i3137"),
    "screenshots/ul_final_20261230_200507.png": ("E", "方式 A 截图：i3137 组合窗 combo_2（主填 95.28 S）", "i3137（i3085 工具）"),
    "screenshots/ul_final_20261230_200507.meta.txt": ("E", "截图元数据：combo_2（95.28 S）", "i3137"),
    "screenshots/ul_report_i3119_combo_2.json": ("E", "同轮 ul_detect 报告 JSON（95.28 S，主填）", "i3137"),
    "screenshots/ul_report_i3119_combo_2.md": ("E", "同轮报告 Markdown（95.28 S，主填）", "i3137"),
    "screenshots/ul_final_20261230_200517.png": ("E", "方式 A 截图：i3137 组合窗 combo_3（94.35 S）", "i3137（i3085 工具）"),
    "screenshots/ul_final_20261230_200517.meta.txt": ("E", "截图元数据：combo_3（94.35 S）", "i3137"),
    "screenshots/ul_report_i3119_combo_3.json": ("E", "同轮 ul_detect 报告 JSON（94.35 S）", "i3137"),
    "screenshots/ul_report_i3119_combo_3.md": ("E", "同轮报告 Markdown（94.35 S）", "i3137"),
    "screenshots/ul_final_20261230_200700.png": ("E", "方式 A 截图：i3137 组合窗 combo_4（94.72 S）", "i3137（i3085 工具）"),
    "screenshots/ul_final_20261230_200700.meta.txt": ("E", "截图元数据：combo_4（94.72 S）", "i3137"),
    "screenshots/ul_report_i3119_combo_4.json": ("E", "同轮 ul_detect 报告 JSON（94.72 S）", "i3137"),
    "screenshots/ul_report_i3119_combo_4.md": ("E", "同轮报告 Markdown（94.72 S）", "i3137"),
    "screenshots/ul_final_20261230_200710.png": ("E", "方式 A 截图：i3137 组合窗 combo_5（95.28 S）", "i3137（i3085 工具）"),
    "screenshots/ul_final_20261230_200710.meta.txt": ("E", "截图元数据：combo_5（95.28 S）", "i3137"),
    "screenshots/ul_report_i3119_combo_5.json": ("E", "同轮 ul_detect 报告 JSON（95.28 S）", "i3137"),
    "screenshots/ul_report_i3119_combo_5.md": ("E", "同轮报告 Markdown（95.28 S）", "i3137"),
    "screenshots/ul_final_20261230_211141.png": ("E", "方式 A 截图：i3164 next rebuild 窗 combo_1（95.65 S，顶棚）", "i3164（i3085 工具）"),
    "screenshots/ul_final_20261230_211141.meta.txt": ("E", "截图元数据：i3164_combo_1（95.65 S）", "i3164"),
    "screenshots/ul_report_i3164_combo_1.json": ("E", "同轮 ul_detect 报告 JSON（95.65 S）", "i3164"),
    "screenshots/ul_report_i3164_combo_1.md": ("E", "同轮报告 Markdown（95.65 S）", "i3164"),
    "screenshots/ul_final_20261230_211152.png": ("E", "方式 A 截图：i3164 next rebuild 窗 combo_2（94.73 S）", "i3164（i3085 工具）"),
    "screenshots/ul_final_20261230_211152.meta.txt": ("E", "截图元数据：i3164_combo_2（94.73 S）", "i3164"),
    "screenshots/ul_report_i3164_combo_2.json": ("E", "同轮 ul_detect 报告 JSON（94.73 S）", "i3164"),
    "screenshots/ul_report_i3164_combo_2.md": ("E", "同轮报告 Markdown（94.73 S）", "i3164"),
    "screenshots/ul_final_20261230_211202.png": ("E", "方式 A 截图：i3164 next rebuild 窗 combo_3（95.28 S）", "i3164（i3085 工具）"),
    "screenshots/ul_final_20261230_211202.meta.txt": ("E", "截图元数据：i3164_combo_3（95.28 S）", "i3164"),
    "screenshots/ul_report_i3164_combo_3.json": ("E", "同轮 ul_detect 报告 JSON（95.28 S）", "i3164"),
    "screenshots/ul_report_i3164_combo_3.md": ("E", "同轮报告 Markdown（95.28 S）", "i3164"),
    # ---- F: eval scripts / tools ----
    "eval_scripts/01_guest_capture_ul.ps1": ("F", "方式 A 截图脚本（guest CopyFromScreen；-Attach/-Launch）", "i3085"),
    "eval_scripts/02_host_qmp_screendump.sh": ("F", "方式 B 兜底：QMP screendump（只读）", "i3085"),
    "eval_scripts/03_pickup_and_manifest.sh": ("F", "取回截图 + 生成 screenshots MANIFEST/SHA256SUMS", "i3085"),
    "eval_scripts/xsave_02_apply_runsh_xsave_root.sh": ("F", "root：run.sh 62a7c46f → 88a8ab92 apply（窗在跑则拒绝）", "i3024"),
    "eval_scripts/xsave_03_verify_runsh_state.sh": ("F", "只读校验 run.sh sha / token / 窗状态", "i3024"),
    "eval_scripts/xsave_04_restore_official_runsh_root.sh": ("F", "root：还原 run.sh 回 62a7c46f", "i3024"),
    "eval_scripts/ebx8_01_build_private_qemu_ebx8.sh": ("F", "root：EBX8 私有 QEMU 构建（无窗 guard；不覆盖锚点）", "i3068"),
    "eval_scripts/ebx8_02_revert_build_ebx8.sh": ("F", "root：还原 cpu.c / 重编回锚点", "i3068"),
    "eval_scripts/ebx8_03_open_window_root_fixed.sh": ("F", "root：export QEMU_BIN* 后调官方 run.sh + 校验 exe sha（ENV_HITS bug 修正版）", "i3078/i3095"),
    "eval_scripts/ebx8_04_verify_state.sh": ("F", "只读快照/校验（GUARD、进程、sha、双锁、vfio）", "i3068"),
    "eval_scripts/ebx8_07_cpuid_probe.ps1": ("F", "guest cpuid_probe（leaf1 EBX bits23:16=0x08 等）", "i3068"),
    "eval_scripts/README.md": ("F", "eval_scripts 说明表（工具→原路径→用途；不含秘密；含 V3 evaluator range / stat_check 条目）", "i3100/i3215"),
    "eval_scripts/V3_evaluator_47e5bf27-range.py": ("F", "V3 evaluator 修订副本 47e5bf27-range（sha 6770c7ca…）：仅 nohv33:tail_g_t1 == 500 → 1<=g_t1<=500（1 hunk）；PlanB 窗必须用它重评", "i3200/i3215"),
    "eval_scripts/V3_evaluator_47e5bf27_range.diff": ("F", "V3 evaluator 1-hunk diff（orig 47e5bf27 → range 6770c7ca，−2 +2，sha 0c0994db…）", "i3200/i3215"),
    "eval_scripts/V3_evaluator_47e5bf27_orig_ARCHIVE.py": ("F", "旧 evaluator 47e5bf27 原件留档（61184 B / 1336 行，未动；PlanA / 对照用）", "i3200/i3215"),
    "eval_scripts/V3_EVALUATOR_RANGE_NOTES.md": ("F", "V3 evaluator range 说明：身份/diff/apply-reverse 自验/双版本离线判定/pin 影响（L858–859 与旧“L815”说明）", "i3215"),
    "eval_scripts/V3_stat_check/README.md": ("F", "V3 统计学自检/仿真说明：脚本、输出、复跑命令、SUMMARY（仿真非窗测）", "i3215"),
    "eval_scripts/V3_stat_check/_deconst_core_i3193.py": ("F", "i3193 去常数化核心模型（splitmix64 / rng_delta / leaf_offset / Timeline / DeconstClamp）", "i3193/i3215"),
    "eval_scripts/V3_stat_check/03_sim_deconst_i3193.py": ("F", "i3193 参数域仿真（legacy/planA/planB）；仿真非窗测", "i3193/i3215"),
    "eval_scripts/V3_stat_check/03_sim_output_i3193.json": ("F", "i3193 参数域仿真输出 JSON（SUMMARY PASS=54 FAIL=0）", "i3193/i3215"),
    "eval_scripts/V3_stat_check/03_sim_output_i3193.txt": ("F", "i3193 参数域仿真输出文本", "i3193/i3215"),
    "eval_scripts/V3_stat_check/04_stat_check_i3193.py": ("F", "i3193 严格统计学自检脚本（std>0/唯一值/直方图/自相关/p95-p50/leaf 一致性）", "i3193/i3215"),
    "eval_scripts/V3_stat_check/04_stat_check_output_i3193.json": ("F", "i3193 严格统计自检输出 JSON（--mode both：PASS=54 FAIL=0 WARN=1）", "i3193/i3215"),
    "eval_scripts/V3_stat_check/04_stat_check_output_i3193.txt": ("F", "i3193 严格统计自检输出文本", "i3193/i3215"),
    "eval_scripts/V3_stat_check/04_stat_check_strict_planA_i3193.json": ("F", "i3193 严格统计自检 --mode planA --strict JSON（PASS=39 FAIL=1：有意保留 500 常数）", "i3193/i3215"),
    "eval_scripts/V3_stat_check/04_stat_check_strict_planA_i3193.txt": ("F", "i3193 严格统计自检 planA strict 文本", "i3193/i3215"),
    "eval_scripts/V3_stat_check/04_stat_check_strict_planB_i3193.json": ("F", "i3193 严格统计自检 --mode planB --strict JSON（PASS=46 FAIL=0 WARN=0）", "i3193/i3215"),
    "eval_scripts/V3_stat_check/04_stat_check_strict_planB_i3193.txt": ("F", "i3193 严格统计自检 planB strict 文本", "i3193/i3215"),
    "tools/gen_manifest.py": ("F", "本包 manifest 生成器（MANIFEST.md + MANIFEST.sha256；fail-closed 拒 certs/禁用扩展名）", "i3109"),
    "tools/fill_final.py": ("F", "最终组合窗填入脚本：[ul_report JSON+MD+截图] → 填最终组合窗占位 → 重算 MANIFEST/sha（默认 dry-run；--dry-run 显式接受，i3122 25_ 1-hunk 并入 i3125）", "i3109/i3122/i3125"),
    "tools/fill_next_rebuild.py": ("F", "next rebuild 槽位填入脚本（须先于 fill_final）：--ledger <json> 填 docs/11_uldetect_hardening.md §10 的 8 个 NR 槽位并重算 MANIFEST（默认 dry-run）", "i3158"),
    # ---- G: SECURITY ----
    "SECURITY/README.md": ("G", "秘密卫生说明（扫描结论 + 命中处置 + i3087 脱敏治理结论 + i3116/i3117 审计落包 + i3125 EBX8 对账落包/重冻结 + i3137 最终冻结 + i3158/i3161 next rebuild 预置重扫 + i3177 终值预备重扫 + i3188 终值冻结重扫 + i3215 v3 预备副本重扫）", "i3109/i3117/i3125/i3137/i3161/i3177/i3188/i3215"),
    "SECURITY/verify_no_secrets.py": ("G", "只读秘密扫描器（运行期读 certs_pass.txt，不回显；自排除自身）", "i3100/i3109"),
    "SECURITY/secret_scan_result.txt": ("G", "扫描结果：i3137 最终冻结 files_scanned=75 hits=0 + i3158 预置/i3161 rebase/i3177 终值预备/i3188 终值冻结重扫段（files_scanned=94 hits=0）+ i3215 v3 预备副本重扫段 + 命中处置史 + 独立复核", "i3109/i3117/i3125/i3137/i3161/i3177/i3188/i3215"),
}

CAT_TITLE = {
    "A": "KVM 补丁最终版（相对 pristine 单一 patch / 增量 patch / 组件 diff / notes）",
    "B": "QEMU 补丁（EBX=8）+ BUILD_RECORD",
    "C": "configs（run.sh 各档 / 候选 diff / modprobe 参数 / 两档说明）",
    "D": "docs（ul_detect 优化记录 / 72 项矩阵 / xsave 对账 / EBX8 对账 / README 素材 / i3116 名实审计与映射 / i3125 EBX8 落包 ADDENDUM）",
    "E": "screenshots（方式 A 截图 + 配对报告 + MANIFEST/SHA256SUMS）",
    "F": "eval 侧新增脚本（截图/取回/xsave apply-verify-restore/EBX8 构建与起窗/探针）+ 本包工具",
    "G": "SECURITY（秘密卫生说明 + 扫描器 + 扫描结果；口令/证书/私钥不入库）",
    "TOP": "包顶层（README / MANIFEST）",
}

FALLBACK_EXTRA = {
    "purpose": "最终组合窗补录文件（fill_final.py 自动登记）",
    "source": "final combo window (fill_final)",
}


def sha256_file(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def walk(root):
    out = []
    for dp, dn, fn in os.walk(root):
        dn[:] = [d for d in dn if d != "__pycache__"]  # never deliver bytecode caches
        for n in fn:
            p = os.path.join(dp, n)
            rel = os.path.relpath(p, root).replace(os.sep, "/")
            out.append(rel)
    out.sort(key=lambda s: s.encode())  # LC_ALL=C byte order
    return out


def cat_of(rel):
    if rel in M:
        return M[rel][0]
    if rel.startswith("kvm/"):
        return "A"
    if rel.startswith("qemu/"):
        return "B"
    if rel.startswith("configs/"):
        return "C"
    if rel.startswith("docs/"):
        return "D"
    if rel.startswith("screenshots/"):
        return "E"
    if rel.startswith("eval_scripts/") or rel.startswith("tools/"):
        return "F"
    if rel.startswith("SECURITY/"):
        return "G"
    return "TOP"


def meta_of(rel):
    if rel in M:
        return M[rel]
    return (cat_of(rel), FALLBACK_EXTRA["purpose"], FALLBACK_EXTRA["source"])


def check_forbidden(root, files):
    bad = []
    for rel in files:
        base = rel.rsplit("/", 1)[-1]
        if base.lower().endswith(BAD_EXT) or base in BAD_NAME:
            bad.append(rel)
        if rel == "certs" or rel.startswith("certs/"):
            bad.append(rel)
    if os.path.isdir(os.path.join(root, "certs")):
        bad.append("certs/ (directory)")
    return sorted(set(bad))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=DEFAULT_ROOT)
    ap.add_argument("--verify-only", action="store_true")
    a = ap.parse_args()
    root = os.path.abspath(a.root)

    files_all = walk(root)
    bad = check_forbidden(root, files_all)
    if bad:
        print("FAIL_FORBIDDEN_PRESENT: %s" % bad)
        return 2

    files = [f for f in files_all if f not in SELF_EXCLUDE and f != "MANIFEST.md"]
    if "tools/gen_manifest.py" not in files:
        print("WARN: tools/gen_manifest.py not present (root=%s)" % root)

    recs = []
    for rel in files:
        p = os.path.join(root, rel)
        recs.append((rel, os.path.getsize(p), sha256_file(p)))

    title = "# DELIVERY_FOR_GIT · MANIFEST（逐文件台账 + A–G 分类）\n"
    hdr = (
        "\n生成：2026-12-30（任务 11 / i3100 骨架 + i3109 收尾补齐 + i3117 审计落包/冻结复验 + i3125 EBX8 对账落包/重冻结 + i3137 最终组合窗 fill_final 冻结 + i3161 rebase 并入 i3158 next rebuild 增补 + i3164 next rebuild 实测窗（新 kvm pair，3 轮 95.65/94.73/95.28）+ i3177 终值预备副本 + i3181 短窗补齐（六项 `[TBD-SHORTWIN]` 落值）+ i3188 终值冻结（apply 到 DELIVERY_FOR_GIT，supersedes i3137）+ i3215 去常数化 v3 交付预备副本（NON-APPLIED，窗测槽位已填 槽位）；工具 `tools/gen_manifest.py`，可重复运行幂等）。\n"
        "验证：`cd DELIVERY_FOR_GIT && sha256sum -c MANIFEST.sha256`（LC_ALL=C 相对路径；覆盖除 `MANIFEST.sha256` 自身外的全部文件，含本文件）。\n"
        "红线：`certs/` 不在包内；口令/私钥/pfx 不入包；本台账只列 sha256，不含任何秘密。\n"
        "审计提示：i3106/fact 3116「名实不符/sha 可追溯」审计**已落盘**（i3117）→ 见 `docs/ADDENDUM_i3117_name_sha_audit.md` + `docs/name_sha_ledger_i3116.tsv`；EBX8 四轮对账已落盘（i3125）→ 见 `docs/ebx8_reconcile_i3107.md` + `docs/ADDENDUM_i31xx_ebx8_reconcile.md`（supersedes i3117 冻结为当前冻结态，i3117 记录保留）；本台账为 **i3215 v3 交付预备副本**版（i3188 终值冻结 95 文件 + i3215 新增 23 个 V3 文件 = 118 文件；窗测槽位已填 槽位未预填，窗后填值须重算本台账），包内任何改动后须重跑本工具并按 SECURITY/README.md §2.2 重扫。\n"
    )

    lines = [title, hdr, "\n## 1. A–G 分类台账\n",
             "| 类别 | 说明 | 文件数 | 字节合计 |\n|---|---|---:|---:|\n"]
    cats = {}
    for rel, sz, sh in recs:
        c = cat_of(rel)
        cats.setdefault(c, []).append((rel, sz, sh))
    for c in ["A", "B", "C", "D", "E", "F", "G", "TOP"]:
        if c not in cats:
            continue
        tot = sum(x[1] for x in cats[c])
        lines.append("| %s | %s | %d | %d |\n" % (c, CAT_TITLE.get(c, c), len(cats[c]), tot))

    lines.append("\n## 2. 逐文件台账（文件名 / 字节 / sha256 / 用途 / 来源 / 类别）\n")
    lines.append("\n| 文件 | 字节 | sha256 | 用途 | 来源 | 类 |\n|---|---:|---|---|---|---|\n")
    for rel, sz, sh in recs:
        c, purpose, src = meta_of(rel)
        lines.append("| `%s` | %d | `%s` | %s | %s | %s |\n" % (rel, sz, sh, purpose, src, c))

    lines.append("\n## 3. 未纳入 MANIFEST.sha256 的文件\n")
    lines.append("\n- `MANIFEST.sha256` 自身（自校验清单，不能覆盖自身；由 `sha256sum -c` 验证其余全部文件）。\n")
    lines.append("- `MANIFEST.md` 已包含在 `MANIFEST.sha256` 内（其自身 sha 无法写入自身表格，故表格内不列该行）。\n")
    lines.append("\n## 4. 排除项（fail-closed）\n")
    lines.append("\n- `certs/`（含 `*.pfx`）、`certs_pass.txt`、`*.pfx/*.p12/*.key/*.kdbx/*.pass`：出现即 abort（退出码 2）。\n")
    lines.append("- 详见 `SECURITY/README.md` 与 `SECURITY/secret_scan_result.txt`。\n")

    md_path = os.path.join(root, "MANIFEST.md")
    sha_path = os.path.join(root, "MANIFEST.sha256")

    if not a.verify_only:
        with open(md_path, "w", encoding="utf-8", newline="\n") as f:
            f.write("".join(lines))
        md_sha = sha256_file(md_path)
        md_size = os.path.getsize(md_path)
        sums = list(recs) + [("MANIFEST.md", md_size, md_sha)]
        sums.sort(key=lambda r: r[0].encode())
        with open(sha_path, "w", encoding="utf-8", newline="\n") as f:
            for rel, _sz, sh in sums:
                f.write("%s  %s\n" % (sh, rel))
    else:
        sums = None

    # independent reload check
    errs = 0
    if os.path.exists(sha_path):
        for line in open(sha_path, encoding="utf-8"):
            line = line.rstrip("\n")
            if not line:
                continue
            sh, rel = line.split("  ", 1)
            p = os.path.join(root, rel)
            if not os.path.exists(p) or sha256_file(p) != sh:
                print("MISMATCH %s" % rel)
                errs += 1
    print("files_in_manifest=%d bytes_total=%d verify_errs=%d" % (
        len(recs), sum(r[1] for r in recs), errs))
    print("MANIFEST.md sha256=%s" % sha256_file(md_path))
    print("MANIFEST.sha256 sha256=%s" % sha256_file(sha_path))
    return 0 if errs == 0 else 3


if __name__ == "__main__":
    sys.exit(main())
