# V3 · 参数口径 CORRIGENDUM（`nohv_deconst` / `nohv_deconst_rdtsc_single`）

生成：2026-12-31（任务 11 / i3215 v3 交付预备副本，零窗口只读 NON-APPLIED）
依据：i3210 二进制实测（`tasks/11/i3210/01_BUILD_REPORT_i3210.md` §3 / `03_PARAM_DEFAULTS_AND_IMPACT_i3210.md`）
      与 i3190 / i3193 / i3200 设计。

---

## 0. 被更正的口径（CORRIGENDUM）

此前窗口包/工作注记（hint 3207 文案）中出现过「`nohv_deconst_rdtsc_single` 默认 1」的说法——**与二进制实测不符**。
实测二进制默认值为：

| 参数 | 类型 | 二进制默认值（i3210 实测） | 证据 |
|---|---|---:|---|
| `nohv_deconst` | int | **1** | `.data` @0x2fd0 = `0x1`（readelf 符号表 + .data 读取） |
| `nohv_deconst_rdtsc_single` | int | **0** | `.bss`（未显式初始化 → 0） |

⇒ **默认形态是 PlanA（evaluator-safe），不是 PlanB**：不显式传参时 RDTSC 单 CPUID 的 rule1+2 仍为常数 500
（`nohv33 tail_g_t1 == 500`，旧 evaluator `47e5bf27` 口径成立）。

## 1. 窗口命令（PlanB 必须显式传参 + sysfs 读回）

窗口若按 Owner 裁定 O-UL-DECONST 走 **PlanB（全量去常数）**，insmod 必须显式写全（在惯用 5 参之上叠 2 参）：

```bash
# 1) 卸载旧对（先 intel 后 kvm）
rmmod kvm_intel; rmmod kvm
# 2) 装载 V3 合流 pair（成对；先 kvm 后 kvm-intel）
insmod kvm.ko
insmod kvm-intel.ko \
  nohv_desc_trap=0 nohv_tf_dbfix=1 \
  nohv_locky_B=3000 nohv_locky_SLOPE=200 nohv_locky_MIN=2300 nohv_locky_FLOOR=5000 \
  nohv_deconst=1 nohv_deconst_rdtsc_single=1
# 3) sysfs 读回（必须 PASS，否则窗口判失败）
cat /sys/module/kvm_intel/parameters/nohv_deconst                 # 期望 1
cat /sys/module/kvm_intel/parameters/nohv_deconst_rdtsc_single    # 期望 1（PlanB；0 表示 PlanA）
```

- 窗口脚本的 readback 断言应**按名定值**（`nohv_deconst=1` 且 `nohv_deconst_rdtsc_single=$I3201_DECONST_RDTS_SINGLE`，
  PlanB 窗口取 1），不要做目录枚举（新增 2 参数默认出现不应触发旧断言失败）。
- 若 readback 得到 `nohv_deconst=1 / nohv_deconst_rdtsc_single=0` → 仍是 PlanA（`tail_g_t1=500`），
  PlanB 未生效；此时 evaluator 应改用旧 `47e5bf27`（或在 PlanB 口径下按失败处理）。

## 2. PlanA 回退 / legacy 诊断

| 目的 | 参数 | `nohv33 tail_g_t1` 预期 | evaluator |
|---|---|---|---|
| **PlanB（窗口目标）** | `nohv_deconst=1 nohv_deconst_rdtsc_single=1` | ~74–126（仿真 min=74） | **`47e5bf27-range`**（`6770c7ca…`，`1 ≤ g_t1 ≤ 500`） |
| **PlanA（回退）** | `nohv_deconst=1 nohv_deconst_rdtsc_single=0`（= 二进制默认） | **500 精确** | 旧 `47e5bf27`（`== 500`）或 range 亦可 |
| legacy（诊断对照，非交付） | `nohv_deconst=0` | 500 | 旧 `47e5bf27`；行为逐字回 i3152 组合常数（500 / 200 / diff−B） |

- 「回退 PlanA 用 `rdtsc_single=0`」= 不传该参数（默认 0）或显式传 0。
- 不得在现场改 evaluator 门限：PlanB 只能配 `47e5bf27-range` 副本（`eval_scripts/V3_evaluator_47e5bf27-range.py`，sha `6770c7ca…`）；旧 `47e5bf27` 留档（`eval_scripts/V3_evaluator_47e5bf27_orig_ARCHIVE.py`）。

## 3. 既有参数默认值（同基线，勿与“窗口惯用 5 参”混淆）

| 参数 | 源码/二进制默认 | 窗口惯用 insmod 值 |
|---|---:|---:|
| `nohv_desc_trap` | 0 | 0 |
| `nohv_tf_dbfix` | 0 | 1 |
| `nohv_locky_B` | 3000 | 3000 |
| `nohv_locky_SLOPE` | 1500 | 200 |
| `nohv_locky_MIN` | 6000 | 2300 |
| `nohv_locky_FLOOR` | 5000 | 5000 |

（kvm.ko 侧：`nohv_rewind_adaptive` 默认 true=Y、`nohv_hpet_fastpath` 默认 off=N、`nohv_hpet_hits` read-only；本补丁不触。）

## 4. 与窗口 pin 的关系

- 窗口执行包（i3213 选项 B 变体等）的 `NEW_*` 常量须取 `kvm/V3_DECONST_KVM_BUILD_RECORD.txt` 的 V3 pair 值；
  `deconst` 参数字面量须含 `nohv_deconst=1 nohv_deconst_rdtsc_single=1`（PlanB）。
- 仍写 i3152（`00EC020E` 等）、i3196（`3F3C3968` 等）或默认不传 `rdtsc_single=1` 的执行包都会偏离 V3 口径。
- 窗口内任何参数改动均须记录并按 R6 收窗还原（回滚点见 BUILD_RECORD §5）。
