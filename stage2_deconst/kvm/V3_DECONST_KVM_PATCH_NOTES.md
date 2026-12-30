# V3 · 去常数化（deconst）合流 KVM 补丁说明（goal 2979 stage2 · 选项 B）

生成：2026-12-31（任务 11 / i3215 v3 交付预备副本，零窗口只读 NON-APPLIED）
状态：**预备（prep）——补丁已静态合流并完成一次零窗口编译验证（i3210），窗口实测未做；窗测数值一律留 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）`（见 `../docs/V3_WINDOW_TBD_CHECKLIST.md`）。**

---

## 1. 补丁身份（3 向合流）

| 项 | 值 |
|---|---|
| 文件 | `kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff` |
| sha256 | `d51f2f25c6c4d369fa8939ea47c7c56646052f3ed7dc0056bbda3131832878ad` |
| 规模 | **373 行 / 15 hunk / 5 文件**（12345 B） |
| 来源 | 逐字节拷贝 `tasks/11/i3205/02_merged_deconst_candA_CANDRULE_i3205.diff`（i3205 三向合并产物） |
| 组成 | **deconst（i3190 `466d6f8c68336677dd13b0585eae224343f2954820c41ffc88292746d3f33967`）× candA + CAND-RULE（i3140 `ebf9308a4fd1152530b3ef0a1ec0a6b519556a9c7959f1575f59d9ebc080fa35`）** |
| 合流方式 | 3 路合并：文件级重叠仅 `vmx.c`；文本冲突 1 处（`nohv_clamp_tsc` 声明块）+ 语义修正 1 处（migrated 分支 cap 去常数化；`nohv_deconst=0` 时逐字回原 CAND-RULE 常数 `500*ccnt` / `200`） |
| 适用基线 | 上一版交付 head（= `FINAL_kvm-7.0.0-48-nohv-dvfio_head.patch` / `NEXT_REBUILD_02_combined_next_kvm_rebuild.diff` 应用前）的 5 个文件；**不含** `FINAL_*` 与 `NEXT_REBUILD_*` 两版补丁（原样保留在包内，本 V3 为第三套补丁身份） |

### 1.1 基线 5 文件 sha256（应用前；= i3205/i3210 自检值）

| 文件 | 基线 sha256 | 应用后 sha256（i3210 实测） | hunk 数 |
|---|---|---|---:|
| `arch/x86/kvm/x86.c` | `48ed4923fddaf9760a49dd2cf203c9af0136ec95557fa45ebc29f6ffc2f8ab86` | `0c10eaa2583ba60e2526962368a4b92eadfc90f9df20a042296d7e5e12fc8ee3` | 2 |
| `arch/x86/kvm/pmu.c` | `3b2b488a0bf8280ff42f1fab0d488584b16c843ea7cf178d81e23c33ce6652ec` | `8d3066a4346ef18c58f9ab079bc56ede3f94bfc03e695cb460de8e384e589c7c` | 2 |
| `arch/x86/include/asm/kvm_host.h` | `a55ffbda9aa66bc4a058fefc26280e0efb470eecdea8dc250b8d9083d8050ca2` | `a3248a4bb7e8de4fbf55b18ee4afc3339bfc9be1a116023f01772bcd0834aa43` | 1 |
| `arch/x86/kvm/vmx/vmx.c` | `630a0b639286b84829efbb7391035e90451f2e7288ff4231767c13110074db6b` | `5dcd20e3e035294948f2b7085e7d01842193f47703b9579701aec7c5e880bf18` | 9 |
| `arch/x86/kvm/vmx/vmx.h` | `e6f0f01dd4d27f7af39420da3fdfbf166495dfaa4f3338d5289a8e81c648c90a` | `84548308393a945bae1488dce3d9a4295f44d311ee85a66ea88fb90a64ba6728` | 1 |

合计 15 hunk（2+2+1+9+1）。基线 `vmx.c` = `630a0b63…`（与 i3190 / i3140 / i3210 一致）。

### 1.2 hunk 一览（行号来自 diff 头）

- `x86.c`：`@@ -2390,7 +2390,20 @@`、`@@ -2406,9 +2419,16 @@`（candA：per-counter rewind budget）
- `pmu.c`：`@@ -395,6 +395,7 @@`、`@@ -932,6 +933,7 @@`（candA：budget 初始化/清零）
- `kvm_host.h`：`@@ -539,6 +539,8 @@`（candA：`struct kvm_pmc` 新增 `u64 nohv_rewind_budget`；+88 B → kvm.ko 与 kvm-intel.ko 必须成对）
- `vmx.c`：`@@ -172,6 +172,14 @@`（新增 2 个 module_param：`nohv_deconst=1` / `nohv_deconst_rdtsc_single=0`）、`@@ -6409,15 +6417,105 @@`（splitmix64 PRNG + rule1+2/rule3/rule4 去常数 helper + `nohv_handle_cpuid` budget 累加）、`@@ -6442,9 +6540,12 @@`、`@@ -6460,8 +6561,19 @@`、`@@ -6474,9 +6586,29 @@`、`@@ -6487,8 +6619,22 @@`、`@@ -6497,12 +6643,61 @@`、`@@ -6554,6 +6749,7 @@`、`@@ -6599,6 +6795,7 @@`（`nohv_clamp_tsc` 机 + migrated 分支 + RDTSCP 路径）
- `vmx.h`：`@@ -265,6 +265,9 @@`（`vcpu_vmx` 新增 `nohv_rng_state` / `nohv_cpuid_leaf` / `nohv_cpuid_budget`）

> 说明：上表“应用后 sha”来自 i3210 在 `sandbox_v3_F` 上的实编记录；应用前须先在自有副本 `patch -p1 --dry-run` 复核（本副本不做 apply）。

---

## 2. 应用 / 反向（NON-APPLIED，仅命令参考）

```bash
cd <内核源树根>                       # 权威源树：tasks/10/i2688/build/sandbox_v3_F（勿复制 1.9G 树）
patch -p1 --batch --dry-run < <包>/kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff
patch -p1 --batch           < <包>/kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff
# 编译（零窗口；~13s）
make -j16 M=arch/x86/kvm modules
# 反向（逐字节回基线 5 件 sha；dry-run 应 rc=0）
patch -p1 -R --batch        < <包>/kvm/V3_DECONST_merged_deconst_candA_CANDRULE_i3205.diff
```

- i3205 自验（`tasks/11/i3205/03_MERGE_SELFTEST_i3205.txt`）：apply → 5 件 sha 完全等于上表“应用后”；`-R` → 5/5 逐字节回基线。
- i3210 实树复核（零窗口）：dry-run rc=0 → apply rc=0（无 .rej/.orig）→ `make` rc=0（13.24 s，53 CC，offsets 真重生成）→ reverse 逐字节回基线 + dry-run rc=0（`tasks/11/i3210/04_TREE_STATE_AND_REVERSE_i3210.md`）。
- 编译产物与暂存 zst 台账见 **`kvm/V3_DECONST_KVM_BUILD_RECORD.txt`**（选项 B 新 pair）。

### 2.1 编译产物（i3210，选项 B 新 pair，必须成对）

| 模块 | size (B) | sha256 | srcversion | `.zst` sha256 / size |
|---|---:|---|---|---|
| `kvm.ko` | 28570552 | `993003969dd40dfe5599ad30b1235e51d55f8bbd93c22a73780574e7455ed948` | `9687B612A8DAC45AAF4083F` | `02b6148e6581d61abc2d128b71676294991e374e19ed30a125e36ad40334fb8f` / 5,310,669 |
| `kvm-intel.ko` | 12680192 | `f1eb2b2f598f4e06f1d1cbd815e0a45ff8a50ef23d99945cd5f2ac741a555d60` | `E393B4094C9C43197B6C01F` | `75d4154fc95a923f505c05bd597e479803273588e5e261767e33f0f253d79bff` / 2,226,526 |
| `kvm-amd.ko`（树内重编，**不暂存、live 不加载**） | 6783848 | `2b6e0ceb4f920897b3ff26b04be165f8a2ec82878bdb6241c0f2e37027e55168` | 未取 | — |

- `kvm.ko` 与 i3152 组合 pair 的 `kvm.ko` **逐字节相同**（`cmp` OK）——因为 deconst 只改 `vmx.c/vmx.h`（仅编入 kvm-intel），kvm.ko 源码 = 基线 + candA+CAND-RULE，可复现地重建同一字节。它 ≠ 旧对 kvm.ko（`0acf1f5c` / `95F9EB6F`）。
- `kvm-intel.ko` 为新件：srcversion `E393B4094C9C43197B6C01F` ≠ 旧 `65844268154C8CDC0768CF5`、≠ i3152 `00EC020E3AC3D0B497347B6`、≠ i3196 deconst-only `3F3C39689CF0AFBE51D5DA2`。
- 反汇编面核验：`nm` 见 `nohv_clamp_tsc`、`nohv_handle_cpuid/rdtsc/rdtscp`、`__param_nohv_deconst`、`__param_nohv_deconst_rdtsc_single`；`strings` 见 `parmtype=nohv_deconst:int` / `parmtype=nohv_deconst_rdtsc_single:int`；splitmix64 常量在位。

---

## 3. 新增参数与 PlanA / PlanB 开关（**参数口径见 CORRIGENDUM**）

| 参数（`kvm-intel` / `kvm_intel`） | 类型 | 二进制默认值（i3210 实测） | 语义 |
|---|---|---|---|
| `nohv_deconst` | int | **1**（`.data` @0x2fd0 = 0x1） | 1 = 开启去常数化（RDTSCP 全路径 rule1+2/rule3/rule4 + RDTSC 多 CPUID/rule3/rule4，含合流后的 migrated 分支）；0 = 逐字回旧常数（500 / 200 / diff−B，即 i3152 行为，仅作诊断对照） |
| `nohv_deconst_rdtsc_single` | int | **0**（`.bss` 未显式初始化 → 0） | 0 = **PlanA**（evaluator-safe）：RDTSC 单 CPUID 的 rule1+2 仍为常数 500；1 = **PlanB**（goal 字面全量）：该分支也走拟真分布 |

**三态对照（i3193 §2 / i3205）**

| 形态 | `nohv_deconst` | `nohv_deconst_rdtsc_single` | `nohv33 tail_g_t1` 预期 | 适用 evaluator |
|---|---:|---:|---|---|
| legacy（旧行为） | 0 | (任意) | 500 | 旧 `47e5bf27` |
| **PlanA**（二进制默认） | 1 | 0 | **500 精确** | 旧 `47e5bf27`（`tail_g_t1 == 500`） |
| **PlanB**（窗口目标） | 1 | **1** | ~74–126（仿真 min=74） | **`47e5bf27-range`**（sha `6770c7ca…`，`1 ≤ g_t1 ≤ 500`） |

- 去常数化分布（i3190 设计，i3193 仿真）：`rule1+2` per CPUID delta ≈ N(100,20) 截断 [40,300] + leaf 偏移 ±8（`nohv_cpuid_budget` 上限 5000）；`rule4` ≈ N(150,20) 截断 [60,250]；`rule3` = diff−B + jitter（±256，保留 FLOOR 与 ≤diff 裁剪）。PRNG = splitmix64，每 vCPU 首次使用时以 `rdtsc() ^ vcpu_id ^ pCPU` 播种。
- 不变项：`diff ≥ 120000` 长窗 raw、RDTSCP `ccnt ≥ 16` skip、nested/SMM raw 路径；migrated（跨 pCPU）分支在 `nohv_deconst=1` 时用去常数 cap（i3205 语义修正）。
- 窗口 PlanB 必须 **显式** insmod `nohv_deconst=1 nohv_deconst_rdtsc_single=1` 并从 sysfs 读回（默认二进制值是 1/0，不是 1/1）→ 见 `kvm/V3_DECONST_PARAM_CORRIGENDUM.md`。
- **PlanA 回退**：`nohv_deconst_rdtsc_single=0`（无需额外参数）→ `tail_g_t1` 回 500 精确 → 旧 `47e5bf27` 口径可用。

---

## 4. 与包内已有补丁的关系（三套身份，勿混）

| 身份 | 补丁 | kvm.ko (sv / sha / zst) | kvm-intel.ko (sv / sha / zst) | 备注 |
|---|---|---|---|---|
| 旧对（live/回滚点） | `FINAL_...head.patch`（`e5d828d2…`） | `95F9EB6F` / `0acf1f5c` / `da50b22b` | `6584426815` / `87253b0a` / `f7ea9fac` | 现役 live + baseline `06851ee2…` |
| i3152 组合 pair（next rebuild，i3164 实测） | `NEXT_REBUILD_02_...diff`（`ebf9308a…`） | `9687B612` / `99300396` / `02b6148e` | `00EC020E` / `7a0df2fc` / `e378665e` | i3164 3 轮 95.65/94.73/95.28；窗后已 reverse 回旧对。**其 kvm-intel 7a0df2fc/00EC020E 不可与 V3 kvm.ko 混用** |
| i3196 deconst-only（选项 A 对照） | `i3190 466d6f8c`（deconst 单变量） | `95F9EB6F` / `0acf1f5c` / `da50b22b`（= 旧） | `3F3C3968` / `09100746` / `9c67c602` | **弃用于 v3 窗口**（不含 candA/CAND-RULE，首轮 PMU 塌缩/raw_leak 会回归） |
| **V3 选项 B 合流（本补丁）** | **`d51f2f25…`** | `9687B612` / `99300396` / `02b6148e`（= i3152 kvm.ko，逐字节相同） | **`E393B409` / `f1eb2b2f` / `75d4154f`** | 窗口复现口径；**必须成对**；窗测结果 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）` |

**拒用清单（窗口 pin 不得取这些值）**

- 旧对：`95F9EB6F` / `6584426815`（zst `da50b22b` / `f7ea9fac`）——仅作回滚点；
- i3152 kvm-intel：`00EC020E` / `7a0df2fc` / `e378665e`——**不得**与 V3 的 kvm.ko 配对（`__versions` 不匹配）；
- i3196 deconst-only kvm-intel：`3F3C3968` / `09100746` / `9c67c602`——不得用于 v3 窗口。

> 成对性依据（i3210 `logs/pairing_evidence.txt`）：kvm 侧 `__kcrctab_gpl` = `52db952f…`（= i3152）↔ kvm-intel 侧 `__versions` = `df691aef…`（= i3152 kvm-intel，亦 = V3 kvm-intel）；旧对为 `82ead266…` ↔ `f2657134…`。两套 CRC 表不可交叉。

---

## 5. 红线（本补丁 / 本交付纪律）

- 不改 live 模块 / live zst / 官方 run.sh `62a7c46f` / baseline 原件 / 既有 evaluator 门限；
- 不启 HVCI/VBS；不碰 `/root/vfio541-final-backup-20261230` 与 `/root/vfio541-native`；
- 不复制 1.9G 内核树；单窗 + R6 收窗 + watchdog；
- pfx / 私钥 / 口令不入包；不 push。
- 窗口实测完成后按 `../docs/V3_WINDOW_TBD_CHECKLIST.md` 填 `窗测值（已填，见 docs/V3_WINDOW_TBD_CHECKLIST.md）`，再重算 MANIFEST + 重扫（见 `../docs/V3_ADDENDUM_i3215_delivery_v3_prep.md`）。
