# GitHub README 素材汇总（供操作者撰写/更新 `lanting200/rayai-vfio-stack`）

生成：2026-12-30 18:2x CST（任务 11 / i3100）。push 由操作者执行；本包只备素材。
严禁把 pfx/私钥/口令写入任何报告/仓库/fact（见 `../SECURITY/`）。

## 1. 最新分数（UnderLens ul_detect v1.1.0-p8，A+ 档）

| 口径 | 轮次列表 | 最好 | 均值 | 备注 |
|---|---|---:|---:|---|
| full-72 / xsave 候选（88a8ab92，+xsave+level=13，i3067） | 90.91 / **95.65** / **95.65** / 94.73 / 94.72（全 S） | **95.65** | 94.33 | 4 项 XSAVE 5/5 PASS；顶棚 95.65 = 100−4.35 恒定 |
| full-72 / KVM 主线（62a7c46f，clampfix，i2977） | 88.67 / 92.13 / 92.50 | 92.50 | 91.10 | R3-only 84.29 A（25P/2W/3E，含 contention 2.31） |
| full-72 / xsave-off 复测（i3046） | 88.30 / 92.13 / 92.13 / 91.20 / 92.13 | 92.13 | 91.18 | — |
| full-72 / EBX8 私有 QEMU（0cbd02ba，36c，无 xsave，i3078） | 87.37 / 92.50 / 91.58；截图轮 91.20（4 轮含 shot） | 92.50 | 90.48（含 shot 90.66） | vmpcheck 36c 4/4 PASS；非 PASS 并集 12 == off8；Fisher 全 p≥0.128（对账见 `docs/ebx8_reconcile_i3107.md`） |
| **full-72 / 最终组合窗（A2 run.sh `9db22d7f`：+xsave/level=13/pin + EBX8 QEMU `0cbd02ba`，i3137）** | 90.53 / **95.28** / 94.35 / 94.72 / **95.28**（全 S） | **95.28** | **94.032**（median 94.72） | 主填 combo_2 = 95.28 S；5 轮方式 A 截图为证 |
| **full-72 / next rebuild（新 kvm pair `9687B612`/`00EC020E` + 整合 patch `ebf9308a` + A2 `9db22d7f` + EBX8 `0cbd02ba`，i3164）** | **95.65** / 94.73 / **95.28**（3 轮全 S） | **95.65** | **95.22**（median 95.28、min 94.73、max 95.65=顶棚） | candA/CAND-RULE 收益兑现；非 PASS 并集 6 ⊂ i3137 8 项；XSAVE 4 项 3/3 PASS；hpet 0/3 EXPOSED；窗后已 reverse 回旧对 |
| R3-only（testsign off 降级，备档） | 89.84 A（27P/1W/2E） | 89.84 | — | Ring-0 72 不可用；已放弃分支（与 84.29 非同一次运行） |
| 基线（修前） | full-72 63.59 C；R3-only 64.89 C（22/3/5） | — | — | — |

## 2. 残余项（95.65 顶棚的 4.35 恒定失分）

| 项 | 状态 | full-72 扣分 | R3-only 权重 | 说明 |
|---|---|---:|---:|---|
| `smp_dual_core_counter` | EXPOSED | 1.85 | 6.93 | accepted 不可修（跨核软件计数器，不读 TSC） |
| `r3_vanguard_platform_audit` | WARN | 1.14 | 3.24 | ci=0x280203，TestSign=1（testsign=Yes 主口径固有） |
| `r0_xcore_tsc_skew` | EXPOSED | 0.62 | — | 36 vCPU 跨核 TSC skew |
| `r0_ipi_and_nmi_audit` | WARN | 0.37 | — | IPI RTT 尾部 |
| `r0_below4g_arena_and_pmu_p7` | WARN（稳态） | 0.37 | — | PMU cp0 崩塌族；候选A 已否（fact 3112，不采用） |
| flaky（偶发）：p8 / pmu_root_freeze / contention / hpet | — | 0.56–3.26 / 0.92 / 0.93 | — | 见 `11_uldetect_hardening.md` §3–4；EBX8 四轮对账（失分构成 / 容差 / 回滚序）见 `docs/ebx8_reconcile_i3107.md` |

> **next rebuild（i3164，新 kvm pair）**：3 轮 95.65 / 94.73 / 95.28（全 S）；顶棚 95.65 = 100 − 4.35 同一固定残余
> （smp 1.85 + vanguard 1.14 + xcore 0.62 + ipi 0.37 + p7 0.37）；r2 −0.92（contention EXPOSED 4.19x）、
> r3 −0.37（contention WARN 2.67x）记既有 flake 谱系（i3014）；candA 首跑 PMU 塌缩 0/3、hpet 0/3 EXPOSED。
>
> **残余项 flake 口径（i3176/i3181 → i3188 定稿，详见 `docs/11_uldetect_hardening.md` §5.3）**：
> - `microarch_tlb_rsb` 子判据 >1000（i3164 r2 tlb_hit 7312.56 + rsb_post 23094.58、r3 tlb_hit 7684.59；i3137 r4 rsb_post 15389.74）=
>   gate（diff≥120000）host 抢占残因（非 new pair clamp 分支、非统计口径 bug）；severity 恒 PASS 0.84 不扣分 → **可接受 flake**；
>   Fisher p=0.446（i3137 1/5 vs i3164 2/3）。
> - pafish 51 OK / 7 traced / 0 FAIL（i3181 短窗 @uptime 15min，22:07:11）：第 7 条 traced=「Checking mouse speed」为 i3155 已知
>   RTT 鼠标 flake、可接受；与 52/6/0 基线差 1 条 traced → **已知偏离（0 FAIL），非回归**。
> - contention 3 轮 1P/1W/1E 记既有 flake 谱系（i3014）；al-khaser 270 行 / 234 GOOD / 4 BAD 基线；vmpcheck_p1 3/3 PASS。

**EBX8 相关残余与容差（i3107 对账，14 轮/17 轮统计）**

- 非 PASS 集：EBX8 4 轮并集 = **12 项**（8 恒定 + p7/p8/contention/hpet），与 xsave-off 并集**完全相同**，无 EBX8-only 新非 PASS；EBX8 对计分项 **0 修复、0 新 flake**。
- 87.37 那轮 = 92.50 − 5.13：PMU cp0 崩塌族 3.83（p7 0.93 + p8 3.27）+ hpet 0.93 + contention WARN 0.37（全为既有 flake 谱系）。
- hpet 两亚形态：eb1 = **pull**（err 8.34%）；shot = **raw_leak**（hpet_khz=2,585,656=1.126× kuser_tsc_khz，err 1314.85%，同轮 `tlb_hit=10104.7`）。归因（inferred）= `nohv_clamp_tsc` 的 RDTSCP 迁移 skip 洞（跨配置同源、非 EBX8 专属）；P2 non-applied 候选（**不进 F1**）。
- Fisher：ebx vs off8 / vs xs5 全部 p≥0.128；崩塌族 1/4 = 2/8 = 25%；hpet 2/4 vs 1/8（p=0.236）vs 池 2/13（p=0.219）。
- 5 轮容差与回滚触发：见 `docs/ebx8_reconcile_i3107.md` §5。

## 3. sha256 台账

| 产物 | sha256 |
|---|---|
| KVM 最终补丁（相对 pristine，980 行） | `e5d828d2f5c5b13c3ad695a841c43302a96664e766f1a2c58f47ddcf9a655016` |
| KVM 增量补丁（相对 nohv-dvfio 基线，298 行） | `6a371e8fae3d48303b5b9cee7c6fe57551dcb03f80e7b5aad504040513dee4ad` |
| KVM 基线补丁（参考） | `c4d889c915f19c1cc4c4a599e9325b694fe3e5d8663629c89395a4d74d1164ac` |
| vmx.c / vmx.h（head） | `630a0b63…` / `e6f0f01d…` |
| kvm-intel.ko / .ko.zst | `87253b0a…` / `f7ea9fac…`；**srcversion `65844268154C8CDC0768CF5`** |
| QEMU EBX=8 补丁（19 行） | `5813b025747c51f59291255a6670eaad6f6eabbf526c2846d0e8f25ba104e999` |
| 私有 QEMU 二进制（private_ebx8） | `0cbd02babb83cc4674e6adcfe27fd0c16d24a3da15eba8d5bf3031f2ed950c0c`（85,055,808 B） |
| QEMU 锚点（未动） | `1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3`（85,055,640 B） |
| run.sh 官方（36c） | `62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d` |
| run.sh xsave 候选 | `88a8ab92128779316587af478d4e4b0651b70ead98b6cc2b595b2df73b868e52` |
| run.sh 最终组合 A2（+xsave + level=13 + pin） | `9db22d7fafa5d7e633914670baf60fcdfc8d4f2a51be947b3d0cf60082d349e0` |
| 截图（i3137 组合窗 5 轮，主填 combo_2 95.28 S） | `f8c6bb1873935863e656aa2aad28afa87c6c56b5927daaba85d7d890a9f74939`（combo_2；combo_1=`5201989d…`、combo_3=`b4f8c893…`、combo_4=`0d2ed393…`、combo_5=`0781c305…`） |
| run.sh 8c 验收档 | `05912e22c8139fd738db2abab6320b11d7686cc91cdd48b10289df8fe1f293d2` |
| modprobe 参数 | `nohv_locky_B=3000 SLOPE=200 MIN=2300 FLOOR=5000`；nohv_tf_dbfix=1 |
| 截图（i3078 EBX8 轮 91.20 S） | `e1a7e928855936107536424d8492b312a361a185d8848a67da068b9e8a2cf1fa`（528,962 B） |
| next rebuild 整合 patch（candA + CAND-RULE，132 行） | `ebf9308a4fd1152530b3ef0a1ec0a6b519556a9c7959f1575f59d9ebc080fa35` |
| next rebuild 新 `kvm.ko` / `.zst` | `993003969dd40dfe5599ad30b1235e51d55f8bbd93c22a73780574e7455ed948` / `02b6148e6581d61abc2d128b71676294991e374e19ed30a125e36ad40334fb8f`；sv `9687B612A8DAC45AAF4083F` |
| next rebuild 新 `kvm-intel.ko` / `.zst` | `7a0df2fc02089994eb041f5c7aaacc326e0c607728474692a4cc7ccd4909ed99` / `e378665ec2ab58fb86dbc00988c9a7f01bf9576cc07b86a11d0c9bbd2cbcc206`；sv `00EC020E3AC3D0B497347B6`（须成对） |
| 截图（i3164 next rebuild 窗 3 轮） | `05753d64f4f722d1c6f6b0641824222b005e6e29373619df41468c9db0f35d90`（95.65 S）/ `95a61d6cb6d1c45bc6ca7fb1bcf306f97cd88b8b1be9ceaa52a141508d001c9a`（94.73 S）/ `a1ee4027ebd7742b04724d84d4089b8f89ff4ec8ef63194e0602d8d7be98cc68`（95.28 S） |

## 4. 截图路径列表（本机）

- `/var/lib/rayai/data/tasks/11/i3078/screenshots/ul_final_20261230_175436.png`
  （方式 A，guest CopyFromScreen，1280×800，对应轮 91.20 S）
- 同目录配对报告：`ul_report_i3078_shot.json` / `.md`、`MANIFEST.md`、`SHA256SUMS`
- 交付包副本：`../screenshots/`
- EBX8 四轮逐项对账（87.37/92.50/91.58/91.20；含 shot 轮）：`docs/ebx8_reconcile_i3107.md`
- 最终组合窗截图（i3137，5 轮，方式 A）：`/var/lib/rayai/data/tasks/11/i3137/screenshots/ul_final_20261230_200456.png`（90.53 S）、`...200507.png`（95.28 S，主填）、`...200517.png`（94.35 S）、`...200700.png`（94.72 S）、`...200710.png`（95.28 S）；交付包副本 `../screenshots/`（含配对 `ul_report_i3119_combo_{1..5}.{json,md}` 与 meta）
- next rebuild 窗截图（i3164，3 轮，方式 A）：`/var/lib/rayai/data/tasks/11/i3164/screenshots/ul_final_20261230_211141.png`（95.65 S）、`...211152.png`（94.73 S）、`...211202.png`（95.28 S）；交付包副本 `../screenshots/`（含配对 `ul_report_i3164_combo_{1..3}.{json,md}` 与 meta，见 `screenshots/MANIFEST.md`）

## 5. 关键结论一句话（可直接用于 README）

- KVM：RDTSCP clamp（i2957）+ i2964 clampfix 将 ul_detect 从 63.59 C → 92.50 S；
  顶层补丁 `kvm/FINAL_kvm-7.0.0-48-nohv-dvfio_head.patch`，`patch -p1 --dry-run` 通过。
- XSAVE：run.sh 改 `+xsave` + `level=13`（88a8ab92）→ 95.65 S（4 项 XSAVE 5/5 PASS，+3.15）；
  代价是 CPU-Z Max CPUID level 0xB→0xD（与 Westmere 身份不自洽，作为增强档取舍记录）。
- EBX=8：QEMU 私有补丁把 CPUID.1:EBX[23:16] 夹到 8（拓扑叶不变），36 vCPU 下
  vmpcheck_p1 从 0xDEADC0DE 恢复 4/4 PASS；锚点 1007a416 与官方 run.sh 均不改。
  ul_detect full-72 四轮 87.37 / 92.50 / 91.58 / 91.20（shot）逐项对账：顶棚 92.50，
  非 PASS 并集 = 12 项与 xsave-off 相同，Fisher 全 p≥0.128 → **EBX8 不引入新计分 flake、不修计分项**；
  价值在 36c 下 vmpcheck PASS 与不回归（详见 `docs/ebx8_reconcile_i3107.md`）。
- 五工具/GPU/CPU-Z 均不回归；1408/1409 既有 met 证据链保持可复现。
- **最终组合窗（i3137）**：A2 run.sh（`9db22d7f`：+xsave + level=13 + pin）+ EBX8 QEMU `0cbd02ba`，
  full-72 5 轮 **90.53 / 95.28 / 94.35 / 94.72 / 95.28**（全 S；mean 94.032 / median 94.72 / best 95.28）；
  候选A 已否（fact 3112，组合窗未含）；5 轮方式 A 截图已入 `screenshots/`。
- **next rebuild（i3164，新 kvm pair `9687B612`/`00EC020E`，整合 patch `ebf9308a`）**：3 轮
  **95.65 / 94.73 / 95.28**（全 S；mean 95.22 / median 95.28 / min 94.73 / max 95.65=顶棚）；
  candA（首跑 PMU 塌缩 0/3）+ CAND-RULE（hpet 0/3 EXPOSED）收益兑现；非 PASS 并集 6 ⊂ i3137 8 项；
  窗后已 reverse 回旧对；3 轮方式 A 截图入 `screenshots/`；i3181 短窗已补齐（i3188 落值；见 `docs/SHORTWIN_TBD_CHECKLIST.md`）：
  pafish 51/7/0（第 7 条=已知 mouse-speed flake）、al-khaser 270/234/4、vmpcheck×3 3/3 PASS、
  guest 还原态 testsigning=Yes/nointegritychecks=Yes/hvlaunch=Off/驱动 74a49574/ROOT_RAYAI=0、CPUID 探针 0xB sub1 EBX=0x24。
  验收窗用 new kvm pair；当前 live 已 R6 reverse 回旧对 95F9EB6F/6584426815 + 官方 run.sh `62a7c46f`。

## 6. 审计口径注记（i3116 审计 → i3117 落包）

- 84.29（R3-only，i2977）= **25P/2W/3E**；扣分合计 15.71 = smp 6.93 + vanguard 3.24 + cpuid_prefix_edge 2.31 +
  r3_multicore_cpuid_contention 2.31 + seh 0.92。`27P/1W/2E` 仅适用于 testsign-off 的 **89.84**（i3021，另一运行）。
- vanguard full-72 为 **score 1.70 / max 2.84 → 扣分 1.14**（1.70 是得分，不是扣分）。
- nohv33 `28P/0F/2S（A+ 允许 vmx_detected_2）` ≡ 实测 `27P/1F(vmx_detected_2)/2S`（等价，非回归）。
- 详见 `ADDENDUM_i3117_name_sha_audit.md` 与 `name_sha_ledger_i3116.tsv`；i3005 两件名实不符副本不在本包内。
- 2026-12-30 19:5x CST（i3125）：本包新增 `docs/ebx8_reconcile_i3107.md` + `ADDENDUM_i31xx_ebx8_reconcile.md`，
  并更新本文件与顶层 README 的分数时间线/残余项小节；MANIFEST 重算、重启冻结（supersedes i3117 冻结记录，
  i3117 记录保留在 `tasks/11/i3117/04_FREEZE_RECORD_i3117.txt`）。数字口径无变更。
- 2026-12-30 20:5x CST（i3137）：最终组合窗 fill_final 冻结（主填 combo_2 95.28 S，5 轮 90.53/95.28/94.35/94.72/95.28，
  mean 94.032 / median 94.72 / best 95.28）；候选A 已否（fact 3112，组合窗未含），正文措辞改为
  “A2 run.sh（+xsave + level=13 + pin）+ EBX8 QEMU”；详见 `ADDENDUM_i3137_final_freeze.md`。
- 2026-12-30 21:3x CST（i3177）：并入 i3164 next rebuild 实测窗（3 轮 95.65/94.73/95.28，新 kvm pair）结果与 12 件截图；
  §10.6 的 8 个 NR 槽位由 `tools/fill_next_rebuild.py` 填入；短窗待填原留 `[TBD-SHORTWIN]`（`SHORTWIN_TBD_CHECKLIST.md`）；
  详见 `ADDENDUM_i3164_next_rebuild_window.md`。
- 2026-12-30 22:2x CST（i3188）：i3181 短窗补齐 `[TBD-SHORTWIN]` 全部 6 项并落值（pafish 51/7/0、al-khaser 270/234/4、
  vmpcheck×3 3/3、guest 还原态、CPUID 探针 0xB sub1 EBX=0x24/0x80000008 ECX=0、contention 未做）；残余/flake 口径入
  `11_uldetect_hardening.md` §5.3；终值包 95 文件 apply 到 `tasks/11/DELIVERY_FOR_GIT`（supersedes i3137 冻结，备份留 i3188）。

## 7. EBX8 四轮对账摘要（i3107 → i3125 落包，详见 `docs/ebx8_reconcile_i3107.md`）

| 轮 | total | 评级 | P/W/E | 相对 92.50 顶棚 | 失分构成 |
|---|---:|---|---|---:|---|
| eb1 | 87.37 | A | 60/4/8 | −5.13 | PMU cp0 崩塌族 3.83（p7 0.93 + p8 3.27）+ hpet 0.93（pull）+ contention WARN 0.37 |
| eb2 | **92.50** | S | 63/4/5 | 0（顶棚） | —（100 − 恒定 7.13 − p7 稳态 WARN 0.37） |
| eb3 | 91.58 | S | 62/4/6 | −0.92 | contention EXPOSED 0.92（4.18x） |
| shot | 91.20 | S | 61/5/6 | −1.30 | hpet 0.93（raw_leak：2,585,656 kHz）+ contention WARN 0.37 |

- 4 轮 mean 90.662 / median 91.39；3/4 S；与 off8（8 轮 mean 91.149，顶棚 92.50）同分布。
- 顶棚 92.50 = 100 − 7.50（恒定 8 项 7.13 + p7 WARN 0.37）；xsave-on 顶棚 95.65 另含 4 个 XSAVE 项 +3.15。
- 非 PASS 并集 12 == off8 并集；60/72 项 4/4 PASS 满分；Fisher（ebx vs off8 / vs xs5）全部 p ≥ 0.128。
- 组合窗（F1）EBX8 相关验收判据 B1–B7、flake 容差、回滚触发序见 `docs/ebx8_reconcile_i3107.md` §5。
