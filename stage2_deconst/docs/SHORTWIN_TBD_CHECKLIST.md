# SHORTWIN · 短窗补测 `[TBD-SHORTWIN]` 清单（i3177 终值预备副本 → i3188 终值冻结）

生成：2026-12-30（i3177 零窗口只读 prep；i3188 落值）。
状态：**已填（i3181 短窗 22:07–22:14 CST 实测 → i3188 终值冻结）** —— 下表 6 项原 `[TBD-SHORTWIN]` 占位已全部替换为
i3181 短窗实测值（证据：`tasks/11/i3181/30_LEDGER_i3186_SHORTWIN_CLOSE.md`、`cmd-output/`、`fetched/`）；
`grep -rn 'TBD-SHORTWIN' .` 仅余说明文字/历史注记（无数字占位）。

## 0. 槽位终值一览（原 `[TBD-SHORTWIN]`）

| # | 槽位 | 终值（i3181 短窗实测） | 出现位置 | 证据 |
|---|---|---|---|---|
| 1 | pafish64 | **51 OK / 7 traced / 0 FAIL** @uptime=15min（22:07:11）；第 7 条 traced=「Checking mouse speed」（6 条基线 traced + 该条）；i3155 已知 RTT 鼠标 flake、可接受；**非 52/6 基线、记已知偏离**（0 FAIL） | `docs/11_uldetect_hardening.md` §10.7 / §10.6 `regress_conclusion`；`docs/ADDENDUM_i3164_next_rebuild_window.md` §3 | `i3181/cmd-output/04_guest_pafish.out`、`fetched/i3174_pafish.txt`（3966 B sha `afd0dc75…`） |
| 2 | al-khaser 全量 | **270 行 / 234 GOOD / 4 BAD**（= 基线，无新增；110 s；ALK_ANALYSIS_DONE=1）；BAD 4 项=基线（mouse movement / lack of user input / Hyper-V driver objects / Hyper-V global objects）；「RDTSC Locky trick」「RDTSC which force a VM Exit (cpuid)」GOOD → 不复现 i3164 首跑 5 BAD，印证 i3171 负载敏感 flake | 同上 | `i3181/cmd-output/14_alk_full.out`、`fetched/i3174_alk_full_stdin.txt`（27057 B sha `f57e785c…`） |
| 3 | vmpcheck_p1 ×3 | **3/3 PASS**（EXIT=0；每轮 IsProtected=1 / IsVM=0 / IsDebugger=0） | 同上 | `i3181/cmd-output/11_vmpcheck_x3.out`（3 文件同 sha `706cadca…`） |
| 4 | guest 还原态（03j） | testsigning=Yes / nointegritychecks=Yes / hypervisorlaunchtype=Off；`UlDetectDrv.sys` 41968 B sha `74A49574A1EAF0DC4388F60A82657934F776A988C80C8E1F32E3358DAF179345`；`sc query UlDetectDrv`=1060（服务未安装）；ROOT_RAYAI_COUNT=0 / PUB_RAYAI_COUNT=0；MACHINE=`DESKTOP-7K2M4Q` | 同上 | `i3181/cmd-output/13_restore_state.out` |
| 5 | CPUID 探针补齐（P2） | leaf 0xB sub1 EBX=0x24(36) / ECX=0x201；leaf 0x80000008 EAX=0x3028 ECX=0；leaf 0xD EAX=3 EBX=0x240 ECX=0x240；MAX_BASIC_LEAF=0x0000000d；leaf1 EBX=0x02080800（LP 0x08）；WMI 18C36T=True；CPU-Z L5630/6.C.2/6.2C/B1/VT-x/AES/L3 16MB | 同上 | `i3181/cmd-output/12_cpuz_leaf.out`、`fetched/cpuz_i3174.txt.txt`（123444 B sha `9daa3e78…`） |
| 6 | contention 多轮（可选） | 未做（可选；不改门限、不单开窗）；i3164 3 轮 1P/1W/1E 记既有 flake 谱系（i3014） | `docs/11_uldetect_hardening.md` §10.7 / §5.3 | i3173 ledger |

## 1. 短窗后一键 apply 序（已在 i3188 执行）

1. 短窗取数：i3181 短窗（i3174 包，new pair 复装 + pafish uptime≥15min + al-khaser 全量 + vmpcheck×3 + guest 还原态 + CPUID 探针）
   已于 22:14:28 干净收窗（reverse 回旧对 + baseline 10/10 OK），数字见上表。
2. 原 `[TBD-SHORTWIN]` 逐项替换为实测值（`docs/11_uldetect_hardening.md` §10.7 + §10.6 `regress_conclusion`、
   `docs/ADDENDUM_i3164_next_rebuild_window.md` §3、本清单）—— i3188 完成。
3. `python3 tools/gen_manifest.py` → 重算 `MANIFEST.md` + `MANIFEST.sha256`（幂等）—— i3188 完成。
4. `LC_ALL=C sha256sum -c MANIFEST.sha256`（94/94 OK）—— i3188 完成。
5. `python3 SECURITY/verify_no_secrets.py`（`files_scanned=94 hits=0 rc=0`）—— i3188 完成。
6. `grep -rn 'TBD-SHORTWIN' .` 仅余说明文字/历史注记；`grep -rn 'TBD-FINAL' .` 仅命中说明文字/工具模式串 —— 已验证。
7. 冻结记录：本终值包 supersedes i3137 冻结（`tasks/11/DELIVERY_FOR_GIT` 原 76 文件 / `1a69c57e…` → i3188 终值 95 文件），
   旧冻结态备份留 `tasks/11/i3188/DELIVERY_FOR_GIT_superseded_i3137_frozen/` 与记录 `00_SUPERSEDES_RECORD_i3137.md`；
   **未重跑 `tools/fill_final.py`**。
8. push 由操作者执行（本任务不 push）。

## 2. 纪律

- 实测值均为 i3181 短窗直接观测（observed），不预写、不推测；
- 短窗期间未改本包既有已完成槽位（i3164 full-72 数字、new kvm pair sha、截图 sha 均为实测）；
- pfx/私钥/口令不入包；不 push。
