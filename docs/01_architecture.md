# 01 · 架构总览

```
┌─────────────────────────────────────────────────────────────────────┐
│ Host: Ubuntu 26.04.1 LTS · kernel 7.0.0-48-generic · Xeon E5-2673 v4 │
│      61 GiB RAM · GTX 1660 (03:00.0-.3, IOMMU group 46)               │
│                                                                       │
│  ┌─────────────────────────── 宿主机内核层 ─────────────────────────┐ │
│  │ kvm.ko + kvm-intel.ko（7.0.0-48 + nohv 反检测补丁）              │ │
│  │   nohv_tf_dbfix / nohv_desc_trap / nohv_hpet                      │ │
│  │   RDTSC clamp gate 120000 + rule1..rule4(cap 200) + Locky 参数     │ │
│  │   CPUID rewind 自适应（FALLBACK=150, x∈[0,500], P_LO=100,P_HI=1500）│ │
│  │ vfio-pci 绑定 group 46 的 4 个 10de 设备                          │ │
│  └──────────────────────────────────────────────────────────────────┘ │
│                              │                                         │
│  ┌─────────────────────── 私有 QEMU 10.2.1 ────────────────────────┐ │
│  │ P0 SPCR / P1 thermalzone / P2 WAET+FACP+PNP+WSMT                 │ │
│  │ P3 SMBIOS C1+D3 / P4 pci_vendor 1b36→8086 / P5 CPUID.6 ECX=1     │ │
│  │ （optional P6 MSR0x17 platform / P7 Broadwell-C cache）          │ │
│  │ 机器 pc-q35-10.2,accel=kvm,smm=on,vmport=off                     │ │
│  │ 45× -smbios（A 档 41 内联 + 4 个 type7 blob）                     │ │
│  │ OVMF 4M + swtpm2 + 4× vfio-pci + e1000e(slirp hostfwd) + TPM     │ │
│  └──────────────────────────────────────────────────────────────────┘ │
│                              │                                         │
│  ┌────────────────────── Windows 11 客机 ───────────────────────────┐ │
│  │ A 档（去虚拟化，Westmere-v2/L5630，-vmx）→ 5 工具检测基线 PASS    │ │
│  │ B 档（嵌套虚拟化，Broadwell-v2/i7-5775C，+vmx）                   │ │
│  │     Hyper-V + WSL2（VMX 透传 / 二层 L2 内再跑 VMX）              │ │
│  │ NVIDIA 621.47 驱动 + CUDA；VNC 127.0.0.1:5901 / WinRM :45987     │ │
│  └──────────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────┘
```

## 两档互补

| | A 档（去虚拟化 / 主交付） | B 档（嵌套虚拟化） |
|---|---|---|
| 目的 | 让客机内的反虚拟化检测（五工具 + CPU-Z + systeminfo）全部通过 | 让客机内可见 VT-x 并能跑 WSL2 与 Hyper-V 嵌套 VM |
| `-cpu` | `Westmere-v2` + 42 个特性 token、model=44 stepping=2、`L5630` model-id | `Broadwell-v2` + `+vmx`、model=71 stepping=1、`i7-5775C` |
| 身份/SMBIOS | 2010 年代：ASUS Z8NA-D6 / AMI 0702 05/12/2011 / Samsung M393B2G70BH0-YH9 1333 | 2015 年代：Z97-A / DDR3-1600 / 2015 BIOS |
| run.sh | `configs/run_a_westmere_type7.sh`（sha256 `0ccc68fe…`） | `configs/run_b_nested.sh`（sha256 `e8eb5cf5…`） |
| 结论 | evaluator PASS 103 / 0 / 0 / 0 | final_judge 75 PASS / 0 FAIL / 0 WARN / 0 TBD |

## 目录与角色

- `patches/kvm/linux-7.0.0-48-nohv-dvfio.patch`：KVM 层全部改动（8 文件 / 872 行 / +657 行），可 `patch -p1` 打在原版 Ubuntu linux-7.0.0 源码上。
- `patches/qemu/10.2.1/`：QEMU 层补丁；`optional/` 里 P6/P7 为 CPU-Z 身份调优（最终 A 档未启用）。
- `assets/smbios/`：SMBIOS blob（26 个 + type7 4 个），供 `-smbios file=` 引用。
- `configs/`：两档 `run.sh` 原始件、modprobe 参数、内核 `.config`。
- `eval/`：A/B 两档的 evaluator、采集脚本、门禁、看门狗。
- `guest/`：Windows 无人值守应答 + 客体脚本（WSL/Hyper-V 安装验证、VMX 工具、注册表清理）。
- `scripts/`：构建/安装/回滚/vfio 绑定/辅助。
