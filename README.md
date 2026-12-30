# RAYAI VFIO Stack — Ubuntu 26.04 + KVM/QEMU GPU Passthrough, Devirtualization & Nested Virtualization

一套完整、可复现的 KVM/QEMU 单卡 GPU 直通 + 去虚拟化（反检测）+ 嵌套虚拟化 栈，含全部补丁、配置、Windows 客机脚本与自动化验收工具。

## 已验证结果（2026-12-30，Ubuntu 26.04.1 / kernel 7.0.0-48-generic / Xeon E5-2673 v4 / GTX 1660）

| 里程碑 | 结果 |
|---|---|
| GPU 直通（vfio-pci 4 功能 + OVMF + Win11） | PASS：4×`10de:2184/1aeb/1aec/1aed` code0、nvidia-smi 621.47 / 6144 MiB、CUDA 8 MiB 校验 0 mismatch |
| 去虚拟化 A 档（Westmere-v2 L5630 身份） | **EVAL_OVERALL=PASS**：103 PASS / 0 WARN / 0 FAIL / 0 TBD |
| 嵌套虚拟化 B 档（Broadwell-v2 i7-5775C +vmx） | **窗口 PASS**：75 PASS / 0 FAIL / 0 WARN / 0 TBD（+13 RECORD），`VMX_IDENTITY` 28/0、WSL2 5/0、Hyper-V 7/0 |
| CPU 性能（539） | met（A 档 CB-4 + 等价比值口径） |
| A+ 档（去虚拟化 + VT 可见） | `Westmere-v2 +vmx`（Hyper-V 关）：vmpcheck/pafish/hvdet 同 A 档 PASS；nohv33 仅 `vmx_detected_2` FAIL（VT-x 可见，真机开 VT 同样触发，见 docs/10） |

去虚拟化 A 档实测明细（evaluator `47e5bf27…`，证据 `window23`）：
- `nohv33` 28 PASS / 0 FAIL / 2 SKIP；`tail_g_t3=204`（阈值 1..500）
- `pafish64` 52 OK / 6 TRACED / 0 FAIL（rdtsc 两行 OK）
- `hvdet64` 3/4（`Profiling CPUID against FYL2XP1` 属历史基线命中，evaluator `passed_detected` 合约通过）
- `al-khaser` 235 GOOD / 3 BAD（均属历史基线：Hyper-V driver objects、mouse movement、lack of user input；RDTSC Locky=GOOD）
- `vmpcheck_p1` IsProtected=1 / IsVM=0 / IsDebugger=0
- CPU-Z 身份：sig `0x000206C2`（family 6 model 44 stepping 2）、maxleaf 0xB、brand L5630、无 hypervisor bit、无 VMX bit
- GPU 回归 9/9 PASS

嵌套 B 档实测明细（`w3_1409_20261230-054047`）：`final_judge` CORE=PASS RESIDUAL=PASS GPU=PASS FIVE_TOOL=RECORD_ONLY；`cpuid_vmx_bit_1=1`、`hv_bit_0=0`、sig `0x00040671`、brand i7-5775C；WSL2 `uname …microsoft-standard-WSL2 6.18.58.1` 且 `W3_WSL_VMX_IN_L2=True`；Hyper-V 嵌套 VM `VMSTATE_RUNNING=True`。

## 目标硬件（参考机）

| 项 | 值 |
|---|---|
| CPU | Intel Xeon E5-2673 v4 @ 2.30GHz（20C/40T，Broadwell-EP） |
| RAM | 61 GiB |
| OS | Ubuntu 26.04.1 LTS（Resolute Raccoon），kernel `7.0.0-48-generic` |
| GPU | NVIDIA GeForce GTX 1660 (TU116) 6GB，`03:00.0` `10de:2184`（+ `.1` 1aeb / `.2` 1aec / `.3` 1aed），IOMMU group 46 |
| 宿主机 NVIDIA 驱动 | `nvidia-driver-620-open` 620.73.04（GPU 开机即绑 vfio-pci，故宿主机 nvidia-smi 不可用属正常） |
| 私有 QEMU | 10.2.1 + 6+1 补丁，sha256 `1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3` |
| 定制 KVM | Ubuntu 7.0.0-48 KVM + nohv 补丁（`kvm.ko` srcversion `95F9EB6F1AC8658C1FB9B0D`，`kvm-intel.ko` `A8848F68381F10857E4A510`） |
| 客机 | Windows 11 + NVIDIA 621.47 驱动；A 档去虚拟化 / B 档启用 Hyper-V + WSL2（wsl 3.0.5.0 + Ubuntu noble rootfs） |

## 仓库结构

```
README.md                        本文件
docs/                            安装、构建、复现、验收文档（01–10）
patches/kvm/                     linux-7.0.0-48-nohv-dvfio.patch（872 行，8 文件）+ 构建适配
patches/qemu/10.2.1/             P0–P5 补丁 + optional P6/P7 + verify/ 构建清单
configs/                         run_a_westmere_type7.sh (0ccc68fe) / run_b_nested.sh (e8eb5cf5)
                                 run_aplus_westmere_vmx.sh (b954ca1d, +vmx + 联网修复)
                                 modprobe.d/99-kvm-nohv-locky.conf / kernel-7.0.0-48.config
assets/smbios/                   26 个 SMBIOS blob + 4 个 type7 cache blob（Westmere L5630 真值）
eval/w1_a/                       A 档 evaluator (47e5bf27) + 采集脚本 + 五个工具 wrapper ps1
eval/w3/                         B 档 evaluator/gates/judge/executor/看门狗
guest/                           autounattend.xml + WSL/Hyper-V/VMX 验证脚本 + 注册表清理脚本
scripts/                         构建、安装、回滚、vfio 绑定、看门狗/QMP 辅助
```

## 快速开始（详见 docs/09_reproduce_step_by_step.md）

1. **宿主机准备**：Ubuntu 26.04.1 + kernel 7.0.0-48-generic；装 gcc 15 / meson / ninja / python3 / zstd / OVMF / swtpm；`nvidia-driver-620-open`。
2. **GPU 绑 vfio-pci**：`sudo bash scripts/bind_vfio.sh`（ids `10de:2184,10de:1aeb,10de:1aec,10de:1aed`，重建 initramfs 后重启）。
3. **编译 KVM 补丁模块**：`KSRC=/path/to/linux-7.0.0 bash scripts/build_kvm_modules.sh`；然后 `KVM_KO=… KVM_INTEL_KO=… sudo bash scripts/install_kvm_modules.sh`（含 modprobe 参数与备份/回滚）。
4. **编译私有 QEMU 10.2.1**：`QEMU_SRC=/path/to/qemu-10.2.1 APPLY_DEBIAN_DS_PATCHES=1 bash scripts/build_qemu_10.2.1.sh`。
5. **准备客机与工作副本**：建 Win11 盘（OVMF + `guest/answer/autounattend.xml`）；按 `docs/06_windows_guest.md` 装驱动/工具；在工作副本目录放入 `run.sh`、`vars.fd`、`system.qcow2`、`tpm/`、`smbios_blobs/`、`smbios_type7/`、`baseline/`，按 `configs/README.md` 替换本机路径。
6. **验收**：A 档用 `eval/w1_a/evaluator_combo_cb4_identity.py`，B 档用 `eval/w3/accept_stateB_w3_541n.draft.py` + `w3_b_gates.py`（详见 `docs/08_verify_and_evidence.md`）。

## 重要说明

- 原 `run.sh` 的 `-netdev user,…,restrict=on` 会阻断客机外网；A+ 配置已改为 `ipv6=off`（详见 docs/10）。
- 所有 VNC(5901)/RDP(33389)/WinRM(45987) 端口只监听 `127.0.0.1`（QEMU `hostfwd` 仅绑定本地），需经 SSH 隧道访问；**不要**把客机网络暴露到公网。
- `guest/answer/autounattend.xml` 里的 `rayai` / `Rayai2026` 是实验默认口令，仅用于离线复现环境，请自行修改。
- 五个第三方检测工具（nohv33、pafish64、hvdet64、al-khaser、vmpcheck_p1）及其余工具（CPU-Z、Coreinfo）不在仓库中，需按 `docs/08_verify_and_evidence.md` 的清单放置到客机 `C:\Users\rayai\hv\`（文件名见 `eval/w1_a/collect/tools/*.ps1`）。
- 本仓库为私有工程复现包：不含任何线上凭证、SSH key、FRP/隧道配置或授权文档。
