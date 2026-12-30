# 04 · 去虚拟化（A 档 / Devirtualization，1408）

目标：在同一 GPU 直通栈上隐藏 hypervisor/VM 指纹，使五工具反检测基线全部通过
（`nohv33` 28P/0F/2S、`pafish64` 0 FAIL、`hvdet64` 3/4、`vmpcheck_p1` IsProtected=1/IsVM=0、
`al-khaser` 无新增 BAD、CPU-Z 身份自洽、GPU 不回归）。

## 1. 三层改动总览

| 层 | 内容 | 位置 |
|---|---|---|
| KVM 内核模块 | nohv 反检测补丁：RDTSC 重写/回卷、CPUID 回卷、PMU 合成、HPET、#DB/TF 修正、descriptor trap | `patches/kvm/linux-7.0.0-48-nohv-dvfio.patch` |
| QEMU 10.2.1 用户态 | ACPI/SMBIOS 细节、PCI vendor 伪装、CPUID.6 ECX 等 | `patches/qemu/10.2.1/P0..P5` |
| 客机内 | 身份/时序一致性、清除旧注册表残留、关闭 Hyper-V 启动 | `guest/cleanup/*` + `configs/run_a_*.sh` |

## 2. KVM 补丁（linux-7.0.0-48-nohv-dvfio.patch）

改动 8 个文件（872 行 diff / +657 行）：
`arch/x86/kvm/vmx/vmx.c`、`vmx/vmx.h`、`cpuid.c`、`pmu.c`、`x86.c`、`Makefile`、`arch/x86/include/asm/kvm_host.h`，并新增 `arch/x86/kvm/nohv_hpet.c`。

主要机制（均带注释）：

1. **no hv 名称来源**：从 3.10 宿主机移植的反检测补丁集，包含
   - `nohv_tf_dbfix`：模拟 RDTSC/CPUID 后若 TF=1 立即排队 #DB
   - `nohv_desc_trap`：强制启用 SECONDARY_EXEC_DESC（descriptor-table exiting）
   - `nohv_hpet.c` / `nohv_hpet_fastpath`：HPET 相关处理（默认关闭 fastpath）
2. **RDTSC 重写（vmx.c `nohv_handle_rdtsc`）**：
   - 门限 `diff < 120000ULL`（原 30000，07:xx 部署）；对刚 CPUID 后（cseen）的 RDTSC 走 rule1/2（step=min(diff,500)）。
   - **rule4 cap**：非 cseen 分支的封顶从 500 降到 **200**（关键：使 al-khaser `RDTSC Locky trick`
     的 step2=200 与后续 rule3 step3≈2500 之比 ≥10，从而 GOOD）。
   - **rule3（Locky 放大）**：`diff >= prev_diff + SLOPE && diff >= MIN` 时
     `step = clamp(diff - B, FLOOR, diff)`。实测 Westmere 身份下 Locky 三连 RDTSC 的
     d2≈2070–2895、d3≈2460–2702。
   - **运行时参数**（`/sys/module/kvm_intel/parameters/nohv_locky_*`，0644 可写）：
     `B=3000, SLOPE=200, MIN=2300, FLOOR=5000`（见 `configs/modprobe.d/99-kvm-nohv-locky.conf`）。
3. **CPUID 回卷（x86.c `kvm_nohv_cpuid_rewind`）**：
   自适应回卷量 `x`：`pre = cur - lr`；当 `pre ∈ [P_LO, P_HI]` → `x = (pre>TARGET? pre-TARGET : 0)`，
   否则用 `FALLBACK`；`x ≤ X_MAX`。最终参数（候选 F）：
   `TARGET=250, P_LO=100, P_HI=1500, FALLBACK=150, X_MAX=500`。
   目标：`IA32_FIXED_CTR2` 十轮 `RDMSR→CPUID→RDMSR` 的 delta 始终落在 `[1,500]`
   （修掉之前 fallback=600 造成的负 delta，也修掉 E 方案把 guest 时钟压停摆的问题）。
4. **PMU/APERF/MPERF、MSR 0x30B**：与 nohv 配套的合成逻辑，在 `pmu.c`。

### 参数与验证值

```
/sys/module/kvm_intel/parameters/nohv_locky_B     = 3000
/sys/module/kvm_intel/parameters/nohv_locky_SLOPE = 200
/sys/module/kvm_intel/parameters/nohv_locky_MIN   = 2300
/sys/module/kvm_intel/parameters/nohv_locky_FLOOR = 5000
/sys/module/kvm_intel/parameters/nohv_tf_dbfix    = 1
/sys/module/kvm_intel/parameters/nohv_rewind_adaptive = Y
/sys/module/kvm_intel/parameters/nohv_hpet_fastpath = N
```

最终模块（参考机实测）：
- `kvm.ko` srcversion `95F9EB6F1AC8658C1FB9B0D`，zst sha256 `da50b22b6bbc852c2bccd4585425880fffd7fe2be67d629b9f7682a479e2ae95`
- `kvm-intel.ko` srcversion `A8848F68381F10857E4A510`，zst sha256 `d2a2ad1b327064571a18b4c5b3abc8418f9737542fd226816e427d8b2b6c5086`

## 3. QEMU 10.2.1 补丁（6+1）

| 补丁 | 作用 |
|---|---|
| `P0_spcr_ubuntu.patch` | SPCR（串口）ACPI 表（Ubuntu 源适配） |
| `P1_thermalzone.diff` | 补 thermal zone ACPI 对象（温度/风扇不再缺失） |
| `P2_waet_fadt_pnp_wsmt.diff` | WAET + FACP PM profile + PNP pad + WSMT |
| `P3_smbios_C1_D3_merged.diff` | SMBIOS C1/D3（`-smbios` 扩展：自定义机箱/系统槽位等） |
| `P4_pci_vendor.diff` | `pci_vendor` 0x1b36→0x8086（隐藏 QEMU PCI 厂商） |
| `P5_cpu6_ecx1.diff` | CPUID.6 ECX=1（给客机一个合理的大核/小核/混合拓扑字段） |
| `optional/P6_msr_platform_id_0x17.diff` | MSR 0x17 platform ID（CPU-Z Package 显示；B 档/Broadwell 可选） |
| `optional/P7_broadwell_c_cache_info.diff` | Broadwell-C cache info（CPU-Z 缓存显示；可选） |

构建清单见 `patches/qemu/10.2.1/verify/05_build_manifest.txt`；二进制为独立私有件
（`/var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64`，85,055,640 B，sha256 `1007a416…`），
**不替换**系统 `/usr/bin/qemu-system-x86_64`（stock 11.1.3 的 sha `0d87c85c…`）。

## 4. A 档 CPU 身份（Westmere-v2 / L5630）

`-cpu Westmere-v2,kvm=off,-hypervisor,model-id=Intel(R) Xeon(R) CPU           L5630  @ 2.13GHz,model=44,stepping=2,<42 tokens>,pmu=on`

- 42 个特性 token 中显式关掉 `-vmx -avx -avx2 -fma -f16c -bmi1 -bmi2 -xsave -fsgsbase -smap -smep -invpcid -rdseed -adx -rtm -hle -movbe -rdrand` 等 Broadwell 特性，保留 `+rdtscp +pdpe1gb +pcid +ss +pbe +tm +ds +acpi +x2apic +tsc-deadline +tsc-adjust +spec-ctrl +stibp +ssbd`，`pmu=on`。
- 为什么选 Westmere：`vmpcheck_p1`（VMProtect 保护）只在 Westmere-v2 + A0-exact 特性下输出
  `IsProtected=1 IsVM=0 IsDebugger=0`（其它 Broadwell 特性面会触发 `0xDEADC0DE` 退出），
  且 `al-khaser`/`pafish`/`nohv33`/CPU-Z 身份在 2010 SMBIOS 下自洽。
- 身份一致性要求（evaluator 校验）：CPUID sig `0x000206C2`（family 6 model 44 stepping 2）、
  hypervisor bit=0、vmx bit=0、maxbasic leaf=0xB、brand 含 L5630；SMBIOS type4 processor-id
  与签名一致；SMBIOS 年代（BIOS 2011、Z8NA-D6、DDR3-1333）与 L5630（LGA1366，2010）一致。

## 5. 客机内清理与设置（A 档需要的“可持久化”动作）

每次 overlay 重建后（客机注册表回到基础镜像状态）需重跑：

1. **删除失效枚举键**（由管理员/ SYSTEM 执行）：
   - `HKLM\SYSTEM\CurrentControlSet\Enum\SCSI\Disk&Ven_QEMU&Prod_HARDDISK`（含 `Properties` 子键 ACL 仅 SYSTEM 可删；用 SYSTEM 计划任务 `reg delete /f`）
   - `HKLM\SYSTEM\CurrentControlSet\Enum\PCI\VEN_1B36&DEV_000C&SUBSYS_00001B36&REV_00`
   - 脚本：`guest/cleanup/enum_cleanup_guest.ps1` + `run_enum_cleanup.sh`（先 `reg export` 备份，幂等 `ALREADY_CLEAN`）
2. **关闭 Hyper-V 启动项**：`bcdedit /set hypervisorlaunchtype off`（A 档需要 hv bit=0，
   且 systeminfo 才能显示“虚拟机监视器模式扩展: 否”）。
3. 安装 NVIDIA 621.47 驱动 + CUDA；关闭 Windows 自动更新/自动重启（防止打断取证会话）。
4. 工具放置：`C:\Users\rayai\hv\` 下需有 `pafish64.exe`、`hvdetect64.exe`(?)、`al-khaser_x64.exe`、
   `nohv33.exe`、`vmpcheck_p1.exe`、`cpuz_x64.exe`、`Coreinfo64.exe`（具体文件名见
   `eval/w1_a/collect/tools/*.ps1`）。

## 6. A 档验收结果（2026-12-30 window23）

- `EVAL_OVERALL=PASS`，`EVAL_COUNTS PASS=103 WARN=0 FAIL=0 TBD=0 RECORD=0`（evaluator `47e5bf27…`）
- 五工具：nohv33 28P/0F/2S（`g_t3=204`）；pafish 52/6/0（rdtsc 两行 OK）；hvdet 3/4；al-khaser
  235 GOOD / 3 BAD（历史基线允许）；vmpcheck IsProtected=1/IsVM=0/IsDebugger=0
- GPU 回归 9/9；residual PASS；evaluator evidence SHA256SUMS 79/79 OK

evaluator 位于 `eval/w1_a/evaluator_combo_cb4_identity.py`；采集/断言链见 `eval/w1_a/collect/` 与 `eval/w1_a/chain/`。
