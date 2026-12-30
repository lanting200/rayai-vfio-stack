# KVM 补丁最终版（nohv + RDTSCP clamp + i2964 clampfix）

生成日期：2026-12-30（任务 11 / i3100 最终 GIT 交付包）
适用基线：Ubuntu `linux-7.0.0`（7.0.0-48-generic，arch/x86/kvm）

## 1. 权威来源树（source）

| 项 | 值 |
|---|---|
| 构建/源树 | `/var/lib/rayai/data/tasks/10/i2688/build/sandbox_v3_F` |
| 树内被改文件 | `arch/x86/kvm/vmx/vmx.c`、`vmx/vmx.h`、`vmx/nested.c`、`x86.c`、`x86.h`、`cpuid.c`、`pmu.c`、`Makefile`、`arch/x86/include/asm/kvm_host.h`、新增 `arch/x86/kvm/nohv_hpet.c` |
| vmx.c（head） | sha256 `630a0b639286b84829efbb7391035e90451f2e7288ff4231767c13110074db6b` |
| vmx.h（head） | sha256 `e6f0f01dd4d27f7af39420da3fdfbf166495dfaa4f3338d5289a8e81c648c90a` |
| x86.c（head） | sha256 `48ed4923fddaf9760a49dd2cf203c9af0136ec95557fa45ebc29f6ffc2f8ab86` |
| pristine 参考树（171 文件子集） | `/tmp/kpatch/pristine`（4.4 MiB，仅含本补丁触及的 KVM 文件） |
| 历史基线补丁 | `/tmp/kpatch/kvm-7.0.0-48-nohv-dvfio.patch`（sha256 `c4d889c915f19c1cc4c4a599e9325b694fe3e5d8663629c89395a4d74d1164ac`，872 行） |

> 注：`/tmp` 下的 pristine 与基线补丁为易失路径；本交付包内已保存基线补丁副本
> `base_kvm-7.0.0-48-nohv-dvfio.patch`（同 sha）。
> 重要：基线补丁 **并不包含** 实际构建树里的两处改动 —— `vmx/nested.c`（i557：
> vmcs02 不再继承 `CPU_BASED_RDTSC_EXITING`）和 `x86.h`（i596：`kvm_nohv_hpet_init/destroy`
> 声明）。因此“相对基线的增量补丁”同时包含这两处与 i2964 clampfix；**权威补丁是
> 相对 pristine 的单一 patch**（见 §2）。

## 2. 交付补丁

| 文件 | 行数 | 字节 | sha256 | 用途 | 验证 |
|---|---:|---:|---|---|---|
| `FINAL_kvm-7.0.0-48-nohv-dvfio_head.patch` | 980 | 见 MANIFEST | `e5d828d2f5c5b13c3ad695a841c43302a96664e766f1a2c58f47ddcf9a655016` | **主交付**：相对 pristine linux-7.0.0 的单一 patch（9 改 1 新） | `patch -p1 --dry-run` 于 pristine 副本 rc=0；实际 apply 后树与权威 source 树逐字节一致（diff -rq 0 差异） |
| `INC_from_nohv-dvfio_to_head.patch` | 298 | 见 MANIFEST | `6a371e8fae3d48303b5b9cee7c6fe57551dcb03f80e7b5aad504040513dee4ad` | 增量：基线 `kvm-7.0.0-48-nohv-dvfio.patch` → head（含 nested.c / x86.h / vmx clampfix） | 先 apply 基线补丁再 `patch -p1 --dry-run` rc=0；apply 后与 source 树一致 |
| `base_kvm-7.0.0-48-nohv-dvfio.patch` | 872 | — | `c4d889c915f19c1cc4c4a599e9325b694fe3e5d8663629c89395a4d74d1164ac` | 基线参考副本（不是交付补丁） | apply 到 pristine rc=0 |
| `component_vmx_clampfix_i2964.diff` | 见 MANIFEST | — | `a2d7566463be95b3de5657dbe82cda9aad6715afac8e81b6f698c473791db7fc` | 仅 vmx.c/vmx.h 的 i2964 clampfix 组件 diff（i2970 合并态，备查） | 已含入主补丁 |

### 2.1 主补丁包含内容（逻辑清单）

1. **基线 nohv 集**（来自 linux-7.0.0-48-nohv-dvfio.patch）：
   - `nohv_desc_trap` / `nohv_tf_dbfix` 模块参数；`nohv_locky_B/SLOPE/MIN/FLOOR`（i112 序列感知 RDTSC clamp）；
   - `nohv (i44)` SECONDARY_EXEC_DESC；`nohv (i171)` MSR_SMI_COUNT 直通；
   - `nohv (i557)` 嵌套/SMM 下不 clamp（vmx.c 分支 + `vmx/nested.c` 的 vmcs02 不继承 RDTSC_EXITING）；
   - `nohv (i596)` in-kernel HPET 主计数器 fastpath（`nohv_hpet.c`，`nohv_hpet_fastpath` 默认 N 关闭）；
   - `cpuid.c` / `pmu.c` / `x86.c` / `Makefile` / `kvm_host.h` 的配套改动。
2. **i2957 RDTSCP clamp**：新增公共 `nohv_clamp_tsc(vcpu, real, rdtscp_path)`，RDTSC 与 RDTSCP 非嵌套路径都走同一规则机；RDTSCP 读 TSC_AUX 并补 TF #DB。
3. **i2964 clampfix（head 相对 i2957 的新增）**：
   - per-vCPU `nohv_cpuid_cnt`、`nohv_clamp_cpu`（`vmx.h` 新增字段），在 `nohv_handle_cpuid` 递增；每次 RDTSC/RDTSCP 后清零；
   - rule 1+2 cap 随 CPUID 计数缩放：`cap = min(500 * (cseen&&ccnt ? ccnt : 1), 5000)`（单 CPUID 仍 500，10×CPUID 探针 5000 < korkin WARN 6000）；
   - RDTSCP 路径：`ccnt >= 16` → 跳过 clamp（走 raw，保 PMU REF_TSC / 256-CPUID contention 比值）；
   - RDTSCP 路径：跨 pCPU（`cpu != nohv_clamp_cpu`）→ 跳过 clamp（避免跨核 TSC 偏斜被折叠）；
   - RDTSCP 路径：禁用 rule 3（Locky 递增），保持 rule 4 cap 200；
   - 嵌套/SMM raw 分支同步 reset 新字段。
4. **未包含**：i3000 **candidate A**（skip 分支 `out = last_pmu_val + diff` 保留 span）仍为 non-applied 候选（待 i3030），**不在本补丁内**；采用后需重新生成补丁。

### 2.2 `patch -p1 --dry-run` 验证记录（2026-12-30，i3100）

```
$ cp -a /tmp/kpatch/pristine verifyF2 && cd verifyF2
$ patch -p1 --dry-run < ../FINAL_kvm-7.0.0-48-nohv-dvfio_head.patch
checking file arch/x86/include/asm/kvm_host.h
checking file arch/x86/kvm/cpuid.c
checking file arch/x86/kvm/Makefile
checking file arch/x86/kvm/nohv_hpet.c
checking file arch/x86/kvm/pmu.c
checking file arch/x86/kvm/vmx/nested.c
checking file arch/x86/kvm/vmx/vmx.c
checking file arch/x86/kvm/vmx/vmx.h
checking file arch/x86/kvm/x86.c
checking file arch/x86/kvm/x86.h
FINAL_DRY_RC=0
# 实际 apply 后: diff -rq treeB verifyF3 -> IDENTICAL_TO_TREE_B
```

增量补丁验证：

```
$ cp -a /tmp/kpatch/pristine verifyB2 && cd verifyB2
$ patch -p1 < /tmp/kpatch/kvm-7.0.0-48-nohv-dvfio.patch
$ patch -p1 --dry-run < ../INC_from_nohv-dvfio_to_head.patch
checking file arch/x86/kvm/vmx/nested.c
checking file arch/x86/kvm/vmx/vmx.c
checking file arch/x86/kvm/vmx/vmx.h
checking file arch/x86/kvm/x86.h
INC_DRY_RC=0
```

## 3. 最终 metrics（构建产物与运行态）

| 项 | 值 |
|---|---|
| 构建命令 | `make -j16 M=arch/x86/kvm modules`（树内，14:39–14:40，rc=0） |
| `kvm-intel.ko` | sha256 `87253b0a6cbbc36153bd9dd73efa984c17579e16222306043abb0d116691f8f8`，12,644,392 B |
| `srcversion` | `65844268154C8CDC0768CF5` |
| `vermagic` | `7.0.0-48-generic SMP preempt mod_unload modversions` |
| `kvm-intel.ko.zst`（live） | sha256 `f7ea9fac7109fc32626bb42a6868305cc27d064fc4595c0c13dce79719a66621`，2,231,306 B |
| 滚动回退（pre-clamp） | `i2957/kvm-intel.ko.zst.pre_rdtscp_clamp` sha256 `d2a2ad1b327064571a18b4c5b3abc8418f9737542fd226816e427d8b2b6c5086`，sv `A8848F68381F10857E4A510` |
| 模块参数（live） | `nohv_locky_B=3000`、`nohv_locky_SLOPE=200`、`nohv_locky_MIN=2300`、`nohv_locky_FLOOR=5000`、`nohv_tf_dbfix=1`、`nohv_desc_trap=0`；kvm 侧 `nohv_hpet_fastpath=N`、`nohv_hpet_hits=0` |
| 参数配置文件 | `/etc/modprobe.d/99-kvm-nohv-locky.conf`（见 `configs/99-kvm-nohv-locky.conf`） |
| 构建记录 | `KVM_BUILD_RECORD.txt`（i2976 BUILD_INFO） |

> 采用该补丁后 ul_detect 分数（详见 `../docs/11_uldetect_hardening.md`）：
> full-72 63.59 → 75.17（i2957 RDTSCP clamp）→ 88.67/92.13/92.50（i2964 clampfix，i2977 三轮）；
> 叠加 xsave 候选后 90.91/95.65/95.65/94.73/94.72（i3067 五轮）。

## 4. next rebuild 应用态实测（i3164 窗，2026-12-30 21:06–21:24 CST；实测后已 reverse 回旧对）

> 本节记录 next rebuild 新 pair 的实测台账（与 §2/§3 的现役 head 补丁/现役 pair 区分；i3164 收窗后
> `01_module_swap_root.sh reverse` 已把 live 回滚到 §3 的 `65844268154C8CDC0768CF5` / zst `f7ea9fac…`）。

| 项 | 值 |
|---|---|
| 增量 patch | `NEXT_REBUILD_02_combined_next_kvm_rebuild.diff`（132 行，sha `ebf9308a4fd1152530b3ef0a1ec0a6b519556a9c7959f1575f59d9ebc080fa35`；candA + CAND-RULE） |
| `kvm.ko`（新）srcversion | `9687B612A8DAC45AAF4083F` |
| `kvm.ko`（新）sha256 / size | `993003969dd40dfe5599ad30b1235e51d55f8bbd93c22a73780574e7455ed948` / 28570552 B |
| `kvm.ko.zst`（新）sha256 / size | `02b6148e6581d61abc2d128b71676294991e374e19ed30a125e36ad40334fb8f` / 5310669 B |
| `kvm-intel.ko`（新）srcversion | `00EC020E3AC3D0B497347B6` |
| `kvm-intel.ko`（新）sha256 / size | `7a0df2fc02089994eb041f5c7aaacc326e0c607728474692a4cc7ccd4909ed99` / 12645888 B |
| `kvm-intel.ko.zst`（新）sha256 / size | `e378665ec2ab58fb86dbc00988c9a7f01bf9576cc07b86a11d0c9bbd2cbcc206` / 2218729 B |
| 成对约束 | **必须成对替换**（`__kcrctab_gpl` 107/181 CRC 变化；`rmmod kvm_intel`→`rmmod kvm`，`insmod` 新 kvm→kvm-intel） |
| 窗内 run.sh | A2 `9db22d7fafa5d7e633914670baf60fcdfc8d4f2a51be947b3d0cf60082d349e0`（窗后回 `62a7c46f`） |
| 窗内 QEMU | private_ebx8 `0cbd02babb83cc4674e6adcfe27fd0c16d24a3da15eba8d5bf3031f2ed950c0c`（锚点 `1007a416` 未动） |
| 模块参数 | `nohv_tf_dbfix=1 nohv_locky_B=3000 nohv_locky_SLOPE=200 nohv_locky_MIN=2300 nohv_locky_FLOOR=5000` |
| 实测结果（3 轮 full-72） | **95.65 / 94.73 / 95.28**（全 S；mean 95.22、median 95.28、min 94.73、max 95.65=顶棚） |
| 回滚点（现行 live） | kvm sv `95F9EB6F1AC8658C1FB9B0D`（zst `da50b22b…`）/ kvm-intel sv `65844268154C8CDC0768CF5`（zst `f7ea9fac…`） |

台账细节见 `NEXT_REBUILD_KVM_BUILD_RECORD.txt`、`NEXT_REBUILD_KVM_PATCH_NOTES.md` §5 与
`../docs/ADDENDUM_i3164_next_rebuild_window.md`；短窗待填见 `../docs/SHORTWIN_TBD_CHECKLIST.md`。
