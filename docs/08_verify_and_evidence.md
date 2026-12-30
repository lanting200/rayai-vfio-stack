# 08 · 验收与证据（Evaluator / 五工具 / 结果）

## 1. 五工具与采集

| 工具 | 客机可执行文件（`C:\Users\rayai\hv\`） | w1r2 wrapper（`eval/w1_a/collect/tools/`） |
|---|---|---|
| nohv33 | `nohv33.exe` | `i630_tool_nohv.ps1` |
| pafish64 | `pafish64.exe` | `i630_tool_pafish.ps1` |
| hvdet64 | `hvdetect64.exe` | `i630_tool_hvdet.ps1` |
| al-khaser | `al-khaser_x64.exe` | `i630_tool_alk.ps1` |
| vmpcheck | `vmpcheck_p1.exe` | `i630_tool_vmp.ps1` |
| CPU-Z / Coreinfo | `cpuz_x64.exe`、`Coreinfo64.exe` | 由 guest 采集 ps1 驱动 |

采集链（A 档）：
- `eval/w1_a/collect/collect_stateA_541n_r4_i2469.sh` / `guest_collect_stateA_541n.ps1`：通过 WinRM 在客机里依次跑五工具 + CPU-Z/coreinfo/systeminfo，落盘 `evidence/five_tool/StateA_*.out` 与 `evidence/nested/StateA/vmx/*`。
- 工具 wrapper 处理了 stdin EOF 问题（pafish/hvdet/al-khaser 会读 stdin，需重定向空文件）。
- **W1 evaluator**：`eval/w1_a/evaluator_combo_cb4_identity.py`（sha256 `47e5bf27d8d29d21742188c3e46ace3cf7311cd9af94fcf61e2d1ce34a15383d`）
  - 输入 `--ev <evidence dir>`，输出 `eval_result.json`，退出码 0=PASS。
  - 参考机调用：`python3 evaluator_combo_cb4_identity.py --ev <evidence> --write --json-out <evidence>/eval_result.json --tier XSAVE_EXPOSED --expected-sig 000206c2`

## 2. A 档（1408）最终验收结果（reference，window23）

```
EVAL_OVERALL=PASS
EVAL_COUNTS PASS=103 WARN=0 FAIL=0 TBD=0 RECORD=0
evidence/SHA256SUMS: 79/79 OK
```
关键分段：
- nohv33 `28 PASS / 0 FAIL / 2 SKIP`；`tail_g_t3=204`（1..500）；`tail_g_t1=500`
- pafish64 `OK=52 TRACED=6 FAIL=0`，两条 rdtsc 行 OK
- hvdet64 3/4（`Profiling CPUID against FYL2XP1` = passed_detected 合约通过）
- al-khaser `235 GOOD / 3 BAD`（Hyper-V driver objects、mouse movement、lack of user input；
  evaluator allowlist 覆盖，`al_khaser_new_bad=0`；`RDTSC Locky trick`=GOOD）
- vmpcheck `IsProtected=1 / IsVM=0 / IsDebugger=0`
- cpu_identity 29/29：`cpuid_signature=0x000206C2`、hypervisor_bit=0、vmx_bit=0、
  max_basic_leaf=0xB、brand=L5630、CPU-Z/type4 等
- GPU：`4×10de code=0`、nvidia-smi `GTX1660 621.47 6144 MiB`、CUDA `checked=8388608 mismatches=0`
- residual / baseline `original.sha256` 全部 PASS

## 3. B 档（1409）最终验收结果（reference，attempt4f）

```
OUT=…/w3_1409_20261230-054047
EXECUTOR_RESULT.txt: RESULT=PASS EXIT_CODE=0 JUDGE_RC=0
gates/final_judge.txt: CORE_STATUS=PASS RESIDUAL=PASS FIVE_TOOL=RECORD_ONLY GPU=PASS
                       I541N_WINDOW_RESULT=PASS  PASS=75 FAIL=0 WARN=0 TBD=0 RECORD=13
gates/vmx.txt: VMX_IDENTITY=PASS 28/0
gates/wsl.txt: WSL2=PASS 5/0 (uname …microsoft-standard-WSL2 6.18.58.1; W3_WSL_VMX_IN_L2=True)
gates/hyperv.txt: HYPERV=PASS 7/0 (VMSTATE_RUNNING=True; HAS_CONSOLE_TTYS0=True)
```
- B 档 evaluator：`eval/w3/accept_stateB_w3_541n.draft.py`（sha256 `3535bcc2…`）
- 门禁：`eval/w3/w3_b_gates.py`（`f0c173a6…`）
- judge：`eval/w3/w3_b_judge.py`（`db2bdd4e…`）
- 窗口编排：`eval/w3/w3_b_window_exec.sh`（b3d4ef91…/2065L 或后续）+ `window23_wallclock_watchdog_i2871.sh`（90 分钟硬收窗）
- 证据目录结构（参考）：`w3_1409_…/{logs,evidence,gates,out,staging}`，`evidence/RESULT_541N_WINDOW.txt` 为契约字段，`gates/final_judge.{txt,json}` 为终判。

## 4. 证伪过的中间方案（供后来者避坑）

| 方案 | 结果 |
|---|---|
| `kvm_nohv_cpuid_rewind` clamp 到 `[480,500]`（候选 D） | `timing_detected_3` 的 `g_t3` 变 **−270**（elapsed≈210–230 < 480）→ FAIL |
| `P_LO` 300→150 / `FALLBACK` 150 但未收 `x`（候选 E） | 仿真仅 27%；实测导致 guest 时钟停摆、CPU-Z 卡死（window22 卡死 3h） |
| 只改 `nohv_locky_MIN` | MIN 4000/3000/2000 全部仍 BAD（d3 最大 2702 < 5000，rule3 够不到 FLOOR） |
| 只改 `nohv_locky_B` | 同上，无解 |
| 选型结论（最终） | 候选 F（`P_LO=100, P_HI=1500, FALLBACK=150, X_MAX=500`，`x=pre>250?pre-250:0`）+ rule4 cap `200` + Locky 参数 `B=3000/SLOPE=200/MIN=2300/FLOOR=5000` |

## 5. 复跑验收的实用命令

```bash
# 检查 live 模块与参数
cat /sys/module/kvm/srcversion; echo; cat /sys/module/kvm_intel/srcversion; echo
for p in nohv_locky_B nohv_locky_SLOPE nohv_locky_MIN nohv_locky_FLOOR nohv_tf_dbfix nohv_rewind_adaptive nested; do
  echo "$p=$(cat /sys/module/kvm_intel/parameters/$p)"; done
# 仅评估已有证据（无副作用）
python3 eval/w1_a/evaluator_combo_cb4_identity.py --ev <window>/evidence --tier XSAVE_EXPOSED --expected-sig 000206c2
```
