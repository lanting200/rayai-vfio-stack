# QEMU 补丁 · nohv_cpuid1_ebx_lp8.diff（CPUID.1:EBX[23:16] 夹到 8）

生成日期：2026-12-30（任务 11 / i3100 最终 GIT 交付包）
QEMU 版本：10.2.1（私有构建树）

## 1. 补丁

| 项 | 值 |
|---|---|
| 文件 | `nohv_cpuid1_ebx_lp8.diff`（19 行，909 B） |
| sha256 | `5813b025747c51f59291255a6670eaad6f6eabbf526c2846d0e8f25ba104e999` |
| 目标文件 | `target/i386/cpu.c`（QEMU 10.2.1），hunk `@@ -7917,6 +7917,16 @@`；插入点 = 函数内 `if ((IS_INTEL_CPU(env) || IS_ZHAOXIN_CPU(env))) {` 之后、`num = 1 << apicid_pkg_offset(topo_info);`（line 7919）之下，新增 `num = MIN(num, 8);`（line 7929） |
| 源文件路径 | `/var/lib/rayai/data/tasks/10/i1814/work/src/qemu-10.2.1/target/i386/cpu.c` |
| cpu.c 前/后 sha256 | `db07b2cc4bcb4128b718d5edcd82f421d3da748c584dffef6cc6e38da8423ed8` → `e1044384724ec9573284fd6b78b957dd20112eb1d65de635540c6e729a378e14` |

补丁逻辑：当 guest 处于 Intel/Zhaoxin CPU 模型时，把 CPUID.1:EBX[23:16]
（package 内可寻址逻辑处理器 ID 上限）夹到 8（`num = MIN(num, 8)`），
只改该一叶取值的钳位；拓扑叶（0xB、0x80000008.ECX、leaf 4）与 ACPI
MADT/SRAT 枚举不变。

原因：vmpcheck_p1 的 leaf-1 签名常量把 `CPUID.1:EBX[23:16]` 折叠进去；
36 vCPU（1 socket × 18C × 2T，pkg_offset=6 → 64=0x40）下样本确定性退出
`0xDEADC0DE`，8 vCPU（1×4C/2T → 0x08）时 PASS（i3003/i3022/i3076）。
打补丁后 36c 下该字节=8 → `vmpcheck_p1` 4/4 PASS（i3078，EXIT=0，
IsProtected=1 / IsVM=0 / IsDebugger=0），WMI 仍 18C36T。

## 2. BUILD_RECORD（i3078 构建）

来源：`BUILD_RECORD.txt`（i3068 产出，i3078 窗实际使用）

```
TS=20261230_174315
NEW_QEMU_BIN=/var/lib/rayai/data/tasks/10/i1814/private_ebx8/qemu-system-x86_64
NEW_QEMU_SHA256=0cbd02babb83cc4674e6adcfe27fd0c16d24a3da15eba8d5bf3031f2ed950c0c
NEW_QEMU_BYTES=85055808
NEW_QEMU_VERSION_LINE=QEMU emulator version 10.2.1
ANCHOR_PATH=/var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64
ANCHOR_SHA256=1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3
ANCHOR_SIZE=85055640
ANCHOR_SHA256_AFTER=1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3
CPU_C_SHA_BEFORE=db07b2cc...
CPU_C_SHA_AFTER=e1044384...
BUILD_CMD=ninja -C /var/lib/rayai/data/tasks/10/i1814/work/src/qemu-10.2.1/build -j16 qemu-system-x86_64
BUILD_RC=0
```

要点：
- 新二进制 `0cbd02ba…`（85,055,808 B）放在**新目录** `private_ebx8/`，保 basename
  `qemu-system-x86_64`，**不覆盖**锚点 `1007a416…`（85,055,640 B）。
- 锚点 `1007a416…` 未被改动；A 档 evaluator 只校版本串 10.2.1，W2/W3 执行器
  与 `baseline/original.sha256` 只 pin 锚点路径 → 私有 QEMU 放新目录不破坏
  1408/1409 可复现性（fact 3066）。
- 使用方式：必须在 root 起窗脚本内 `export QEMU_BIN` / `QEMU_BIN_SHA256`
  （`sudo env_reset` 会剥掉 caller env；官方 run.sh 62a7c46f L31–36 用
  `${QEMU_BIN:-…}` 覆盖并 fail-closed 校 sha）。见 `../eval_scripts/ebx8_03_open_window_root_fixed.sh`。
- i3068 原始 03 脚本的 `ENV_HITS` 检查有 bug（`grep -c '^QEMU_BIN='` 恒 1），
  i3078/i3095 用 1 行修正副本 `ENV_HITS="$(env | grep -c '^QEMU_BIN')"`；本包
  `ENV_HITS_FIX.patch` 为对应 1-hunk 补丁（不改锚点与官方 run.sh）。

## 3. 窗测结果（i3078，36 vCPU，单变量）

- cpuid_probe：`leaf1 EBX LP_BITS23_16=0x08`、`LOW24=0x080800`；`leaf0xB sub1 EBX=0x24`；
  `0x80000008 ECX=0x6023`；WMI `Cores=18 Logical=36`。
- `vmpcheck_p1`：4/4 PASS（EXIT=0，IsProtected=1，IsVM=0，IsDebugger=0）。
- `ul_detect` full-72：87.37 A / 92.50 S / 91.58 S（另截图轮 91.20 S）；非 PASS 项与
  基线同集、无新增。
- 五工具：nohv33 27P/1F(vmx_detected_2 允许)/2S；hvdet 3/4；al-khaser 270 行/234G/4B；
  pafish 52 OK/6 traced/0 FAIL（uptime=27min）；GPU 4× code0 / CUDA mismatch=0；
  CPU-Z 身份不变（L5630 / 6.C.2 / Max CPUID level 0xB）。

## 4. 构建/回滚脚本

- 构建：`../eval_scripts/ebx8_01_build_private_qemu_ebx8.sh`（含无窗 guard：GUARD/qemu/
  swtpm/并发 ninja 拒绝；备份 cpu.c → apply → ninja → install 到 private_ebx8/ → BUILD_RECORD）。
- 回退：`../eval_scripts/ebx8_02_revert_build_ebx8.sh`（恢复 cpu.c 备份/反向 patch，重编回锚点
  1007a416，`--quarantine-new` 可移走 private_ebx8；锚点全程不动）。
- 验证：`../eval_scripts/ebx8_04_verify_state.sh`、`../eval_scripts/ebx8_07_cpuid_probe.ps1`。
