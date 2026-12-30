# 10 · A+ 档：去虚拟化 + VMX 可见（Westmere-v2 +vmx），以及客机联网修复

> 2026-12-30 实测：在 A 档身份上把 `-vmx` 改成 `+vmx`，保持 Hyper-V 关闭
> （`bcdedit /set hypervisorlaunchtype off`）。结果：**vmpcheck/pafish/hvdet 全部保持 PASS，
> 但 nohv33 的 `vmx_detected_2` 因 VMX 可见而 FAIL**（真机开 VT-x 同样如此，见 §3）。
> 同时修复了客机无外网问题（§4）。

## 1. 配置与文件

`configs/run_aplus_westmere_vmx.sh`（sha256 `b954ca1dd29fc735644d79a0ec0a6b8f1fd7e71bd2e0f8414f9ca852c9b72dea`）
= `run_a_westmere_type7.sh` 的两处改动：

1. `CPU_FEATURES` 中 `-vmx` → **`+vmx`**（Westmere-v2 其余 42 token 不变：`-avx -avx2 -fma -f16c
   -bmi1 -bmi2 -xsave -fsgsbase -smap -smep -invpcid -rdseed -adx -rtm -hle -movbe -rdrand` 仍关；
   `model=44,stepping=2`, `L5630`, maxleaf 0xB 不变）。
2. `-netdev user,id=net0,restrict=on,hostfwd=…` → **`-netdev user,id=net0,ipv6=off,hostfwd=…`**
   （去掉 `restrict=on` 才允许 slirp 外网；同时关掉 slirp IPv6 避免客机优先走坏掉的 IPv6）。

客机侧：`bcdedit /set hypervisorlaunchtype off`（必须；否则 Hyper-V 一启用，hypervisor 位变 1）。

## 2. 实测结果（A+ 档，客机 Win11）

| 检查 | A+（Westmere-v2 +vmx） | 说明 |
|---|---|---|
| `cpuid_probe_min.exe` leaf1 | EAX `000206c2`，ECX `03ba2223` | bit5（VMX）=1；bit31（hypervisor）=0；maxleaf `0xB` |
| `Win32_Processor` | `VirtualizationFirmwareEnabled=True` / `SecondLevelAddressTranslationExtensions=True` / `VMMonitorModeExtensions=True` | 原来（`-vmx`）全为 False |
| `systeminfo` | `虚拟机监视器模式扩展: 是` / `固件中已启用虚拟化: 是`（无“检测到虚拟机监控程序”） | |
| `vmpcheck_p1` | **`IsProtected=1 IsVM=0 IsDebugger=0` → PASS** | VMX 位不触发 VMProtect 反 VM |
| `pafish64` | 52 OK / 6 TRACED / **0 FAIL**（rdtsc×2、hypervisor bit 检查均 OK） | 同 A 档 |
| `hvdet64` | 3/4（FYL2XP1 命中，同基线） | 同 A 档 |
| `al-khaser` | 234 GOOD / 4 BAD | 第 4 条 `Hyper-V global objects` 是**测试盘曾装过 Hyper-V（B 盘）的残留**；干净 A 盘应为 3 条（同 A 档 window23 的 235/3） |
| `nohv33` | **27 PASS / 1 FAIL / 2 SKIP — FAIL=`vmx_detected_2`** | 其余 `vmx_detected_1/3` 仍 PASS；`timing_detected_3` 亦 PASS（`g_t3` 正常） |

## 3. 为什么 `vmx_detected_2` 会 FAIL（不是 VM 指纹）

nohv33 源码 `nohv/vmx.cpp:53-119`：

```cpp
feature_control = rdmsr(IA32_FEATURE_CONTROL);
if (!lock_bit || !enable_vmx_outside_smx) return false;   // BIOS 禁用 VT-x → 早退（PASS）
CR4.VMXE = 1; CR0/CR4 按 VMX fixed MSR 设置;
ret = VMXON(MAXULONG64);         // 非法地址 → 真机 #GP / 虚拟机 VMfail
detected = (ret==0 || ret==1 || exception);
```

- 它测的是“**VT-x 可见/可用**”：只要 `IA32_FEATURE_CONTROL` 显示 BIOS 已启用 VT-x
  （`lock=1 && enable_vmx_outside_smx=1`），就会进入 VMXON 分支并判 `detected=true`（FAIL）。
- **裸机在 BIOS 打开 VT-x 时同样 FAIL**（同一段代码、同样的 MSR 位）。
- A 档用 `-vmx` 时，KVM 让 MSR 0x3A 呈“未锁/未启用”，该检查早退 `false` → PASS。
  所以“VMX 可见”与“nohv33 28/0/2 满分”不可兼得：这是该测试项的设计使然（它在
  State B/嵌套档的预期回归项里）。

如果采用 A+ 档：验收口径应显式把 `nohv33 vmx_detected_2` 标为“VT 已暴露”的 **expected**
（等价于裸机开 VT 的行为）；其余项全部与 A 档一致。若必须保持原 1408 的 28/0/2 口径，则仍用 `-vmx` 的 A 档。

## 4. 客机“没网”的根因与修复

- 根因：原 `run.sh` 的 `-netdev user,id=net0,restrict=on,hostfwd=…`。
  QEMU slirp 的 `restrict=on` 会**禁止一切非 hostfwd 出站流量**——客机 DHCP 能拿到
  `10.0.2.15/24`（且默认网关为空）、能 ping `10.0.2.2`，但 ping 外网/解析 DNS 全部失败。
- 修复：去掉 `restrict=on`，换成 `ipv6=off`（避免 slirp IPv6 造成解析异常）：
  `-netdev user,id=net0,ipv6=off,hostfwd=tcp:127.0.0.1:33389-:3389,hostfwd=tcp:127.0.0.1:45987-:5985`
- 修复后实测（Win11 客机内）：
  - `ipconfig`：`10.0.2.15/24`，默认网关 `10.0.2.2`，DNS 正常
  - `ping 10.0.2.2` 0% 丢包；`ping 223.5.5.5` 0% 丢包（12ms）
  - `Resolve-DnsName www.baidu.com -Type A` → `183.2.172.177`
  - `https://www.baidu.com` 200；`https://www.microsoft.com` 200
- 备注：hostfwd 的 RDP(33389)/WinRM(45987) 仍只绑定 `127.0.0.1`，不受影响。
- 若后续想让 A/B 两档共享这次网络修复，在各自 run.sh 上做同样一行替换即可
  （`configs/run_a_westmere_type7.sh`/`run_b_nested.sh` 作为历史验收原件保留未改）。


## 5. 资源分配（36 vCPU / 54 GiB，给客机 ~90%）

宿主 E5-2673 v4：40 逻辑处理器（20C×2T，单 NUMA）、63,098 MiB 内存、governor=performance。
调整（`configs/run_aplus_westmere_vmx_36c54g.sh`，sha256 `9de969f1…`）：

```
-smp 36,sockets=1,cores=18,threads=2 -m 54G
```

| 资源 | 客机（Win11） | 宿主机 Linux | 实测 |
|---|---|---|---|
| CPU | 36 线程（18C×2T）≈ **90%** | 留 2C/4T（≈10%） | 客机 `Win32_ComputerSystem.NumberOfLogicalProcessors=36`、`NumberOfCores=18` |
| 内存 | **54 GiB** ≈ 88% | 留 ~7.6 GiB（Linux 常驻 ~2.4 GiB） | 客机 `TotalVisibleMemorySize=54 GiB`（空闲 49.9 GiB） |
| 电源 | `powercfg /setactive SCHEME_MIN`（高性能） | governor=performance | 客机已切高性能 |

- 该档下 CPUID 仍为 A+：`leaf1 EAX=000206c2 ECX=03ba2223`（VMX=1 hypervisor=0）、
  `VirtualizationFirmwareEnabled=True`/`VMMonitorModeExtensions=True`。
- 网络保持修复：ping 223.5.5.5 11ms、HTTPS baidu 200。
- 已按需求移除 `-vnc 127.0.0.1:1`（run.sh sha256 `62a7c46f…`，下次启动生效；不再起 QEMU VNC 服务）。
- 调参建议：若还嫌卡可升到 `-smp 38,...,cores=19,threads=2`（留 2 线程给宿主机）或
  提高到 `-m 56G`；宿主机 Linux 当前负载很低，4 线程 / 7 GiB 足够维持 SSH、ARX、frpc 等服务。
