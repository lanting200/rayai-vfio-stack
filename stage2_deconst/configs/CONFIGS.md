# configs · run.sh 候选 / 模块参数 / A+ 8c-36c 两档说明

生成日期：2026-12-30（任务 11 / i3100 最终 GIT 交付包）

## 1. run.sh 版本台账

| 文件 | 字节 | sha256 | 相对 62a7c46f | 状态 |
|---|---:|---|---|---|
| `run.sh.orig_62a7c46f` | 12059 | `62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d` | — | 官方 A+ 日用 36c 配置（现行 baseline / 复现档） |
| `run.sh.xsave_candidate_88a8ab92` | 12068 | `88a8ab92128779316587af478d4e4b0651b70ead98b6cc2b595b2df73b868e52` | 2 hunk（L60 `-xsave`→`+xsave`；L132 `-cpu ...` 追加 `,level=13`） | **增强档候选**（i3067 五轮实测，全 S） |
| `run.sh.candA2_combo_9db22d7f` | 14373 | `9db22d7fafa5d7e633914670baf60fcdfc8d4f2a51be947b3d0cf60082d349e0` | xsave 88a8ab92 + host pin（i3014，CPU0..7 pin host 0..7 + renice）+ `debug-threads=on` | **最终组合窗 A2 run.sh**（i3137 五轮 90.53/95.28/94.35/94.72/95.28，全 S；diff=`run.sh.candA2_combo.diff`） |
| `run.sh.8c_acceptance_05912e22` | 12057 | `05912e22c8139fd738db2abab6320b11d7686cc91cdd48b10289df8fe1f293d2` | 1 hunk（L133 `-smp 36,...`→`-smp 8,sockets=1,cores=4,threads=2`，`-m 54G` 不变） | 8c 验收档（vmpcheck 8c 归因 A/B 用；有 EBX8 后可回退备档） |
| `run.sh.pin_candidate_3014.diff` + `host_pin_vcpu0_7_i3014.sh` | — | 候选 `run.sh.pin_candidate` sha `3c3c6145029d69d9ba5d9dbc4230fe3e642298133a8ffd06b93e9fe2a72fb54c` | 1 hunk（QEMU 后台起 + 把 guest CPU0..7 的 `CPU N/KVM` 线程 `taskset` 到 host 0..7 + `renice -5`） | **NON-APPLIED 候选**（contention 稳定化；未采纳） |

### 1.1 xsave 候选 diff（`run.sh.xsave_candidate.diff`）

```diff
@@ -57,7 +57,7 @@
-CPU_FEATURES="...+rdtscp,...,-bmi1,-bmi2,-xsave,-fsgb...
+CPU_FEATURES="...+rdtscp,...,-bmi1,-bmi2,+xsave,-fsgb...
@@ -129,7 +129,7 @@
-  -name win11-vfio541 ... -cpu "$CPU_MODEL,...,$CPU_FEATURES"
+  -name win11-vfio541 ... -cpu "$CPU_MODEL,...,$CPU_FEATURES,level=13"
```

要点：`+xsave` 单独不够（`level` 仍 0xB 时 leaf 0xD 是回退叶、OSXSAVE 位不置），
必须同时 `level=13`（0xD）。i3067 实测：`xgetbv2_exc` / `xsetbv_exc`
由 `0xc000001d`(#UD) 变 `0xc0000005`(#GP)，`xcr0_sz=576/576`，`max_basic_leaf=13`，
osxsave=true，xcr0=0x3；4 项 XSAVE 目标项 5/5 PASS（full-72 +3.15）。
代价：CPU-Z Max CPUID level 0xB→0xD（唯一可见身份变化），与 Westmere/L5630
本无 XSAVE 存在固有不自洽（评测口径见 docs）。

### 1.2 两档说明（8c 验收 / 36c 日用）

- **36c54g 日用档** = `run.sh.orig_62a7c46f`（`-smp 36,sockets=1,cores=18,threads=2 -m 54G`）。
  资源利用率 90%。vmpcheck 因 36c leaf1 EBX[23:16]=0x40 而报 0xDEADC0DE ——
  由私有 QEMU EBX=8 补丁（`../qemu/`）解决，36c 下已 4/4 PASS。
- **8c 验收档** = `run.sh.8c_acceptance_05912e22`（`-smp 8,cores=4,threads=2`，`-m 54G` 不变）。
  1408 A 档 evaluator `47e5bf27` 的 GATE_SMP 固定为 8c、GATE_MAX_BASIC_LEAF=0xB，
  其既有 met 证据只消费 8c gate 运行（W1-r2），**不要**用 36c 重跑 gate 证据，也不要把
  xsave（level=13）证据回灌 1408 gate（会 `cpuid_max_basic_leaf` FAIL）。
- **两档不得混用 sha 记录**；官方 36c 与 8c 副本成对记录（62a7c46f / 05912e22）。
- 1409 W3 evaluator `3535bcc2` / W2-W3 执行器只 pin 锚点私有 QEMU `1007a416…` +
  `baseline/original.sha256`（`06851ee2…`，10 行，不含 run.sh/QEMU）；用新目录
  `private_ebx8/` + root 内 export QEMU_BIN* 不触 baseline、不破坏 1408/1409 可复现性。

## 2. 模块参数

`99-kvm-nohv-locky.conf`（拷贝自 `/etc/modprobe.d/99-kvm-nohv-locky.conf`）：

```
options kvm_intel nohv_locky_B=3000 nohv_locky_SLOPE=200 nohv_locky_MIN=2300 nohv_locky_FLOOR=5000
```

- 其它 runtime 参数（live）：`nohv_tf_dbfix=1`、`nohv_desc_trap=0`；
  kvm 侧 `nohv_hpet_fastpath=N`（默认关闭）、`nohv_hpet_hits=0`。
- 说明：`B/SLOPE/MIN/FLOOR` 为 i112 序列感知 RDTSC clamp（rule 3 Locky 递增与 rule 4 cap）参数；
  i2964 clampfix 起 RDTSCP 路径**禁用 rule 3**，rule 1+2 cap = `min(500*cnt, 5000)`。
  最终 `kvm-intel` 模块 srcversion `65844268154C8CDC0768CF5`（zst sha `f7ea9fac…`）。
- next rebuild 新 pair（i3164 窗实测，见 `../kvm/KVM_PATCH_NOTES.md` §4）：kvm sv `9687B612A8DAC45AAF4083F` /
  kvm-intel sv `00EC020E3AC3D0B497347B6`，必须成对替换；i3164 实测后已 reverse 回旧对（现行 live 仍为上条）。

## 3. 应用/校验/回滚脚本

见 `../eval_scripts/`：
- xsave：`xsave_02_apply_runsh_xsave_root.sh` → `xsave_03_verify_runsh_state.sh` →
  `xsave_04_restore_official_runsh_root.sh`（校验 62a7c46f → 备份
  `run.sh.bak_xsave_i3024_<ts>` → patch → 校验 88a8ab92；窗/VM 在跑时拒绝）。
- 官方 run.sh 不得原地改；每次候选应用后均需按 R6 收窗并还原 62a7c46f。
