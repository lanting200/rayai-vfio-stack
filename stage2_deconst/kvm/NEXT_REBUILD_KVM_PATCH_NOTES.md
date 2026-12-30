# KVM 补丁 · next rebuild 增量说明（candA + CAND-RULE 单一整合 patch）

生成：2026-12-30（任务 11；i3140 整合 → i3152 应用态编译 → i3158 next-rebuild 预置副本）
状态：**已在 i3164 next rebuild 窗实测**（2026-12-30 21:06:08–21:23:59 CST；3 轮 full-72
**95.65 / 94.73 / 95.28** 全 S）并已 `reverse` 回旧对；本文件原为 i3158 预置登记，i3161 rebase 并入本包，
i3177 终值预备副本补记实测结果（见 §5）。
适用基线：**上一版 head**（= `FINAL_kvm-7.0.0-48-nohv-dvfio_head.patch`，sha `e5d828d2…` 所对应的
权威 source 树 `tasks/10/i2688/build/sandbox_v3_F` 基线态）

## 1. 本增量补丁（相对上一版 head 基线）

| 项 | 值 |
|---|---|
| 文件 | `kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff` |
| 行数 | 132 行（= candA 71 行 + CAND-RULE 61 行，逐字拼接；8 个 hunk） |
| sha256 | `ebf9308a4fd1152530b3ef0a1ec0a6b519556a9c7959f1575f59d9ebc080fa35` |
| 来源 | `tasks/11/i3140/02_combined_next_kvm_rebuild.diff`（原样拷贝，逐字节一致） |
| 应用 | `cd <tree> && patch -p1 --batch < kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff` |
| 反向 | `cd <tree> && patch -p1 -R --batch < kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff` |
| 顺序 | candA（x86.c / pmu.c / kvm_host.h）→ CAND-RULE（vmx.c）；文件不相交，顺序无关 |
| 真实树 dry-run | **rc=0**（i3140 `03a_REALTREE_DRYRUN`；i3158 独立复验 `03_combined_patch_dryrun_reverify_i3158.out`：`DRYRUN_RC=0`，树 hash 前后不变） |

### 1.1 基线（"上一版" head）四件 sha256（+ 未涉及件）

| 文件 | 基线 sha256（应用前） | 应用后 sha256（scratch 实测，i3140） |
|---|---|---|
| `arch/x86/kvm/x86.c` | `48ed4923fddaf9760a49dd2cf203c9af0136ec95557fa45ebc29f6ffc2f8ab86` | `0c10eaa2583ba60e2526962368a4b92eadfc90f9df20a042296d7e5e12fc8ee3` |
| `arch/x86/kvm/pmu.c` | `3b2b488a0bf8280ff42f1fab0d488584b16c843ea7cf178d81e23c33ce6652ec` | `8d3066a4346ef18c58f9ab079bc56ede3f94bfc03e695cb460de8e384e589c7c` |
| `arch/x86/include/asm/kvm_host.h` | `a55ffbda9aa66bc4a058fefc26280e0efb470eecdea8dc250b8d9083d8050ca2` | `a3248a4bb7e8de4fbf55b18ee4afc3339bfc9be1a116023f01772bcd0834aa43` |
| `arch/x86/kvm/vmx/vmx.c` | `630a0b639286b84829efbb7391035e90451f2e7288ff4231767c13110074db6b` | `23c94e1d8bcaf38853b9f9bf2d2906f7d653ea9651a9ea5bd0ea38027845706e` |
| `arch/x86/kvm/vmx/vmx.h`（未涉及） | `e6f0f01dd4d27f7af39420da3fdfbf166495dfaa4f3338d5289a8e81c648c90a` | 不变 |

> 反向（`-R`）必须逐字节回上表"基线 sha256"（i3140 `03b_SCRATCH_APPLY_REVERSE` 已实测
> `REVERSE_BACK_TO_PRISTINE=YES`；i3152 编译完成后亦已 reverse 回基线并复验 dry-run rc=0）。

## 2. 变更摘要（人读）

### 2.1 candA（i3123，71 行；x86.c 2 hunk + pmu.c 2 hunk + kvm_host.h 1 hunk）

- 根因（i3121/i3113）：`kvm_nohv_cpuid_rewind()` 对 KVM 固定计数器 `pmc->counter` 的无保护递减
  （`!pmu_read` 分支 `-= 1400`；`pmu_read` 分支 `+= (s64)(lr - x - cur)` 且三计数器共用一个 `lr`）
  把 `(counter + perf_value) & (2^48-1)` 推过 0 回绕成 `2^48 - k`；每窗首跑（perf 刚建立、可见值仅 ~19.6k）必触发 →
  `r0_below4g_arena_and_pmu_p7` / `r0_p8_wrmsr_if1_3val` / `r0_pmu_root_freeze_channel` 的 PMU cp0 崩塌。
- 修复：per-counter 可见值预算夹紧——`pmc->nohv_rewind_budget >= 1400` 才扣 1400，且 budget 同步 −1400；
  `pmu_read` 分支 `if (x > lr) x = lr;` 并 `budget = lr - x`；`pmc_write_counter()` / `kvm_pmu_reset()` 清 budget；
  `struct kvm_pmc` 新增 `u64 nohv_rewind_budget`（kvm_host.h 布局：`kvm_pmc` 64→72 B、`kvm_pmu` 904→992 B、
  `kvm_vcpu` +88 B → **kvm.ko 与 kvm-intel.ko 必须同批重建/成对替换**；kvm-asm-offsets 需重生成，
  `VMX_spec_ctrl` 7176→7240）。
- 仿真（i3123/i3128）：消除 3/3 首跑 48-bit 回绕塌缩、正常轮 10/10 不变、400 步无 wrap。

### 2.2 CAND-RULE（i3126，61 行；vmx.c 3 hunk）

- 根因（i3072 模型 + i3126 定量复现）：`nohv_clamp_tsc()` 的 `cpu != nohv_clamp_cpu → skip → out = real`
  洞，在 guest 线程跨 pCPU 迁移时让 RDTSCP 读真实 TSC → `r0_hw_timers_pm_hpet` 的 raw_leak 亚形态
  （hpet_khz≈1.126× 真实 TSC）与同轮 `microarch_tlb_rsb` 大值（10104–25626，正常 ~200）。
- 修复：迁移不再 `out=real`；新增 `migrated` 分支按同源 cap（`min(500·ccnt, 5000)` / 200）合成
  `out = last_pmu_val + min(diff, cap)`（负 skew 走 cap 不回退）；`ccnt >= 16` skip 与 `diff >= 120000`
  长窗 raw 保留。
- 仿真（i3126/i3138）：不迁移时与 live 同值；迁移注入下 hpet 回 172,003、tlb/rsb 回 200。

### 2.3 与上一版 patch 的关系

- 上一版（i3125 冻结包内）：`FINAL_kvm-7.0.0-48-nohv-dvfio_head.patch`（980 行，sha `e5d828d2…`）、
  `INC_from_nohv-dvfio_to_head.patch`（298 行，sha `6a371e8f…`）——**不含** candA / CAND-RULE。
- 本增量补丁 = 上一版 head 基线 → next rebuild head；**未改动**上一版两个 patch 文件（原样保留）。
- 组合约束：本整合包 **不进 F1（i3137 组合窗）**；下一窗按 next rebuild runbook 顺序执行
  （apply → `make -j16 M=arch/x86/kvm modules` → zst 备份替换 → modprobe 参数沿用
  `nohv_tf_dbfix=1 nohv_locky_B=3000 nohv_locky_SLOPE=200 nohv_locky_MIN=2300 nohv_locky_FLOOR=5000`
  → full-72 复测判据与回滚点）。
- 构建产物台账（staged，成对）：见 `kvm/NEXT_REBUILD_KVM_BUILD_RECORD.txt`（i3152 编译）。
- **GATE2 `nice` bug 修复引用（i3147 → i3119/02）**：next rebuild 窗起窗必须用 patched 02
  `tasks/11/i3119/10_02_open_window_combo_root.patched.sh`（sha `eec9b454…`）；
  1-hunk diff `tasks/11/i3119/10_02_gate2_nice_fix.diff`（sha `3158209f…`）；
  ADDENDUM `tasks/11/i3119/10_ADDENDUM_i3147_gate2_fix.md`；
  i3147 补充自测 `03_selftest_gate2_fix.sh` + `03_selftest_gate2_fix.out`（PASS=28 FAIL=0 SELFTEST_GATE2_OK）。
  根因：宿主 procps-ng 4.0.4 的 `ps -o nice= -p TID` 对非线程组 leader 的 QEMU `CPU n/KVM` 线程恒空 rc=1
  → 旧 GATE2 假失败 rc24；修复 = 读 `/proc/<tid>/stat` 第 19 字段（回退 `ps -L -o tid=,ni= -p $QPID`，再回退旧写法）。

## 3. 复验记录（i3158 独立复核，零窗口只读）

```
# tree before/after 均等于基线四件 sha（见 §1.1）
$ cd /var/lib/rayai/data/tasks/10/i2688/build/sandbox_v3_F
$ patch -p1 --batch --dry-run < tasks/11/i3140/02_combined_next_kvm_rebuild.diff
checking file arch/x86/kvm/x86.c
checking file arch/x86/kvm/pmu.c
checking file arch/x86/include/asm/kvm_host.h
checking file arch/x86/kvm/vmx/vmx.c
DRYRUN_RC=0
```
（完整输出见 `tasks/11/i3158/03_combined_patch_dryrun_reverify_i3158.out`；未改树、未编译。）

## 4. 红线

- 不改 live 模块 / live zst / 官方 run.sh `62a7c46f` / 锚点 QEMU `1007a416` / evaluator 门限；
- 不碰 `/root/vfio541-final-backup-20261230` 与 `/root/vfio541-native`；
- 不复制 1.9G 内核树；
- 本补丁内不含任何 pfx / 私钥 / 口令。

## 5. i3164 实测结果（next rebuild 窗，2026-12-30）

- 应用：新 pair 成对装载（kvm sv `9687B612A8DAC45AAF4083F` / kvm-intel sv `00EC020E3AC3D0B497347B6`；
  zst `02b6148e…` / `e378665e…`；解压 sha `99300396…` / `7a0df2fc…`）→ A2 run.sh `9db22d7f`
  + private_ebx8 QEMU `0cbd02ba` 起窗 → 3 轮 full-72 → 21:23:50 收窗、21:24:08 reverse 回旧对
  （kvm `95F9EB6F…` / kvm-intel `6584426815…`；baseline `06851ee2…` 10/10 OK）。
- 结果：**95.65（67/3/2）/ 94.73（66/3/3）/ 95.28（66/4/2）** 全 S；mean 95.22、median 95.28、min 94.73、
  max 95.65（顶棚 = 100 − 4.35 固定残余）。
- 候选收益：candA 首跑 PMU 塌缩 0/3（cp0=0.000、p8 3.27×3、pmu_root_freeze 3.26×3、p7 WARN 0.56×3）；
  CAND-RULE hpet 0/3 EXPOSED（err 1.98–3.50%、rd=200）；非 PASS 并集 6 ⊂ i3137 8 项、无新增。
- 观察（非阻断）：`microarch_tlb_rsb` 子判据 2/3 轮 >1000（仍 PASS 0.84，交 i3176）；contention 3 轮 1P/1W/1E
  （既有 flake 谱系）；pafish64 / vmpcheck×3 / guest 还原态待短窗补测（`docs/SHORTWIN_TBD_CHECKLIST.md`）。
- 详情：`../docs/ADDENDUM_i3164_next_rebuild_window.md`、`../docs/11_uldetect_hardening.md` §10.6/§10.8。
