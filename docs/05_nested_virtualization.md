# 05 · 嵌套虚拟化（B 档 / Nested Virtualization，1409）

目标：在同一 GPU 直通栈上，让 Win11 客机**看到 VT-x（VMX）**并实际运行：
1. `Win32_Processor`/`systeminfo`/Coreinfo/CPU-Z 均显示虚拟化可用、VMX 标志位存在；
2. **WSL2** 能安装运行发行版并执行命令，且 `uname -r` 为 `…microsoft-standard-WSL2`；
3. **Hyper-V** 能创建并启动一个嵌套 Linux VM（Alpine 串口控制台出现 Linux 版本输出）；
4. 同时 GPU 直通、五工具基线不回归（`FIVE_TOOL=RECORD_ONLY` 允许嵌套档中 Hyper-V
   hypercall 导致的 `CPUID.1:ECX[31]` 记录项）。

## 1. B 档 `run.sh`：`configs/run_b_nested.sh`（sha256 `e8eb5cf5…`，168 行）

与 A 档同一宿主目录/同一基础盘结构，**唯一功能差异是 `-cpu`**：

```
CPU_MODEL="Broadwell-v2"
CPU_MODEL_ID="Intel(R) Core(TM) i7-5775C CPU @ 3.30GHz"
CPU_FEATURES="+vmx,+pdpe1gb,+tsc-adjust,+spec-ctrl,+stibp,+ssbd,-rtm,-hle,-smx,-dca,-invtsc,pmu=on"
```

- `+vmx`：把 VT-x 暴露给客机（KVM 的 nested VMX enabled：看 `/sys/module/kvm_intel/parameters/nested=Y`）。
- `kvm=off,-hypervisor` 保留：L1 启动时 hypervisor 位=0；开启 Hyper-V 后由 L1 自答
  `CPUID.1:ECX[31]=1` 与 leaf `0x40000000="Microsoft Hv"`（不可掩蔽，evaluator 记为 RECORD）。
- SMBIOS 身份沿用 2015 年代 i7-5775C / Z97-A / DDR3-1600 / 2015 BIOS（26 blob，无 type7）。
- 其他参数（`-machine pc-q35-10.2`、`-smp 8,cores=4,threads=2`、`-m 8G`、4×vfio-pci、
  OVMF、swtpm2、VNC/WinRM hostfwd）与 A 档相同。

## 2. 客机侧流程（B 档）

1. 确认宿主机 `/sys/module/kvm_intel/parameters/nested` == `Y`。
2. 用 B 档 `run.sh` 启动 Win11。
3. 客机内启用 Windows 功能并重启一次：
   - `Microsoft-Windows-Subsystem-Linux`、`VirtualMachinePlatform`、`Microsoft-Hyper-V-All`
     （`DISM /Online /Enable-Feature /FeatureName:… /NoRestart`）
   - `bcdedit /set hypervisorlaunchtype auto`
   - 重启（`shutdown /r /t 5`，或通过 QMP `system_reset`）后确认 `LastBootUpTime` 改变。
4. 安装 WSL2：
   - 离线包 `wsl.3.0.5.0.x64.msi`（367,788,032 B，sha256 `2313efc5…`）
   - 发行版 rootfs `ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz`（356,739,129 B，sha256 `8251e27f…`）
   - 安装后 `wsl --import Ubuntu … <rootfs>`，执行 `uname -r` 与 `lscpu | grep vmx`（L2 内应有 vmx）
5. Hyper-V 嵌套 VM：
   - 引导 ISO `alpine-virt-3.25.1-x86_64-serial.iso`（71,630,848 B，sha256 `44de5526…`）
   - 以 PowerShell 创建 Hyper-V Gen2 VM（8G 内的较小内存），启动并读取串口 `\\.\pipe\` 输出，
     期望看到 Linux 版本行与 `ttyS0` 控制台。
6. 验证脚本（本仓库）：
   - `guest/materials/02_guest_install_wsl_offline.ps1`（WSL 离线安装）
   - `guest/materials/03_guest_verify_vmx_tools.ps1`（systeminfo/Win32_Processor/Coreinfo/CPU-Z 输出采集）
   - `guest/materials/04_guest_verify_hyperv_nested.ps1`（Hyper-V 嵌套 VM 验证）
   - `eval/w3/guest_probe_stateB_w3_541n.draft.ps1`（B 档全量客体探针）
7. 验收：
   - `eval/w3/w3_b_gates.py`（VMX/WSL/Hyper-V 门）
   - `eval/w3/accept_stateB_w3_541n.draft.py`（evaluator `3535bcc2…`）
   - `eval/w3/w3_b_judge.py`（judge `db2bdd4e…`）
   - 编排：`eval/w3/w3_b_window_exec.sh` + `eval/w3/window23_wallclock_watchdog_i2871.sh`

## 3. 实测结果（2026-12-30 06:11 收窗，attempt4f）

`/var/lib/rayai/data/tasks/10/i2932/out/w3_1409_20261230-054047`：

- `EXECUTOR_RESULT.txt`：`RESULT=PASS EXIT_CODE=0 JUDGE_RC=0`，`LEAVE_INSTALLED=B_e8eb5cf5…`
- `gates/final_judge.txt`：`CORE_STATUS=PASS RESIDUAL=PASS FIVE_TOOL=RECORD_ONLY GPU=PASS`
  且 `I541N_WINDOW_RESULT=PASS`、`PASS=75 FAIL=0 WARN=0 TBD=0 RECORD=13`
- `vmx.txt`：`VMX_IDENTITY=PASS 28/0`（`cpuid_vmx_bit_1=1`、`hv_bit_0=0`、sig `0x00040671`、
  brand `i7-5775C`、type4 `178BFBFF00040671`、Coreinfo `VMX*`、CPU-Z VT-x）
- `wsl.txt`：`WSL2=PASS 5/0`（`uname …microsoft-standard-WSL2 6.18.58.1`、`W3_WSL_VMX_IN_L2=True`）
- `hyperv.txt`：`HYPERV=PASS 7/0`（`HAS_LINUX_VERSION=True`、`HAS_CONSOLE_TTYS0=True`、
  `VMSTATE_RUNNING=True`、`VERDICT=PASS`）

## 4. 备注：A 档 / B 档取舍

- A 档要 `-vmx` 且只用 Westmere-v2（vmpcheck 需要），B 档要 `+vmx` 且用 Broadwell-v2
  （VMX/EPT/VPID 真机语义）。两档通过同一 `run.sh` 模板切换，同一套补丁/模块不变。
- 若需在 B 档也跑 CPU-Z 身份项，可叠加 optional P6/P7 补丁（`patches/qemu/10.2.1/optional/`）。
