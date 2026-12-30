# eval_scripts · 窗口/构建/取数脚本（脱敏副本）

说明：以下脚本从任务 11 的 eval 侧工作目录原样拷贝（除文件名前的分组前缀外未改内容）。
**脚本内路径为原任务宿主环境路径**（如 `/var/lib/rayai/data/tasks/10/…`、`/root/vfio541-work-1815`、
`C:\Users\rayai\…`），操作者移植到自有环境时需自行替换路径；脚本不含任何口令、私钥、
pfx 或 WinRM 凭据（见 `../SECURITY/`）。

| 本包文件 | 原路径 | 用途（NON-APPLIED，无窗/无 VM 时才可执行写操作） |
|---|---|---|
| `01_guest_capture_ul.ps1` | `tasks/11/i3085/01_guest_capture_ul.ps1` | 方式 A 截图：guest 内 Win32 找 ul_detect 控制台窗口 + `CopyFromScreen`，存 `C:\Users\rayai\Desktop\reports\ul_final_YYYYMMDD_HHMMSS.png`，打印 SHA256/TOTAL/GRADE；`-Attach`/`-Launch` 两模式，拒绝 session0 |
| `02_host_qmp_screendump.sh` | `tasks/11/i3085/02_host_qmp_screendump.sh` | 方式 B 兜底：宿主 QMP `screendump`（只读、校验 GUARD/唯一 qemu、PPM→PNG），不启停 qemu |
| `03_pickup_and_manifest.sh` | `tasks/11/i3085/03_pickup_and_manifest.sh` | 取回 guest PNG → `screenshots/`，生成 `MANIFEST.md`（≥8 项扣分/差异 + 轮次配对）+ `SHA256SUMS` |
| `xsave_02_apply_runsh_xsave_root.sh` | `tasks/11/i3024/02_apply_runsh_xsave_root.sh` | root：校验 run.sh 62a7c46f → 备份 → apply 2-hunk → 校验 88a8ab92；窗/VM 在跑则拒绝 |
| `xsave_03_verify_runsh_state.sh` | `tasks/11/i3024/03_verify_runsh_state.sh` | 只读校验 run.sh sha / token / 窗状态 |
| `xsave_04_restore_official_runsh_root.sh` | `tasks/11/i3024/04_restore_official_runsh_root.sh` | root：从备份或 patch -R 还原回 62a7c46f |
| `ebx8_01_build_private_qemu_ebx8.sh` | `tasks/11/i3068/01_build_private_qemu_ebx8.sh` | root：无窗 guard 检查 → 备份 cpu.c → apply `nohv_cpuid1_ebx_lp8.diff` → `ninja -j16 qemu-system-x86_64` → install 到新目录 `private_ebx8/`（不覆盖锚点 1007a416）→ BUILD_RECORD |
| `ebx8_02_revert_build_ebx8.sh` | `tasks/11/i3068/02_revert_build_ebx8.sh` | root：恢复 cpu.c 备份/反向 patch → 重编回锚点 1007a416（`--quarantine-new` 可移走 private_ebx8） |
| `ebx8_03_open_window_root_fixed.sh` | `tasks/11/i3078/03b_open_window_ebx8_root_fixed.sh`（= i3095 修正版，sha `441accae…`） | root：在 root 上下文 `export QEMU_BIN/QEMU_BIN_SHA256` → 调官方 run.sh 62a7c46f（不改）→ arm watchdog → 校验 `/proc/<pid>/exe == private_ebx8` 且 sha==NEW，否则 FAIL_EXE_MISMATCH 收窗。修正了 i3068/03 的 `ENV_HITS` 计数 bug（见 `../qemu/ENV_HITS_FIX.patch`） |
| `ebx8_04_verify_state.sh` | `tasks/11/i3068/04_verify_state.sh` | 只读快照/校验（GUARD、进程、sha、双锁、vfio） |
| `ebx8_07_cpuid_probe.ps1` | `tasks/11/i3068/07_cpuid_probe_ebx8.ps1` | guest 内 cpuid_probe：核 leaf1 EBX bits23:16=0x08、LOW24=0x080800、leaf0xB sub1 EBX=0x24、0x80000008 ECX=0x6023 |

对应配置 diff：`../configs/`；补丁说明：`../kvm/KVM_PATCH_NOTES.md`、`../qemu/QEMU_PATCH_NOTES.md`。

## V3（i3215 去常数化预备，NON-APPLIED）

| 本包文件 | 原路径 | 用途 |
|---|---|---|
| `V3_evaluator_47e5bf27-range.py` | `tasks/11/i3200/evaluator_47e5bf27-range.py`（sha `6770c7ca…`） | A 档 evaluator 修订副本：仅 `nohv33:tail_g_t1 == 500` → `1 ≤ g_t1 ≤ 500`（1 hunk）；PlanB 窗（`nohv_deconst_rdtsc_single=1`）必须用它重评；旧 `47e5bf27` 仅 PlanA |
| `V3_evaluator_47e5bf27_range.diff` | `tasks/11/i3200/01_evaluator_47e5bf27_range.diff`（sha `0c0994db…`） | 上述 1-hunk diff（−2 +2） |
| `V3_evaluator_47e5bf27_orig_ARCHIVE.py` | `tasks/11/i3200/evaluator_47e5bf27_orig_ARCHIVE.py`（sha `47e5bf27…`） | 旧 evaluator 原件留档（不改） |
| `V3_EVALUATOR_RANGE_NOTES.md` | 本副本新写 | evaluator 修订说明：身份、1-hunk 内容、apply↔reverse 自验、双版本离线判定、pin 影响 |
| `V3_stat_check/` | `tasks/11/i3193/`（逐字节副本） | 去常数化参数域仿真（`03_sim_deconst_i3193.py`）与严格统计学自检（`04_stat_check_i3193.py`）脚本 + 输出 + `README.md` |

配套：KVM 合流 patch 与参数口径见 `../kvm/V3_DECONST_*`；窗测 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` 槽位见 `../docs/V3_WINDOW_TBD_CHECKLIST.md`。
