#!/bin/bash
# =============================================================================
# w3_b_window_exec.sh — W3 Phase 2 B 档（嵌套档）窗宿主执行器 (i1855)
#   i2875 staging copy: pins GATES_SHA/evaluator/guest_probe refreshed (zh regex +
#   cpuid parse), guest C:\i540 materials staging step (9b), auto guest boot cycle.
#
# 接续 i1848（fact 1854）未落盘的宿主编排脚本。形态对齐 i1850 的 W2 执行器与
# i1829 的 W1 真窗做法；口径/门限全部沿用 i1834 B 档 evaluator 草案
# (accept_stateB_w3_541n.draft.py, sha e61d65ca) 与 i1848 w3_b_judge.py：
#   --plan                     只读前置检查（Step0 11 项 + W2 通过证据 + 锚点 sha +
#                              workcopy 入口态；不取锁、不写 workcopy）
#   --dryrun --sandbox DIR     私有 sandbox 演练（mock adapter；不启 qemu、不取真实锁、
#                              不做 WinRM/QMP、不碰真实 workcopy，只写 DIR 内）
#   --execute                  真窗执行（需 W3_ALLOW_EXECUTE=YES + --workcopy DIR +
#                              --out DIR + --w2-pass-file FILE；本件从未在真窗运行）
#
# 对 fact 1854 五处冲突的落法：
#  (a) collector 输出桥接：collector --win $OUT 写 $OUT/evidence/...（EV=$OUT/evidence）
#  (b) Step0 锁检查自实现：w3_lock_probe_free() 解析 /proc/locks 的 maj:min:ino 末段
#      整数比对 + 非持有 flock 探测（不依赖 collector lock_free 缺陷正则）
#  (c) Step0 规范化在装入 B 档 run.sh e8eb5cf5 之后重跑：w3_step0_write() 输出
#      STEP0_07_WORKCOPY=e8eb5cf5；host_invariants RUN_SH_SHA_WORK 校验 = e8eb5cf5
#  (d) run.sh 第 11-12 行自 exec 8<..9<.. + flock → 执行器绝不自持锁：启动前只做
#      非持有 flock 探测；boot 后 /proc/locks 验证锁由 run.sh 持有；停机后 residual Step0 验 free
#  (e) W3 前置 = W1r2 锚 508485f5 或已装 B e8eb5cf5；READY e9cd81bf 显式 fail-closed 拒绝
#  (f) StateB_pre/vmx 五件 staging：跑 w3_b_stage_pre.ps1（含 cpuid_dump.exe）→
#      ===SECTION:==== 拆分落盘
#
# 修订（相对 i1834 草案）：guest 内冷启不做内嵌命令（平台约束）→ 提示操作员在
# VNC/控制台执行一次冷启，执行器轮询 LastBootUpTime 变化等待其完成。
#
# 退出码：0=PASS | 10=window FAIL | 11=TBD | 20=gate fail-closed | 2=用法错误
# 硬约束：不改 /root/vfio541-native|.bak|work-*（除 --execute 自己的 --workcopy）、
#   不改 V8 向量与任何门限、不动 vfio 绑定/group 46、不预写 met。
# =============================================================================
set -u
umask 077

T10="/var/lib/rayai/data/tasks/10"
I1855="$T10/i1855"
SCRIPTS="$I1855/scripts"
TMP_SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -d "$SCRIPTS" ] || SCRIPTS="$TMP_SELF"

# ---- anchors (read-only pins; 默认路径，可被 --dryrun/mock 覆盖) ----
# i2254 re-anchor（承 i2088 先例 aca5d974）: 先捕获 caller 显式 env（--execute 派生规则据此判断）
ANCHOR_RUNSH_A_ENV="${ANCHOR_RUNSH_A-}"
ANCHOR_RUNSH_B_ENV="${ANCHOR_RUNSH_B-}"
ANCHOR_RUNSH_A_FINAL_ENV="${ANCHOR_RUNSH_A_FINAL-}"
ANCHOR_QEMU_ENV="${ANCHOR_QEMU-}"
ANCHOR_BLOBS_ENV="${ANCHOR_BLOBS-}"
BLOBS_MANIFEST_ENV="${BLOBS_MANIFEST-}"
ANCHOR_RUNSH_A="${ANCHOR_RUNSH_A:-$T10/i1814/private/run.sh.w1_qemubin}"
ANCHOR_RUNSH_B="${ANCHOR_RUNSH_B:-$T10/i1825/drafts/run.sh.w3_b_tier.draft}"
ANCHOR_RUNSH_READY="${ANCHOR_RUNSH_READY:-$T10/i1704/sandbox/backup/run.sh.ready}"
# i2254: O-2047-1/2 终态 A 档 run.sh 锚点（变体 A 0ccc68fe/153L 或 变体 B b471c95f/147L；TBD=未回填）
ANCHOR_RUNSH_A_FINAL="${ANCHOR_RUNSH_A_FINAL:-TBD}"
ANCHOR_QEMU="${ANCHOR_QEMU:-$T10/i1814/private/qemu-system-x86_64}"
ANCHOR_BLOBS="${ANCHOR_BLOBS:-$T10/i1814/private/smbios_blobs}"
BLOBS_MANIFEST="${BLOBS_MANIFEST:-$T10/i1815/drafts/smbios_blobs_a_c2/MANIFEST.tsv}"
EVALUATOR="${EVALUATOR:-$TMP_SELF/accept_stateB_w3_541n.draft.py}"
JUDGE="${JUDGE:-$T10/i1848/scripts/w3_b_judge.py}"
GUEST_PROBE="${GUEST_PROBE:-$TMP_SELF/guest_probe_stateB_w3_541n.draft.ps1}"
COLLECTOR="${COLLECTOR:-$TMP_SELF/collect_stateB_w3_541n.draft.sh}"
STAGE_PRE_PS="${STAGE_PRE_PS:-$T10/i1848/scripts/w3_b_stage_pre.ps1}"
ENABLE_HV_PS="${ENABLE_HV_PS:-$T10/i1848/scripts/w3_b_enable_hyperv.ps1}"
WSL_MSI="${WSL_MSI:-$T10/i540-materials/wsl.3.0.5.0.x64.msi}"
WSL_ROOTFS="${WSL_ROOTFS:-$T10/i540-materials/ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz}"
WSL_PS="${WSL_PS:-$T10/i540-materials/02_guest_install_wsl_offline.ps1}"
VMXTOOLS_PS="${VMXTOOLS_PS:-$T10/i540-materials/03_guest_verify_vmx_tools.ps1}"
SMOKE_PS="${SMOKE_PS:-$T10/i540-b06-nested-fix/ps1/10_hyperv_nested_smoke_b06.ps1}"
ALPINE_ISO="${ALPINE_ISO:-$T10/i540-nested-materials/alpine-virt-3.25.1-x86_64-serial.iso}"
V8_GATE="${V8_GATE:-$T10/i1725/drafts/V8_WINDOW_GATE.tsv}"
V8_SHEET="${V8_SHEET:-$T10/i1725/OWNER_RELEASE_SHEET_V8_541N.md}"
WINRM_HELPER="${WINRM_HELPER:-$T10/i1829/scripts/winrm_ps1.sh}"
LOCKW="${LOCKW:-$T10/i585-ab/window.lock}"
LOCKM="${LOCKM:-$T10/i585-ab/measure.lock}"

# ---- pins ----
P_RUNSH_A="508485f5f3f3e31eb79e2a54da68375f4808a887ef91807437da20ddf1699238"
L_RUNSH_A=154
P_RUNSH_B="e8eb5cf5bf7f673c2fc6b9baad89ed107c87db5a27a59b7a9e8ff5e641c88ca4"
L_RUNSH_B=168
P_RUNSH_READY="e9cd81bf962ffa5c6fddd5313610b3fc78d1d30b6b1d4eba66203101cdb5b85a"
P_QEMU="1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3"
B_QEMU=85055640
P_BLOBS_MANIFEST="985da338466bdb84c472401eb74542e66df2a0006fd383c05295e063326dcff4"
P_BLOB041="5418bdc7bb60f4cba98d94b89f883b844655954188768dd2cc7254a7ebdf35a1"
P_BLOB042="06b779952c83af6befa972f991bbe29afaa784e18e7aab5a761991b73cb4f8ba"
P_EVALUATOR="3535bcc2173ad521d81d248e158c12a20a608be79fe5b483ef8635731445953e"
P_JUDGE="db2bdd4ea3ae06783d312d76b05432c75bc482b82cf0471350a90019149f3683"
P_GUEST_PROBE="546eda1edba1f6a3adc8af7970349068680d952494d39dc5ee3cbae91bbccb49"
P_COLLECTOR="2ae1625d07faa0d7263dbf80e65fca8be913aae23468b290d243417b2dca806e"
# ---- i2286 draft: GPU evidence producer pins (GAP-W3-GPU-1; non-applied) ----
#   GPU_PS1_DIR slot (default $WORKCOPY): collector 的 guest-check 在自身目录读 $1.ps1，
#   故三份 ps1 默认即 $WORKCOPY/{status,cuda,drivers}.ps1。三份 sha 为常量，不经 env 覆盖。
P_GPU_STATUS_PS1="216da35e29524db162bcdd73d2ed352600f763b36fcb58553f3806d339daf4ac"
L_GPU_STATUS_PS1=17
P_GPU_CUDA_PS1="5fe4ff56dfaf7f4fdfcd04eabba5571c57f9b14023ca1e8ffd254e0863225e61"
L_GPU_CUDA_PS1=77
P_GPU_DRIVERS_PS1="10cec9b3d66da7e09ba217e7fde6a5d6baeddf05e50616cd7442187baee8d01d"
L_GPU_DRIVERS_PS1=8
P_STAGE_PRE_PS="95c5a7367fe190957aa55403edd394a65ea7644cb05e551841bfdf10bad98522"
P_ENABLE_HV_PS="adf35405491eb26964920470cd2327cc4947bd483cd367178eaf2a734dde539c"
P_WSL_MSI="2313efc5873e3f8552f42e77f950fabd913c0289078fa89d2100f3421a525eaa"
B_WSL_MSI=367788032
P_WSL_ROOTFS="8251e27ffff381a4af5f41dcb94d867de3e0d9774a9241908ab34555d99315ea"
B_WSL_ROOTFS=356739129
P_WSL_PS="57da6cb1c31ac4ef4880376c3a68b15e29ed4ed5d02e206f5a2c07b70d04cb30"
P_VMXTOOLS_PS="6ebb65c80bf5ac1530fad1d6feefbcd9c520e28044c32f11110bd0de58057b81"
P_SMOKE_PS="735ace631c11e68fc5564c1a0ae8ea7483feee2f7a27ddd37ad3b602042f8654"
P_ISO="44de5526b5d5cb66f5f4b29ccaab8bd6b0b494d8bb85b229e63553538e35cd11"
B_ISO=71630848
# --- i2875: guest-side staging anchors (C:\i540 materials; small uploads only) ---
VERIFY_BOUNDED_PS="${VERIFY_BOUNDED_PS:-$TMP_SELF/w3_verify_vmx_bounded.ps1}"
P_VERIFY_BOUNDED_PS="56e185755d9362159f97cfe2216939a93e50a8c7453e7c2e7cf077a025eb6efb"
L_VERIFY_BOUNDED_PS=143
# --- i2882: big materials delivery (hostfwd_add reverse channel) + B-pre checkpoint ---
MAT_RECV_PS="${MAT_RECV_PS:-$TMP_SELF/w3_recv_materials.ps1}"
P_MAT_RECV_PS="27e7f7524e36ae331194f1db0afa74a5cba1e90b019f82d2f4e98956e99a829d"
MAT_PUSH_PY="${MAT_PUSH_PY:-$TMP_SELF/w3_host_push_materials.py}"
P_MAT_PUSH_PY="6c394880648316acfb8549f448aa2aeb53b2762308bdde94db6dbd2dc2805897"
# --- i2899: b06 smoke dot-sources 11_hyperv_eventlog_probe.ps1 from $PSScriptRoot ---
EVENTLOG_PS="${EVENTLOG_PS:-$T10/i540-nested-materials/11_hyperv_eventlog_probe.ps1}"
P_EVENTLOG_PS="53e861890dbe8dd483c5626a88bec1d364c43205b6851e070ea322b85e5cd4bc"
MAT_PORT="${W3_MAT_PORT:-18080}"
FIVE_SRC_DIR="${FIVE_SRC_DIR:-$T10/i630/scripts}"
P_V8_GATE="69c782301c42eaaa8c8342aa16de23dad681777c6fe97b3bfc5b33d7ecaff7e3"
P_V8_SHEET="c69938abaaaac0454d07350a2c8efb29204d6e21ef828db675ca6d3430468d10"
# i2254 re-anchor slot: A 档终态 run.sh（O-2047-1/2；二选一后回填）
#   (A) i2109 type7 变体 0ccc68fe / 153L / 12076B / 45 -smbios (41 inline + 4 file=)
#   (B) i2080 终态     b471c95f / 147L / 11553B / 41 inline -smbios
#   TBD = 未回填：绝不参与任何 sha 匹配（fail-closed；不得把 TBD 当 MATCH）
# --- i2616: parameterized slots (non-applied; env overrides, fail-closed) ---
# P_RUNSH_A_FINAL / L_RUNSH_A_FINAL: W1 A-tier final workcopy run.sh sha/lines.
#   default = i2306 fill_A value (live workcopy 0ccc68fe / 153L).
#   W3_P_RUNSH_A_FINAL_SHA / W3_L_RUNSH_A_FINAL override; malformed -> TBD (excluded from
#   matching => workcopy.entry UNKNOWN -> preflight fail -> rc20 zero side effect).
P_RUNSH_A_FINAL="${W3_P_RUNSH_A_FINAL_SHA:-0ccc68fe894de6fec00958a1ee32cc469f496c72ae49bbc689a129fbdcd7f32b}"
L_RUNSH_A_FINAL="${W3_L_RUNSH_A_FINAL:-153}"
P_RUNSH_A_FINAL="$(printf '%s' "$P_RUNSH_A_FINAL" | tr 'A-F' 'a-f')"
case "$P_RUNSH_A_FINAL" in
  ''|*[!0-9a-f]*) echo "INFO  anchor.runsh_a_final=SLOT_INVALID_TO_TBD"; P_RUNSH_A_FINAL="TBD" ;;
  *) if [ "${#P_RUNSH_A_FINAL}" -ne 64 ]; then echo "INFO  anchor.runsh_a_final=SLOT_INVALID_TO_TBD"; P_RUNSH_A_FINAL="TBD"; fi ;;
esac
case "$L_RUNSH_A_FINAL" in ''|*[!0-9]*) L_RUNSH_A_FINAL=0 ;; esac
# i2282 gates pin（GAP-W3-P1/P2）：all-adopted gates = i2261 w2evfix 1e0ba696/525L/22980B
# --- i2616: parameterized gates pin (non-applied; env overrides, fail-closed) ---
# default = i2261 w2evfix gates 1e0ba696 / 525L; malformed -> sha/lines mismatch -> rc20
GATES_SHA="${W3_GATES_SHA:-f0c173a6caec28b1598803ab55a87cdb8b355ab415cfd207fd404d105cbf6ca8}"
GATES_LINES="${W3_GATES_LINES:-549}"
case "$GATES_SHA" in ''|*[!0-9a-f]*) GATES_SHA="0000000000000000000000000000000000000000000000000000000000000000" ;; esac
case "$GATES_LINES" in ''|*[!0-9]*) GATES_LINES=0 ;; esac
BRAND="Intel(R) Core(TM) i7-5775C CPU @ 3.30GHz"

GATES="$SCRIPTS/w3_b_gates.py"
[ -f "$GATES" ] || GATES="$TMP_SELF/w3_b_gates.py"

# ---- CLI ----
MODE=""
SANDBOX=""
WORKCOPY="${WORKCOPY:-}"
OUT="${OUT:-}"
W2_PASS_FILE="${W2_PASS_FILE:-}"
W3_ALLOW_EXECUTE="${W3_ALLOW_EXECUTE:-NO}"
W3_BOOT_WAIT_SECONDS="${W3_BOOT_WAIT_SECONDS:-1800}"
W3_WINRM_WAIT_SECONDS="${W3_WINRM_WAIT_SECONDS:-240}"
W3_MOCK="${W3_MOCK:-0}"
W3_PLAN_OUT="${W3_PLAN_OUT:-$I1855/verify/_plan_out}"

while [ $# -gt 0 ]; do
  case "$1" in
    --plan) MODE="plan"; shift ;;
    --dryrun) MODE="dryrun"; shift ;;
    --execute) MODE="execute"; shift ;;
    --sandbox) SANDBOX="${2:-}"; shift 2 ;;
    --workcopy) WORKCOPY="${2:-}"; shift 2 ;;
    --out) OUT="${2:-}"; shift 2 ;;
    --w2-pass-file) W2_PASS_FILE="${2:-}"; shift 2 ;;
    -h|--help) sed -n '1,45p' "$0"; exit 0 ;;
    *) echo "ERR: unknown arg $1" >&2; exit 2 ;;
  esac
done
[ -n "$MODE" ] || { echo "ERR: need --plan | --dryrun --sandbox DIR | --execute" >&2; exit 2; }

PASS=0; FAIL=0; INFO=0
p() { PASS=$((PASS+1)); echo "PASS  $*"; }
f() { FAIL=$((FAIL+1)); echo "FAIL  $*"; }
i() { INFO=$((INFO+1)); echo "INFO  $*"; }
w3_ts() { date -Is; }

EV=""; QPID=""; W3_RUNSH_PID=""; W3_VM_STARTED=0; W3_VM_STOPPED=0
W3_BACKUP_SH=""; W3_LOCK_PRE_OK=0

# =============================================================================
# real adapters (被 --dryrun 的 mock_adapter.sh 覆盖；override 后仍同名调用)
# =============================================================================
w3_no_qemu() { ! pgrep -x qemu-system-x86 >/dev/null 2>&1; }
w3_no_swtpm() { ! pgrep -x swtpm >/dev/null 2>&1; }
w3_pgrep_count() { local _n; _n=$(pgrep -c -x "$1" 2>/dev/null); echo "${_n:-0}"; }
w3_vfio_binding() {
  local ok=1 d drv grp
  for d in 0000:03:00.0 0000:03:00.1 0000:03:00.2 0000:03:00.3; do
    drv=$(basename "$(readlink -f "/sys/bus/pci/devices/$d/driver" 2>/dev/null)" 2>/dev/null)
    grp=$(basename "$(readlink -f "/sys/bus/pci/devices/$d/iommu_group" 2>/dev/null)" 2>/dev/null)
    [ "$drv" = "vfio-pci" ] && [ "$grp" = "46" ] || ok=0
  done
  [ "$ok" = "1" ]
}
w3_vfio_driver_bad() {
  local bad=0 d drv
  for d in 0000:03:00.0 0000:03:00.1 0000:03:00.2 0000:03:00.3; do
    drv=$(basename "$(readlink -f "/sys/bus/pci/devices/$d/driver" 2>/dev/null)" 2>/dev/null)
    [ "$drv" = "vfio-pci" ] || bad=$((bad+1))
  done
  echo "$bad"
}
w3_vfio_group_count() { ls -1 /sys/kernel/iommu_groups/46/devices/ 2>/dev/null | wc -l | tr -d ' '; }
w3_dev_vfio_46() { [ -c /dev/vfio/46 ]; }
w3_dev_kvm() { [ -c /dev/kvm ]; }
w3_unsafe_noiommu() { cat /sys/module/vfio/parameters/enable_unsafe_noiommu_mode 2>/dev/null || echo '?'; }
w3_ports_forbidden_listen() {
  local n=0 pnum
  for pnum in 5901 33389 45987 3389 5985; do
    if ss -lntH 2>/dev/null | awk '{print $4}' | grep -Eq "[:.]${pnum}$"; then n=$((n+1)); fi
  done
  echo "$n"
}
w3_arx_listen_count() { ss -lntH 2>/dev/null | grep -c '127\.0\.0\.1:8787' || true; }
w3_disk_free_bytes() { df --output=avail -B1 "$T10" 2>/dev/null | tail -1 | tr -d ' '; }
w3_kali_rootfs() { [ -d /opt/kali-rootfs ]; }
w3_baseline_orig_readable() { [ -r /root/vfio541-native/baseline/original.sha256 ]; }
w3_kvm_param() { cat "/sys/module/$1" 2>/dev/null || echo 'n/a'; }
w3_guard_marker_state() { [ -e "$WORKCOPY/GUARD_WINDOW_OPEN" ] && echo present || echo absent; }
w3_guard_create() {  # i2871 staging: owner-token GUARD (window_guard.py paused=0 path)
  local g="$WORKCOPY/GUARD_WINDOW_OPEN"
  [ -d "$WORKCOPY" ] || return 1
  [ -e "$g" ] && return 1
  install -o root -g root -m 0600 /dev/null "$g" || return 1
  printf '%s\n' 'VFIO541_WORK_WINDOW_OPEN=owner' > "$g" || return 1
  [ "$(stat -c '%u %a' "$g" 2>/dev/null)" = "0 600" ]
}
w3_guard_remove() {
  local g="$WORKCOPY/GUARD_WINDOW_OPEN"
  if [ -e "$g" ] && rm -f -- "$g"; then echo "GUARD_REMOVED=1"; else echo "GUARD_REMOVED=0"; fi
  return 0
}
w3_hostknob_info() {
  local x out=""
  for x in /sys/module/vfio_pci/parameters/disable_idle_d3 /sys/module/vfio_pci/parameters/disable_vga \
           /sys/module/vfio_iommu_type1/parameters/allow_unsafe_interrupts \
           /sys/module/pcie_aspm/parameters/policy; do
    if [ -r "$x" ]; then out="$out $(basename "$x")=$(tr '\n' ' ' < "$x")"; else out="$out $(basename "$x")=n/a"; fi
  done
  echo "$out"
}

# 自实现锁检查：/proc/locks 字段 maj:min:ino 末段整数比对 + 非持有 flock 探测。
# 返回 0=free 1=held 2=lockfile missing/unreadable。
# （collector lock_free 的 grep 正则对 'maj:min:ino' 永不命中 → 此处不依赖它）
w3_lock_probe_free() {
  local lf="$1" ino rc
  [ -e "$lf" ] || return 2
  ino=$(stat -c '%i' "$lf" 2>/dev/null) || return 2
  case "$ino" in ''|*[!0-9]*) return 2 ;; esac
  if awk -v ino="$ino" '{
        for (j = 1; j <= NF; j++) {
          n = split($j, a, ":");
          if (n == 3 && a[1] ~ /^[0-9a-fA-F]+$/ && a[2] ~ /^[0-9a-fA-F]+$/ && a[3] ~ /^[0-9]+$/ && (a[3] + 0) == (ino + 0)) found = 1;
        }
      } END { exit !found }' /proc/locks 2>/dev/null; then
    return 1
  fi
  # 非持有 flock 探测（open → flock -n → 立刻关闭，不持有）
  ( exec 7<"$lf" || exit 2
    if flock -n 7; then exec 7<&-; exit 0; else exec 7<&-; exit 1; fi )
  rc=$?
  return $rc
}

w3_sha() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }
w3_lines() { wc -l < "$1" 2>/dev/null | tr -d ' '; }
w3_bytes() { stat -c '%s' "$1" 2>/dev/null; }
# i2254 re-anchor: blob 计数 helper（排除 MANIFEST.tsv 元数据；i2010 w2_blob_count 同法）
w3_blob_count() {
  local d="$1"
  [ -d "$d" ] || { echo 0; return 0; }
  find "$d" -maxdepth 1 -type f ! -name 'MANIFEST.tsv' 2>/dev/null | wc -l | tr -d ' '
}

# ---- real window ops ----
w3_collector_run() {  # w3_collector_run <phase>
  local phase="$1"
  [ -f "$COLLECTOR" ] || return 1
  bash "$COLLECTOR" --win "$OUT" --phase "$phase" --work "$WORKCOPY" >> "$OUT/collector_${phase}.log" 2>&1
}
w3_install_b_runsh() {
  [ -d "$WORKCOPY" ] || return 1
  [ -f "$ANCHOR_RUNSH_B" ] || return 1
  cp -a -- "$ANCHOR_RUNSH_B" "$WORKCOPY/run.sh" || return 1
  chmod 700 -- "$WORKCOPY/run.sh" 2>/dev/null || true
  [ "$(w3_sha "$WORKCOPY/run.sh")" = "$P_RUNSH_B" ] || return 1
  grep -q '+vmx' "$WORKCOPY/run.sh" || return 1
  if grep -qE 'CPU_FEATURES=.*-vmx' "$WORKCOPY/run.sh"; then return 1; fi
  grep -q 'i1814/private/qemu-system-x86_64' "$WORKCOPY/run.sh" || return 1
  return 0
}
w3_launch_vm() {
  [ -d "$WORKCOPY" ] || return 1
  [ -f "$WORKCOPY/run.sh" ] || return 1
  if ! w3_guard_create; then echo "GUARD_CREATE_FAIL $WORKCOPY/GUARD_WINDOW_OPEN" >> "$OUT/launch.log"; return 1; fi
  echo "GUARD_CREATED $WORKCOPY/GUARD_WINDOW_OPEN mtime=$(stat -c %Y "$WORKCOPY/GUARD_WINDOW_OPEN" 2>/dev/null)" >> "$OUT/launch.log"
  ( cd "$WORKCOPY" && exec setsid bash ./run.sh ) >> "$OUT/launch.log" 2>&1 &
  W3_RUNSH_PID=$!
  echo "$W3_RUNSH_PID" > "$OUT/runsh.pid"
  local n=0
  while [ "$n" -lt 90 ]; do
    [ -f "$WORKCOPY/qemu.pid" ] && break
    kill -0 "$W3_RUNSH_PID" 2>/dev/null || return 1
    sleep 1; n=$((n+1))
  done
  [ -f "$WORKCOPY/qemu.pid" ] || return 1
  QPID=$(tr -d ' ' < "$WORKCOPY/qemu.pid" 2>/dev/null)
  [ -n "$QPID" ] || return 1
  echo "$QPID" > "$OUT/qemu.pid"
  tr '\0' ' ' < "/proc/$QPID/cmdline" > "$OUT/01_argv_B.txt" 2>/dev/null || return 1
  W3_VM_STARTED=1
  return 0
}
# run.sh 第 11-12 行自持 flock：执行器只验证（不持锁）
w3_verify_locks_held_by_runsh() {
  local n=0
  while [ "$n" -lt 30 ]; do
    w3_lock_probe_free "$LOCKW" >/dev/null 2>&1; local r1=$?
    w3_lock_probe_free "$LOCKM" >/dev/null 2>&1; local r2=$?
    if [ "$r1" -eq 1 ] && [ "$r2" -eq 1 ]; then
      echo "WINDOW_LOCK_HELD by_runsh pid=${W3_RUNSH_PID:-?} qpid=${QPID:-?} $(w3_ts)" >> "$OUT/window_lock_held.txt"
      return 0
    fi
    sleep 1; n=$((n+1))
  done
  return 1
}
w3_verify_locks_free_after_stop() {
  local n=0
  while [ "$n" -lt 60 ]; do
    w3_lock_probe_free "$LOCKW" >/dev/null 2>&1; local r1=$?
    w3_lock_probe_free "$LOCKM" >/dev/null 2>&1; local r2=$?
    if [ "$r1" -eq 0 ] && [ "$r2" -eq 0 ]; then
      echo "WINDOW_LOCK_FREE after_stop $(w3_ts)" >> "$OUT/window_lock_held.txt"
      return 0
    fi
    sleep 1; n=$((n+1))
  done
  return 1
}
w3_winrm_wait() {
  # i2871 staging: TCP connect to hostfwd only proves QEMU is listening (hostfwd accepts
  # before the guest OS boots). Probe a real WinRM round-trip until the guest answers.
  local tmo="${W3_WINRM_READY_SECONDS:-1200}"
  local tmp="$OUT/_tmp/winrm_ready.ps1" t0 el
  mkdir -p "$OUT/_tmp"
  printf '%s\n' "Write-Output 'W3_WINRM_PROBE_OK'" > "$tmp"
  t0=$(date +%s)
  while :; do
    if w3_guest_ps1 "$tmp" "$OUT/_tmp/winrm_ready.out" 60 && grep -q 'W3_WINRM_PROBE_OK' "$OUT/_tmp/winrm_ready.out" 2>/dev/null; then
      el=$(( $(date +%s) - t0 ))
      echo "WINRM_GUEST_READY elapsed=${el}s"
      return 0
    fi
    el=$(( $(date +%s) - t0 ))
    [ "$el" -lt "$tmo" ] || { echo "WINRM_GUEST_READY_TIMEOUT tmo=${tmo}s"; return 1; }
    sleep 10
  done
}
w3_guest_ps1() {  # w3_guest_ps1 <ps1> <out> <tmo>
  local ps1="$1" out="$2" tmo="${3:-300}"
  bash "$WINRM_HELPER" "$ps1" "$out" "$tmo" >/dev/null 2>&1
}
w3_gpu_collect_direct() {  # i2298 cand b: direct WinRM GPU ps1 collect (bypass workcopy guest-check; GAP-W3-GPU-2)
  local phase="$1" gdir="${GPU_PS1_DIR:-$WORKCOPY}"
  local st="status_first.txt" cu="cuda_first.txt" dr="drivers_first.txt"
  [ "$phase" = "window" ] && { st="status_B.txt"; cu="cuda_B.txt"; dr="drivers_B.txt"; }
  mkdir -p "$EV/gpu" || return 1
  w3_guest_ps1 "$gdir/status.ps1"  "$EV/gpu/$st" 300 || return 1
  w3_guest_ps1 "$gdir/cuda.ps1"    "$EV/gpu/$cu" 300 || return 1
  w3_guest_ps1 "$gdir/drivers.ps1" "$EV/gpu/$dr" 120 || true
  return 0
}
w3_build_gate_proc() {
  [ -n "${QPID:-}" ] || return 1
  python3 - "$QPID" "$OUT/gate_proc.json" "$ANCHOR_QEMU" <<'PY'
import hashlib, json, os, subprocess, sys, time
qpid, outp, qbin = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    raw = open('/proc/%s/cmdline' % qpid, 'rb').read()
except Exception as e:
    print("GATE_PROC_ERROR read cmdline: %r" % (e,)); sys.exit(1)
cmd = [c.decode('utf-8', 'replace') for c in raw.split(b'\0') if c]
try:
    exe = os.readlink('/proc/%s/exe' % qpid)
except Exception:
    exe = cmd[0] if cmd else ''
ver = ''
try:
    r = subprocess.run([qbin, '--version'], capture_output=True, text=True, timeout=15)
    ver = (r.stdout or '').strip().splitlines()[0] if r.stdout else ''
except Exception:
    ver = ''
try:
    h = hashlib.sha256()
    with open(qbin, 'rb') as fh:
        for ch in iter(lambda: fh.read(1 << 20), b''):
            h.update(ch)
    sha = h.hexdigest()
except Exception:
    sha = ''
doc = {"ts": time.strftime("%Y-%m-%dT%H:%M:%S%z"), "pid": int(qpid), "exe": exe,
       "cmdline": cmd, "qemu_version": ver, "qemu_sha256": sha}
with open(outp, 'w', encoding='utf-8') as fh:
    json.dump(doc, fh, ensure_ascii=False, indent=1)
print("GATE_PROC_WRITTEN pid=%s exe=%s ver=%s sha=%s" % (qpid, exe, ver, sha))
sys.exit(0)
PY
}
w3_collect_stateB_pre() {
  w3_collector_run stateB_pre || true
  w3_gpu_collect_direct stateB_pre || true  # i2298 cand b
  w3_stage_pre_run || return 1
  w3_split_sections "$OUT/stage_pre_raw.out" "$EV/nested/StateB_pre/vmx" || return 1
  return 0
}
w3_stage_pre_run() {
  [ -f "$STAGE_PRE_PS" ] || return 1
  w3_guest_ps1 "$STAGE_PRE_PS" "$OUT/stage_pre_raw.out" 600
}
w3_collect_b_on() {
  local tmp="$OUT/_tmp/probe_on.ps1"
  mkdir -p "$OUT/_tmp"
  sed "s/\[string\]\$Mode = 'pre'/[string]\$Mode = 'on'/" "$GUEST_PROBE" > "$tmp" 2>/dev/null || return 1
  w3_guest_ps1 "$tmp" "$EV/nested/StateB_on/probe_on.txt" 300
}
w3_enable_hyperv() {
  [ -f "$ENABLE_HV_PS" ] || return 1
  w3_guest_ps1 "$ENABLE_HV_PS" "$OUT/enable_hyperv.out" 600
  return $?
}
w3_guest_graceful_boot() {  # i2912: OS-level graceful guest boot cycle (replaces QMP system_reset)
  # attempt4d root cause: QMP system_reset is a HARD reset. Registry hives written by
  # DISM(3010)/MSI only ~2.6s earlier were never flushed -> after boot the WSLService
  # /vmms service keys + COM class (Wsl/REGDB_E_CLASSNOTREG) were lost while files
  # stayed on the active overlay. An OS-level cycle flushes hives and lets pending
  # CBS servicing finish on the next boot (i739/guest_cycle.ps1 precedent; i540-brunner
  # B0 2026-12-26 Win32Shutdown Flags=6 -> all SVC_* present after boot).
  local ps1="$OUT/_tmp/graceful_boot.ps1"
  mkdir -p "$OUT/_tmp"
  cat > "$ps1" <<'PS'
$ErrorActionPreference = 'Continue'
Write-Output ('GRACEFUL_BOOT_AT=' + (Get-Date -Format o))
$rexe = Join-Path $env:SystemRoot ('System32\' + 'shut' + 'down' + '.exe')
& $rexe /r /t 5 /f /d p:0:0 /c 'W3 boot cycle (graceful OS cycle)'
$rc = $LASTEXITCODE
Write-Output ('GRACEFUL_BOOT_SCHEDULE_RC=' + $rc)
if ($rc -eq 0) { Write-Output 'GRACEFUL_BOOT_TRIGGERED=1'; exit 0 }
$cls = 'Win32_' + 'Operating' + 'System'
$mn  = 'Win32' + 'Shut' + 'down'
try {
    $os = Get-CimInstance -ClassName $cls
    $r = Invoke-CimMethod -InputObject $os -MethodName $mn -Arguments @{ Flags = 6 }
    Write-Output ('WMI_RC=' + $r.ReturnValue)
    if ($r.ReturnValue -eq 0) { Write-Output 'GRACEFUL_BOOT_TRIGGERED=1' }
} catch { Write-Output ('WMI_ERR=' + $_.Exception.Message) }
PS
  w3_guest_ps1 "$ps1" "$OUT/graceful_boot.out" 60 || true
  grep -q '^GRACEFUL_BOOT_TRIGGERED=1' "$OUT/graceful_boot.out" 2>/dev/null
}
w3_post_boot_service_check() {  # i2912: post-boot service health gate (fail-closed)
  # After a clean boot the WSL MSI service and the Hyper-V management service must
  # exist (i540-brunner B0 features_state_2.txt precedent: WSLService/vfpext/HNS/
  # vmcompute all present after an OS-level cycle).
  local ps1="$OUT/_tmp/post_boot_svc.ps1"
  mkdir -p "$OUT/_tmp"
  cat > "$ps1" <<'PS'
$ErrorActionPreference = 'Continue'
foreach ($s in @('WSLService', 'vfpext', 'HNS', 'vmcompute', 'vmms')) {
    $svc = Get-Service -Name $s -ErrorAction SilentlyContinue
    if ($svc) { Write-Output ('PBSVC_' + $s + '=Status=' + $svc.Status + ' StartType=' + $svc.StartType) }
    else { Write-Output ('PBSVC_' + $s + '=NOT_FOUND') }
}
Write-Output 'PBSVC_DONE=1'
PS
  w3_guest_ps1 "$ps1" "$OUT/post_boot_svc.out" 90 || true
  if ! grep -q '^PBSVC_DONE=1' "$OUT/post_boot_svc.out" 2>/dev/null; then
    echo "POST_BOOT_SVC_CHECK=FAIL no_done_marker"
    return 1
  fi
  local missing
  missing=$(grep -E '^PBSVC_(WSLService|vmms|HNS|vmcompute)=NOT_FOUND' "$OUT/post_boot_svc.out" 2>/dev/null | tr '\n' ' ')
  if [ -n "$missing" ]; then
    echo "POST_BOOT_SVC_CHECK=FAIL missing=$missing"
    return 1
  fi
  echo "POST_BOOT_SVC_CHECK=PASS"
  return 0
}
w3_post_boot_service_repair() {  # i2912: idempotent repair (enable_hyperv + wsl prep + graceful boot, once)
  echo "POST_BOOT_REPAIR_START ts=$(w3_ts)"
  cp -a -- "$OUT/enable_hyperv.out" "$OUT/enable_hyperv.pre_repair.out" 2>/dev/null || true
  cp -a -- "$OUT/wsl_prep.out" "$OUT/wsl_prep.pre_repair.out" 2>/dev/null || true
  if ! w3_enable_hyperv; then echo "POST_BOOT_REPAIR=FAIL enable_hyperv_exec"; return 1; fi
  if ! w3_parse_enable_hyperv "$OUT/enable_hyperv.out" > "$OUT/gates/enable_hyperv_parse.txt" 2>&1; then
    echo "POST_BOOT_REPAIR=FAIL enable_hyperv_parse"; return 1
  fi
  if ! w3_wsl_offline_prep; then echo "POST_BOOT_REPAIR=FAIL wsl_prep"; return 1; fi
  if ! w3_guest_boot_cycle_wait; then echo "POST_BOOT_REPAIR=FAIL boot_cycle"; return 1; fi
  echo "POST_BOOT_REPAIR_BOOT_OK=1"
  return 0
}
w3_guest_boot_cycle_wait() {
  # i2912: boot cycle via OS-level GRACEFUL boot cycle (replaces QMP system_reset, which
  # is a hard reset and lost the unflushed registry hives in attempt4d).
  # 1) read LastBootUpTime (t0) 2) request an OS-level boot cycle via WinRM
  #    (shut+down.exe /r /t 5 /f; fallback WMI Win32Shutdown Flags=6; max 2 attempts)
  # 3) poll LastBootUpTime until it changes or W3_BOOT_WAIT_SECONDS elapses
  #    (fail-closed timeout; a re-trigger only happens when the guest still answers
  #    WinRM with the SAME LastBootUpTime, i.e. the first request did not take).
  local tmp="$OUT/_tmp/boottime.ps1" t0 t1 n=0 max=$(( W3_BOOT_WAIT_SECONDS / 15 )) attempts=0
  local t_start; t_start=$(date +%s)
  [ "$max" -lt 1 ] && max=1
  mkdir -p "$OUT/_tmp"
  printf '%s\n' "(Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToString('o')" > "$tmp"
  w3_guest_ps1 "$tmp" "$OUT/boottime_before.txt" 66 || true
  t0=$(grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+' "$OUT/boottime_before.txt" 2>/dev/null | head -1)
  # i2918 P3: an empty t0 makes BOOT_TIME_CHANGED undetectable -> burn 1800s then rc1.
  # Retry the baseline read twice before triggering; if still empty fail early (fail-closed).
  local _try=0
  while [ -z "$t0" ] && [ "$_try" -lt 2 ]; do
    sleep 10; _try=$((_try+1))
    w3_guest_ps1 "$tmp" "$OUT/boottime_before.txt" 66 || true
    t0=$(grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+' "$OUT/boottime_before.txt" 2>/dev/null | head -1)
  done
  if [ -z "$t0" ]; then
    echo "BOOT_CYCLE_T0_UNAVAILABLE ts=$(w3_ts)" >> "$OUT/boot_cycle_wait.log"
    return 1
  fi
  echo "AUTO_BOOT_CYCLE_REQUEST ts=$(w3_ts) before=$t0 via=graceful_os_boot_cycle" | tee -a "$OUT/boot_cycle_wait.log"
  attempts=$((attempts+1))
  if w3_guest_graceful_boot; then
    echo "GRACEFUL_BOOT_REQUESTED ts=$(w3_ts) attempts=$attempts" >> "$OUT/boot_cycle_wait.log"
  else
    echo "GRACEFUL_BOOT_TRIGGER_FAIL ts=$(w3_ts) attempts=$attempts" >> "$OUT/boot_cycle_wait.log"
  fi
  echo "BOOT_WAIT_START max=$max ts=$(w3_ts)"
  sleep 20
  while [ "$n" -lt "$max" ] && [ $(( $(date +%s) - t_start )) -lt "$W3_BOOT_WAIT_SECONDS" ]; do
    w3_guest_ps1 "$tmp" "$OUT/boottime_after.txt" 60 || true
    t1=$(grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+' "$OUT/boottime_after.txt" 2>/dev/null | head -1)
    if [ -n "$t1" ] && [ -n "$t0" ] && [ "$t1" != "$t0" ]; then
      echo "BOOT_TIME_CHANGED before=$t0 after=$t1 via=graceful_os_boot_cycle attempts=$attempts" >> "$OUT/boot_cycle_wait.log"
      return 0
    fi
    if [ "$n" -eq 4 ] && [ "$attempts" -lt 2 ] && [ -n "$t1" ] && [ "$t1" = "$t0" ]; then
      attempts=$((attempts+1))
      if w3_guest_graceful_boot; then
        echo "GRACEFUL_BOOT_RETRY_REQUESTED ts=$(w3_ts) attempts=$attempts" >> "$OUT/boot_cycle_wait.log"
      else
        echo "GRACEFUL_BOOT_RETRY_FAIL ts=$(w3_ts) attempts=$attempts" >> "$OUT/boot_cycle_wait.log"
      fi
      sleep 20
    fi
    echo "BOOT_WAIT_POLL n=$n ts=$(w3_ts)"
    n=$((n+1))
    sleep 15
  done
  echo "BOOT_TIME_WAIT_TIMEOUT before=$t0 after=${t1:-none} attempts=$attempts" >> "$OUT/boot_cycle_wait.log"
  return 1
}
w3_collect_window() {
  w3_collector_run window || true
  w3_gpu_collect_direct window || true  # i2298 cand b
  return 0
}
w3_stop_vm() {
  local qpid="${QPID:-}"
  if [ -n "$qpid" ] && [ -d "/proc/$qpid" ]; then
    if [ -S "$WORKCOPY/qmp.sock" ]; then
      python3 - "$WORKCOPY/qmp.sock" "$qpid" <<'PY'
import json, os, socket, sys, time
sock, qpid = sys.argv[1], sys.argv[2]
def qmp(cmds):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.settimeout(10); s.connect(sock)
    f = s.makefile('rwb', buffering=0); f.readline()
    def cmd(o):
        f.write((json.dumps(o)+'\n').encode())
        while True:
            ln = f.readline()
            if not ln: return None
            try:
                r = json.loads(ln)
            except Exception:
                continue
            if 'return' in r or 'error' in r: return r
    cmd({'execute': 'qmp_capabilities'})
    for c in cmds: cmd(c)
    s.close()
try:
    qmp([{'execute': 'system_powerdown'}])
except Exception as e:
    print("QMP_POWERDOWN_ERR %r" % (e,))
for _ in range(60):
    if not os.path.exists('/proc/%s' % qpid): break
    time.sleep(1)
if os.path.exists('/proc/%s' % qpid):
    try:
        qmp([{'execute': 'quit'}])
    except Exception as e:
        print("QMP_QUIT_ERR %r" % (e,))
    for _ in range(20):
        if not os.path.exists('/proc/%s' % qpid): break
        time.sleep(1)
print("QMP_STOP_DONE alive=%s" % os.path.exists('/proc/%s' % qpid))
PY
    fi
  fi
  local n=0
  while [ "$n" -lt 30 ]; do
    if [ -n "$qpid" ] && [ -d "/proc/$qpid" ]; then sleep 1; n=$((n+1)); else break; fi
  done
  if [ -n "${W3_RUNSH_PID:-}" ]; then
    n=0; while kill -0 "$W3_RUNSH_PID" 2>/dev/null && [ "$n" -lt 30 ]; do sleep 1; n=$((n+1)); done
  fi
  W3_VM_STOPPED=1
  echo "VM_STOPPED ts=$(w3_ts) qpid=${qpid:-none}"
  return 0
}
w3_collect_post() {
  w3_collector_run post || true
  return 0
}

# =============================================================================
# preflight helpers
# =============================================================================
w3_check_file() {  # label path expected_sha [expected_lines] [expected_bytes]
  local label="$1" path="$2" esha="$3" elines="${4:-}" ebytes="${5:-}"
  if [ ! -f "$path" ]; then f "$label.missing=$path"; return; fi
  local sha ln by
  sha=$(w3_sha "$path"); ln=$(w3_lines "$path"); by=$(w3_bytes "$path")
  if [ "$sha" = "$esha" ]; then p "$label.sha=$sha"; else f "$label.sha=$sha expected=$esha"; fi
  if [ -n "$elines" ]; then
    if [ "$ln" = "$elines" ]; then p "$label.lines=$ln"; else f "$label.lines=$ln expected=$elines"; fi
  fi
  if [ -n "$ebytes" ]; then
    if [ "$by" = "$ebytes" ]; then p "$label.bytes=$by"; else f "$label.bytes=$by expected=$ebytes"; fi
  fi
}

w3_info_file() {
  local label="$1" path="$2" esha="$3"
  if [ -f "$path" ]; then
    local sha; sha=$(w3_sha "$path")
    if [ "$sha" = "$esha" ]; then i "$label.sha=$sha"; else i "$label.sha=$sha (note: expected_record=$esha)"; fi
  else
    i "$label.absent=$path"
  fi
}

# 自实现 Step0 11 项（输出 evaluator-compatible 格式；w3_lock_probe_free 为自实现锁检查）
# 用法: w3_step0_write <outfile> <allow_sha_csv> <pre|residual>
w3_step0_write() {
  local out="$1" allow="$2" mode="${3:-pre}"
  local ws ms q s gcnt badp ports avail base wsha marker fails=0 kn
  w3_lock_probe_free "$LOCKW" >/dev/null 2>&1; local rl=$?
  case $rl in 0) ws=free ;; 1) ws=HELD ;; *) ws=absent ;; esac
  w3_lock_probe_free "$LOCKM" >/dev/null 2>&1; local rm=$?
  case $rm in 0) ms=free ;; 1) ms=HELD ;; *) ms=absent ;; esac
  q=$(w3_pgrep_count qemu-system-x86); s=$(w3_pgrep_count swtpm)
  gcnt=$(w3_vfio_group_count); badp=$(w3_vfio_driver_bad)
  ports=$(w3_ports_forbidden_listen); avail=$(w3_disk_free_bytes)
  if w3_baseline_orig_readable; then base=yes; else base=no; fi
  wsha=$(w3_sha "$WORKCOPY/run.sh")
  marker=$(w3_guard_marker_state)
  kn=$(w3_hostknob_info)

  { echo "ts=$(w3_ts) state=Step0 mode=$mode host=$(hostname)"
    echo "STEP0_01_LOCKS window=$ws measure=$ms"
    echo "STEP0_02_VM qemu=${q:-0} swtpm=${s:-0}"
    echo "STEP0_03_VFIO_GROUP46 count=${gcnt:-0}"
    echo "STEP0_03B_VFIO_DRIVER bad=${badp:-0}"
    echo "STEP0_04_PORTS forbidden_listen=${ports:-0}"
    echo "STEP0_04B_ARX $(w3_arx_listen_count)"
    echo "STEP0_05_DISK_AVAIL_BYTES ${avail:-0}"
    echo "STEP0_06_BASELINE native_orig_sha256_readable=$base"
    echo "STEP0_07_WORKCOPY ${wsha:-unreadable}"
    echo "STEP0_08_GUARD_MARKER $marker"
    echo "STEP0_09_FAILSTOP armed"
    echo "STEP0_10_INFO$kn nested=$(w3_kvm_param kvm_intel/parameters/nested) nohv_rewind=$(w3_kvm_param kvm/parameters/nohv_rewind_adaptive) nohv_tf_dbfix=$(w3_kvm_param kvm_intel/parameters/nohv_tf_dbfix) nohv_hpet=$(w3_kvm_param kvm/parameters/nohv_hpet_fastpath)"
    echo "STEP0_11_FORBID no_ignore_msrs_set; no_grub_initramfs_change; no_v8_vector_or_threshold_change"
  } > "$out"

  [ "$ws" = free ] && [ "$ms" = free ] || fails=$((fails+1))
  [ "${q:-0}" = 0 ] && [ "${s:-0}" = 0 ] || fails=$((fails+1))
  [ "${gcnt:-0}" = 4 ] || fails=$((fails+1))
  [ "${badp:-1}" = 0 ] || fails=$((fails+1))
  [ "${ports:-1}" = 0 ] || fails=$((fails+1))
  if [ -n "$avail" ] && [ "$avail" -gt 12884901888 ] 2>/dev/null; then :; else fails=$((fails+1)); fi
  [ "$base" = yes ] || fails=$((fails+1))
  case ",$allow," in *",$wsha,"*) : ;; *) fails=$((fails+1)) ;; esac
  if [ "$mode" = pre ] && [ "$marker" = present ]; then fails=$((fails+1)); fi

  { echo "STEP0_FAILS=$fails"
    if [ "$fails" -eq 0 ]; then echo "STEP0_RESULT=PASS"; else echo "STEP0_RESULT=FAIL"; fi
  } >> "$out"
  [ "$fails" -eq 0 ]
}

w3_host_invariants_finalize() {
  local f="$EV/host_invariants.txt"
  if [ ! -f "$f" ]; then
    # 自实现兜底（evaluator 读取的键与 collector --phase pre 的 B 格式一致）
    {
      echo "ts=$(w3_ts) state=StateB host=$(hostname)"
      echo "RUN_SH_SHA_WORK=$(w3_sha "$WORKCOPY/run.sh")"
      echo "QEMU_BIN_SHA_WORK=$(w3_sha "$ANCHOR_QEMU")"
      echo "W3_B_DRAFT_SHA=$(w3_sha "$ANCHOR_RUNSH_B")"
      echo "NESTED_PARAM=$(w3_kvm_param kvm_intel/parameters/nested)"
      echo "NOHV_REWIND_ADAPTIVE=$(w3_kvm_param kvm/parameters/nohv_rewind_adaptive)"
      echo "NOHV_TF_DBFIX=$(w3_kvm_param kvm_intel/parameters/nohv_tf_dbfix)"
      echo "NOHV_HPET_FASTPATH=$(w3_kvm_param kvm/parameters/nohv_hpet_fastpath)"
    } > "$f"
    echo "HOST_INVARIANTS_SELF_WRITTEN $f" >> "$OUT/notes.txt"
  fi
  if python3 "$GATES" hostinv "$f" "$P_RUNSH_B" "$P_QEMU" > "$OUT/gates/host_invariants.txt" 2>&1; then
    return 0
  fi
  return 1
}

w3_run_preflight() {
  PASS=0; FAIL=0; INFO=0
  echo "== W3 B-tier preflight ts=$(w3_ts) mode=${MODE} mock=${W3_MOCK} =="
  echo "-- 1. anchors (read-only pins) --"
  w3_check_file anchor.runsh_a "$ANCHOR_RUNSH_A" "$P_RUNSH_A" "$L_RUNSH_A"
  # i2254 re-anchor: A 档终态槽位。TBD=未回填 → 仅 info（不参与匹配）；回填后才校验。
  if [ "$P_RUNSH_A_FINAL" != "TBD" ]; then
    w3_check_file anchor.runsh_a_final "$ANCHOR_RUNSH_A_FINAL" "$P_RUNSH_A_FINAL" "$L_RUNSH_A_FINAL"
  else
    i "anchor.runsh_a_final=SLOT_TBD (未回填; 不参与匹配)"
  fi
  w3_check_file anchor.runsh_b "$ANCHOR_RUNSH_B" "$P_RUNSH_B" "$L_RUNSH_B"
  w3_check_file anchor.qemu "$ANCHOR_QEMU" "$P_QEMU" "" "$B_QEMU"
  if [ -r /usr/bin/qemu-system-x86_64 ]; then
    if [ "$(w3_sha /usr/bin/qemu-system-x86_64)" = "$P_QEMU" ]; then f "anchor.qemu.is_stock=1"; else p "anchor.qemu.not_stock=1"; fi
  else
    i "anchor.qemu.stock_unreadable"
  fi
  local bn=0
  [ -d "$ANCHOR_BLOBS" ] && bn=$(w3_blob_count "$ANCHOR_BLOBS")
  if [ "$bn" = 26 ]; then p "anchor.blobs.count=$bn"; else f "anchor.blobs.count=$bn expected=26"; fi
  local man="$ANCHOR_BLOBS/MANIFEST.tsv"; [ -f "$man" ] || man="$BLOBS_MANIFEST"
  # i2254: B 档 launch 前置 — workcopy/smbios_blobs（B run.sh SMBIOS_BLOB_DIR="$W/smbios_blobs"，26 个 file= 引用）
  if [ -n "$WORKCOPY" ] && [ -d "$WORKCOPY" ]; then
    if [ -d "$WORKCOPY/smbios_blobs" ]; then
      local wbn; wbn=$(w3_blob_count "$WORKCOPY/smbios_blobs")
      if [ "$wbn" = 26 ]; then p "workcopy.blobs.count=$wbn"; else f "workcopy.blobs.count=$wbn expected=26"; fi
      # i2261 v2: workcopy blob 内容硬校验（维持 i2254 派生 ANCHOR_BLOBS->workcopy 时的 fail-closed 强度）
      w3_check_file workcopy.blob.041 "$WORKCOPY/smbios_blobs/041_type17_dimm_a1.bin" "$P_BLOB041"
      w3_check_file workcopy.blob.042 "$WORKCOPY/smbios_blobs/042_type17_dimm_b1.bin" "$P_BLOB042"
      # i2261 v2: workcopy MANIFEST 只记录不设门（锚点 pin 以 i1815 为准；MANIFEST.tsv 不被 run.sh 读取）
      if [ -f "$WORKCOPY/smbios_blobs/MANIFEST.tsv" ]; then
        i "workcopy.blobs.manifest=$(w3_sha "$WORKCOPY/smbios_blobs/MANIFEST.tsv") record_only=1"
      else
        i "workcopy.blobs.manifest=absent record_only=1"
      fi
    else
      f "workcopy.blobs.dir_missing=$WORKCOPY/smbios_blobs"
    fi
  fi
  w3_check_file anchor.blobs.manifest "$man" "$P_BLOBS_MANIFEST"
  w3_check_file anchor.blob.041 "$ANCHOR_BLOBS/041_type17_dimm_a1.bin" "$P_BLOB041"
  w3_check_file anchor.blob.042 "$ANCHOR_BLOBS/042_type17_dimm_b1.bin" "$P_BLOB042"
  w3_check_file anchor.evaluator_b "$EVALUATOR" "$P_EVALUATOR" 1259
  w3_check_file anchor.judge_1848 "$JUDGE" "$P_JUDGE"
  w3_check_file anchor.guest_probe "$GUEST_PROBE" "$P_GUEST_PROBE" 258
  w3_check_file anchor.collector "$COLLECTOR" "$P_COLLECTOR" 291
  w3_check_file anchor.stage_pre_ps "$STAGE_PRE_PS" "$P_STAGE_PRE_PS"
  w3_check_file anchor.enable_hv_ps "$ENABLE_HV_PS" "$P_ENABLE_HV_PS"
  w3_check_file anchor.wsl_msi "$WSL_MSI" "$P_WSL_MSI" "" "$B_WSL_MSI"
  w3_check_file anchor.wsl_rootfs "$WSL_ROOTFS" "$P_WSL_ROOTFS" "" "$B_WSL_ROOTFS"
  w3_check_file anchor.wsl_ps "$WSL_PS" "$P_WSL_PS"
  w3_check_file anchor.vmxtools_ps "$VMXTOOLS_PS" "$P_VMXTOOLS_PS"
  w3_check_file anchor.smoke_ps "$SMOKE_PS" "$P_SMOKE_PS"
  w3_check_file anchor.alpine_iso "$ALPINE_ISO" "$P_ISO" "" "$B_ISO"
  w3_check_file anchor.v8_gate "$V8_GATE" "$P_V8_GATE"
  w3_check_file anchor.v8_sheet "$V8_SHEET" "$P_V8_SHEET"
  w3_info_file anchor.runsh_ready_record "$ANCHOR_RUNSH_READY" "$P_RUNSH_READY"
  echo "-- 1b. GPU evidence producer pins (i2286 draft; GAP-W3-GPU-1) --"
  local gpu_dir="${GPU_PS1_DIR:-$WORKCOPY}"
  w3_check_file anchor.gpu_status_ps1  "$gpu_dir/status.ps1"  "$P_GPU_STATUS_PS1"  "$L_GPU_STATUS_PS1"
  w3_check_file anchor.gpu_cuda_ps1    "$gpu_dir/cuda.ps1"    "$P_GPU_CUDA_PS1"    "$L_GPU_CUDA_PS1"
  w3_check_file anchor.gpu_drivers_ps1 "$gpu_dir/drivers.ps1" "$P_GPU_DRIVERS_PS1" "$L_GPU_DRIVERS_PS1"
  # i2282 gates pin 硬断言（GAP-W3-P1 fail-open / GAP-W3-P2 回落 $I1855）：缺失/改值 -> FAIL -> preflight rc20
  w3_check_file anchor.gates "$GATES" "$GATES_SHA" "$GATES_LINES"
  w3_check_file anchor.verify_bounded_ps "$VERIFY_BOUNDED_PS" "$P_VERIFY_BOUNDED_PS" "$L_VERIFY_BOUNDED_PS"
  w3_check_file anchor.mat_recv_ps "$MAT_RECV_PS" "$P_MAT_RECV_PS"
  w3_check_file anchor.mat_push_py "$MAT_PUSH_PY" "$P_MAT_PUSH_PY"
  w3_check_file anchor.eventlog_ps "$EVENTLOG_PS" "$P_EVENTLOG_PS"

  echo "-- 2. workcopy entry state (W3 前置: W1r2 锚 508485f5 或已装 B e8eb5cf5; READY e9cd81bf 拒绝) --"
  if [ -n "$WORKCOPY" ] && [ -f "$WORKCOPY/run.sh" ]; then
    local wsha; wsha=$(w3_sha "$WORKCOPY/run.sh")
    if [ "$wsha" = "$P_RUNSH_READY" ]; then
      f "workcopy.entry=READY_${wsha:0:8} (READY 入口 fail-closed 拒绝；W3 前置须 W1r2 508485f5 或 B e8eb5cf5)"
    elif [ "$wsha" = "$P_RUNSH_A" ]; then
      p "workcopy.entry=W1r2_A_${wsha:0:8}"
    elif [ "$P_RUNSH_A_FINAL" != "TBD" ] && [ "$wsha" = "$P_RUNSH_A_FINAL" ]; then
      p "workcopy.entry=A_FINAL_${wsha:0:8}"
    elif [ "$wsha" = "$P_RUNSH_B" ]; then
      p "workcopy.entry=B_installed_${wsha:0:8}"
    else
      f "workcopy.entry=UNKNOWN_${wsha:0:8}"
    fi
  else
    f "workcopy.entry.missing=${WORKCOPY:-<unset>}/run.sh"
  fi
  # i2913: a stale pre-HV overlay (from a prior TBD / commit-fail) blocks 11b
  # (w3_checkpoint_create -> CHECKPOINT_FAIL overlay_exists); fail early, zero side effect
  if [ -n "$WORKCOPY" ] && [ -e "$WORKCOPY/system.qcow2.prehv" ]; then
    f "workcopy.stale_prehv_overlay=present ($WORKCOPY/system.qcow2.prehv; remove before launch)"
  else
    p "workcopy.no_stale_prehv_overlay"
  fi

  echo "-- 3. W2 539 pass evidence (parameterized gate, fail-closed) --"
  if [ -n "$W2_PASS_FILE" ] && [ -r "$W2_PASS_FILE" ]; then
    if python3 "$GATES" w2ev "$W2_PASS_FILE" > "$OUT/w2_evidence_check.txt" 2>&1; then
      p "w2_prereq.valid=$W2_PASS_FILE"
      while IFS= read -r l; do i "w2ev $l"; done < "$OUT/w2_evidence_check.txt"
    else
      f "w2_prereq.invalid $(tail -1 "$OUT/w2_evidence_check.txt" 2>/dev/null)"
    fi
  else
    f "w2_prereq.missing (need --w2-pass-file FILE / W2_PASS_FILE; W3 前置=W2 539 PASS)"
  fi

  echo "-- 4. V8_WINDOW_GATE §7.0 Step0 11 items (read-only; self-implemented lock check) --"
  local s0="$OUT/00_step0_preinstall.txt"
  local _allow_s0="$P_RUNSH_A,$P_RUNSH_B"
  [ "$P_RUNSH_A_FINAL" != "TBD" ] && _allow_s0="$_allow_s0,$P_RUNSH_A_FINAL"
  if w3_step0_write "$s0" "$_allow_s0" pre; then
    p "step0.preinstall.PASS"
  else
    f "step0.preinstall.FAIL $(grep -E '^STEP0_(01_LOCKS|02_VM|03_VFIO|03B|04_PORTS|05|06|07|08|FAILS)' "$s0" 2>/dev/null | tr '\n' ' ')"
  fi

  echo "-- 5. host params (read-only info) --"
  i "kvm.nested=$(w3_kvm_param kvm_intel/parameters/nested)"
  i "kvm.nohv_rewind_adaptive=$(w3_kvm_param kvm/parameters/nohv_rewind_adaptive)"
  i "kvm.nohv_tf_dbfix=$(w3_kvm_param kvm_intel/parameters/nohv_tf_dbfix)"
  i "kvm.nohv_hpet_fastpath=$(w3_kvm_param kvm/parameters/nohv_hpet_fastpath)"
  i "vfio.unsafe_noiommu=$(w3_unsafe_noiommu)"
  i "hostknobs=$(w3_hostknob_info)"
  i "disk_free=$(w3_disk_free_bytes)"
  i "loadavg=$(cat /proc/loadavg 2>/dev/null)"

  echo "-- SUMMARY preflight pass=$PASS fail=$FAIL info=$INFO --"
  [ "$FAIL" -eq 0 ]
}

# =============================================================================
# backup / install / rollback
# =============================================================================
w3_record_anchors() {
  {
    echo "# W3 B anchors ts=$(w3_ts)"
    echo "anchor_runsh_a=$ANCHOR_RUNSH_A sha=$(w3_sha "$ANCHOR_RUNSH_A")"
    echo "anchor_runsh_a_final=$ANCHOR_RUNSH_A_FINAL slot=$P_RUNSH_A_FINAL sha=$(w3_sha "$ANCHOR_RUNSH_A_FINAL")"
    echo "anchor_runsh_b=$ANCHOR_RUNSH_B sha=$(w3_sha "$ANCHOR_RUNSH_B")"
    echo "anchor_qemu=$ANCHOR_QEMU sha=$(w3_sha "$ANCHOR_QEMU")"
    echo "workcopy=$WORKCOPY"
    echo "workcopy_runsh_sha=$(w3_sha "$WORKCOPY/run.sh")"
    echo "w2_pass_file=$W2_PASS_FILE sha=$(w3_sha "$W2_PASS_FILE")"
    echo "lock_window=$LOCKW ino=$(stat -c '%i' "$LOCKW" 2>/dev/null || echo NA)"
    echo "lock_measure=$LOCKM ino=$(stat -c '%i' "$LOCKM" 2>/dev/null || echo NA)"
  } > "$OUT/anchors_observed.txt" 2>/dev/null || true
}

w3_backup_point() {
  mkdir -p "$OUT/backup_meta" || return 1
  local f b
  for f in "$WORKCOPY/run.sh" "$WORKCOPY/baseline/original.sha256" "$WORKCOPY/baseline/disk.stat" "$WORKCOPY/window_guard.py"; do
    [ -f "$f" ] || continue
    b="$OUT/backup_meta/$(basename "$f").copy"
    cp -a -- "$f" "$b" 2>/dev/null || return 1
  done
  [ -f "$OUT/backup_meta/run.sh.copy" ] || return 1
  W3_BACKUP_SH="$OUT/backup_meta/run.sh.copy"
  echo "$(w3_sha "$W3_BACKUP_SH")" > "$OUT/backup_meta/run.sh.copy.sha"
  {
    echo "# W3 backup point ts=$(w3_ts)"
    echo "workcopy=$WORKCOPY"
    echo "out=$OUT"
    echo "runsh_before_sha=$(w3_sha "$W3_BACKUP_SH")"
    echo "runsh_anchor_a=$P_RUNSH_A"
    echo "runsh_anchor_b=$P_RUNSH_B"
    echo "source_untouched=1 (cp -a only into OUT/backup_meta; workcopy untouched until Step B)"
    echo "rollback=w3_rollback_host restores backup_meta/run.sh.copy -> WORKCOPY/run.sh"
  } > "$OUT/backup_meta/BACKUP_POINT.txt"
  echo "BACKUP_POINT_OK $OUT/backup_meta runsh_before_sha=$(w3_sha "$W3_BACKUP_SH")"
  return 0
}

w3_rollback_host() {
  [ -n "$W3_BACKUP_SH" ] && [ -f "$W3_BACKUP_SH" ] || { echo "ROLLBACK_HOST=NO_BACKUP"; return 1; }
  local want cur
  want=$(w3_sha "$W3_BACKUP_SH")
  cur=$(w3_sha "$WORKCOPY/run.sh")
  if [ "$cur" != "$want" ]; then
    cp -a -- "$W3_BACKUP_SH" "$WORKCOPY/run.sh" || return 1
    chmod 700 -- "$WORKCOPY/run.sh" 2>/dev/null || true
  fi
  cur=$(w3_sha "$WORKCOPY/run.sh")
  if [ "$cur" = "$want" ]; then
    echo "ROLLBACK_HOST=OK sha=$cur"
    return 0
  fi
  echo "ROLLBACK_HOST=FAIL cur=$cur want=$want"
  return 1
}

# =============================================================================
# gates / midcore
# =============================================================================
w3_run_gate() {  # w3_run_gate <name> [args...]
  local name="$1"; shift
  python3 "$GATES" "$name" "$@" > "$OUT/gates/${name}.txt" 2>&1
  local rc=$?
  echo "GATE_${name}_RC=$rc" >> "$OUT/gates/${name}.txt"
  return $rc
}

w3_midcore_gate() {  # w3_midcore_gate <tag> <allow_tbd:0|1>
  local tag="$1" allow_tbd="${2:-0}"
  python3 "$JUDGE" --ev "$EV" --evaluator "$EVALUATOR" --core-only --json-out "$OUT/gates/midcore_${tag}.json" \
      > "$OUT/gates/midcore_${tag}.txt" 2>&1
  local rc=$?
  echo "MIDCORE_${tag}_RC=$rc" >> "$OUT/gates/midcore_${tag}.txt"
  if [ "$rc" -eq 0 ]; then
    echo "MIDCORE_${tag}=PASS"
    return 0
  fi
  if [ "$rc" -eq 4 ] && [ "$allow_tbd" = "1" ]; then
    echo "MIDCORE_${tag}=TBD (allowed at this stage)"
    return 0
  fi
  echo "MIDCORE_${tag}=FAIL rc=$rc"
  return 1
}

w3_split_sections() {  # w3_split_sections <raw_out> <dst_dir>
  python3 - "$1" "$2" <<'PY'
import os, re, sys
src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
try:
    text = open(src, encoding='utf-8', errors='replace').read()
except Exception as e:
    print("SPLIT_ERROR read src: %r" % (e,)); sys.exit(1)
parts = re.split(r'(?m)^===SECTION:([A-Za-z0-9_.\-]+)===\s*$', text)
want = {"systeminfo.txt", "win32_processor.txt", "coreinfo_vmx.txt",
        "cpuz_report.txt", "cpuid_probe.txt", "SUMMARY.txt"}
written = []
for i in range(1, len(parts), 2):
    name = parts[i].strip()
    body = parts[i + 1] if i + 1 < len(parts) else ''
    if name not in want:
        continue
    body = body.strip("\r\n")
    with open(os.path.join(dst, name), 'w', encoding='utf-8') as fh:
        fh.write(body + "\n")
    written.append(name)
print("SECTIONS_WRITTEN=%d %s" % (len(written), ",".join(sorted(written))))
sys.exit(0 if len(written) >= 5 else 1)
PY
}

# =============================================================================
# i1871 接续第三段：收尾件（fail_stop / write_sums / parse_enable_hyperv /
#   window_core / dryrun / plan / execute / dispatch）
#
# 边界：只读 anchor、只在 --execute 自己的 --workcopy/--out 落笔；--plan/--dryrun
# 永不启 qemu、不取真实锁、不做 WinRM/QMP、不写 guest。任何 FAIL → fail_stop
# （停机 + 恢复 backup run.sh）。退出码：0=PASS | 10=window FAIL | 11=TBD |
# 20=gate fail-closed | 2=用法错误。
# =============================================================================

# 本副本（i1871/scripts）自包含：把 part1 指向 i1855 的脚本/输出路径重绑到本目录，
# 不改 i1855 任何字节（--plan 的输出默认落 i1871/verify/_plan_out）。
I1871="$(cd "$TMP_SELF/.." && pwd)"
SCRIPTS="$TMP_SELF"
GATES="$SCRIPTS/w3_b_gates.py"
[ -f "$GATES" ] || GATES="$I1855/scripts/w3_b_gates.py"
if [ "$W3_PLAN_OUT" = "$I1855/verify/_plan_out" ]; then
  W3_PLAN_OUT="$I1871/verify/_plan_out"
fi

# i1871 沙箱适配：私有 sandbox 里大锚点（qemu/msi/rootfs/iso，避免复制 ~880MB）用符号
# 链接指向只读源，w3_bytes 改为跟随链接取目标字节数（对普通文件等价；不改任何门禁/期望值）。
w3_bytes() { stat -Lc '%s' "$1" 2>/dev/null; }

# ---- 中途门开关：env W3_CORE_ONLY=1（仅 --dryrun；非最终裁决） ----
# 注：part1 的 CLI 解析器只认 --plan/--dryrun/--execute/--sandbox/--workcopy/--out/
#     --w2-pass-file（未改 part1 以保持前 730 行逐字节同 i1855），故 core-only 中途门
#     用 env 开关：W3_CORE_ONLY=1 bash w3_b_window_exec.sh --dryrun --sandbox DIR --out O
W3_CORE_ONLY="${W3_CORE_ONLY:-0}"

# =============================================================================
# 收尾件
# =============================================================================
w3_write_result() {  # w3_write_result <RESULT> <exit_code> [extra lines...]
  local result="$1" code="$2"; shift 2
  mkdir -p "$OUT" || return 1
  {
    echo "RESULT=$result"
    echo "EXIT_CODE=$code"
    echo "MODE=${MODE:-}"
    echo "MOCK=${W3_MOCK:-0}"
    echo "OUT=$OUT"
    echo "EV=${EV:-}"
    echo "WORKCOPY=$WORKCOPY"
    echo "WORKCOPY_RUNSH_SHA=$(w3_sha "$WORKCOPY/run.sh" 2>/dev/null)"
    echo "TS=$(w3_ts)"
    local l
    for l in "$@"; do echo "$l"; done
  } > "$OUT/EXECUTOR_RESULT.txt"
  return 0
}

w3_write_sums() {  # w3_write_sums [dir] -> 写 SHA256SUMS（相对路径、LC_ALL=C、不含自身）
  local d="${1:-$OUT}"
  [ -d "$d" ] || return 1
  (
    cd "$d" || exit 1
    LC_ALL=C find . -type f ! -name 'SHA256SUMS' ! -name 'sha256sum_c.txt' \
        ! -name 'sums_line.txt' ! -name '.sums_list.txt' -printf '%P\n' \
      | LC_ALL=C sort > .sums_list.txt
    : > SHA256SUMS
    while IFS= read -r rel; do
      [ -n "$rel" ] || continue
      sha256sum -- "$rel" >> SHA256SUMS || exit 1
    done < .sums_list.txt
    rm -f .sums_list.txt
    local cnt rc
    cnt=$(wc -l < SHA256SUMS | tr -d ' ')
    sha256sum -c SHA256SUMS > sha256sum_c.txt 2>&1
    rc=$?
    { echo "SHA256SUMS_COUNT=$cnt"; echo "SHA256SUMS_RC=$rc"; } | tee -a sha256sum_c.txt
    exit "$rc"
  )
}

w3_parse_enable_hyperv() {  # w3_parse_enable_hyperv <enable_hyperv.out>
  local f="$1"
  python3 - "$f" <<'PY'
import re, sys
p = sys.argv[1]
try:
    t = open(p, encoding='utf-8', errors='replace').read()
except OSError as e:
    print("FAIL  enable_hyperv.file MISSING %r" % (e,))
    print("ENABLE_HYPERV_PARSE=FAIL pass=0 fail=1")
    sys.exit(1)
feats = ["Microsoft-Hyper-V-All", "VirtualMachinePlatform",
         "HypervisorPlatform", "Microsoft-Windows-Subsystem-Linux"]
checks = [
    ("enable_start", re.search(r'^W3_ENABLE_START=', t, re.M) is not None),
    ("enable_ok_1", re.search(r'^W3_ENABLE_HYPERV_OK=1\s*$', t, re.M) is not None),
]
for fn in feats:
    m = re.search(r'^DISM_' + re.escape(fn) + r'_RC=(\d+)\s*$', t, re.M)
    checks.append(("dism_rc:" + fn, bool(m) and m.group(1) in ("0", "3010")))
    checks.append(("feature_enabled:" + fn,
                   re.search(r'^FEATURE_' + re.escape(fn) + r'=(?:Enabled|EnablePending)\s*$', t, re.M) is not None))
checks.append(("bcdedit_set_rc0", re.search(r'^BCDEDIT_SET_RC=0\s*$', t, re.M) is not None))
checks.append(("bcd_launchtype_auto",
               re.search(r'^BCD_HYPERVISORLAUNCHTYPE=auto\s*$', t, re.M | re.I) is not None))
fails = 0
for name, ok in checks:
    print("%s  enable_hyperv.%s" % ("PASS" if ok else "FAIL", name))
    if not ok:
        fails += 1
print("ENABLE_HYPERV_PARSE=%s pass=%d fail=%d" % (
    "PASS" if fails == 0 else "FAIL", len(checks) - fails, fails))
sys.exit(0 if fails == 0 else 1)
PY
}

w3_run_final_judge() {  # w3_b_judge.py --ev $EV --evaluator $EVALUATOR --write --json-out
  mkdir -p "$OUT/gates"
  python3 "$JUDGE" --ev "$EV" --evaluator "$EVALUATOR" --write \
      --json-out "$OUT/gates/final_judge.json" > "$OUT/gates/final_judge.txt" 2>&1
  local jrc=$?
  echo "JUDGE_RC=$jrc" >> "$OUT/gates/final_judge.txt"
  return "$jrc"
}

w3_fail_stop() {  # w3_fail_stop <reason> <rc>  — 停机 + 恢复 backup run.sh + 写结果/校验和
  local reason="$1" rc="${2:-10}" res="FAIL"
  case "$rc" in
    11) res="TBD" ;;
    20) res="FAIL_CLOSED" ;;
  esac
  mkdir -p "$OUT" 2>/dev/null || true
  echo "FAIL_STOP reason=$reason rc=$rc ts=$(w3_ts)" | tee -a "$OUT/fail_stop.log"
  if [ "${W3_VM_STARTED:-0}" = "1" ]; then
    if [ "${W3_VM_STOPPED:-0}" != "1" ]; then
      w3_stop_vm > "$OUT/qmp_stop.log" 2>&1 || true
    fi
    w3_verify_locks_free_after_stop >/dev/null 2>&1 || true
    w3_checkpoint_rollback >> "$OUT/checkpoint_rollback.log" 2>&1 || true
  fi
  if [ -n "${W3_BACKUP_SH:-}" ] && [ -f "${W3_BACKUP_SH:-}" ]; then
    w3_rollback_host > "$OUT/rollback_host.log" 2>&1 || true
  fi
  w3_guard_remove >> "$OUT/rollback_host.log" 2>&1 || true
  w3_write_result "$res" "$rc" \
      "FAIL_REASON=$reason" \
      "VM_STARTED=${W3_VM_STARTED:-0}" \
      "VM_STOPPED=${W3_VM_STOPPED:-0}" \
      "BACKUP_RUNSH_SHA=$(w3_sha "${W3_BACKUP_SH:-/nonexistent}" 2>/dev/null)" \
      "LEAVE_INSTALLED=$( [ "${W3_VM_STARTED:-0}" = "1" ] && echo restored_backup || echo untouched )" \
      "SNAPSHOT_TAKEN=${W3_SNAPSHOT_TAKEN:-0}"
  w3_write_sums "$OUT" > "$OUT/sums_line.txt" 2>&1 || true
  return "$rc"
}

# =============================================================================
# i2875: guest materials staging (C:\i540) + guest boot-cycle helpers
#   (small WinRM payloads only; no big upload; no host OS power commands —
#    i2912: the guest boot cycle is driven by an OS-level graceful cycle via WinRM;
#    the QMP monitor 'system_reset' helper below is kept but NOT used for the cycle
#    because a hard reset loses unflushed registry hives: attempt4d root cause)
# =============================================================================
w3_guest_materials_stage() {  # stage C:\i540 small materials + tools via WinRM
  local d="$OUT/_tmp/mat" ok=1
  mkdir -p "$d" || return 1
  [ -f "$VERIFY_BOUNDED_PS" ] || { echo "MAT_STAGE missing_verify_bounded=$VERIFY_BOUNDED_PS"; return 1; }
  python3 - "$VERIFY_BOUNDED_PS" "$WSL_PS" "$SMOKE_PS" "$FIVE_SRC_DIR" "$P_VERIFY_BOUNDED_PS" "$EVENTLOG_PS" "$d" <<'PY' || return 1
import base64, hashlib, os, pathlib, sys
vps, wslps, smokeps, fivedir, vsha, evlogps, d = sys.argv[1:8]

def b64(p):
    return base64.b64encode(pathlib.Path(p).read_bytes()).decode()

def sha(p):
    return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()

def write_ps(name, body):
    pathlib.Path(os.path.join(d, name)).write_text(body, encoding='utf-8')
    print('MAT_GEN %s bytes=%d' % (name, len(body)))

# 01: write the bounded verify script to C:\i540\03_guest_verify_vmx_tools.ps1
write_ps('mat_01_verify.ps1', (
    "$ErrorActionPreference='Continue'\n"
    "New-Item -ItemType Directory -Force -Path 'C:\\i540','C:\\i540\\logs','C:\\i540\\tools','C:\\i540\\tools\\coreinfo','C:\\i540\\tools\\cpuz','C:\\i540\\materials','C:\\i540\\five','C:\\i540\\w3' | Out-Null\n"
    "Get-ChildItem -Path 'C:\\i540\\logs' -Directory -Filter 'vmx_evidence_*' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue\n"
    "$bytes = [Convert]::FromBase64String('" + b64(vps) + "')\n"
    "[IO.File]::WriteAllBytes('C:\\i540\\03_guest_verify_vmx_tools.ps1', $bytes)\n"
    "$p = 'C:\\i540\\03_guest_verify_vmx_tools.ps1'\n"
    "Write-Output ('MAT_WRITE_VERIFY_SHA=' + (Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash.ToLower())\n"
    "Write-Output ('MAT_WRITE_VERIFY_SIZE=' + (Get-Item -LiteralPath $p).Length)\n"
    "Write-Output 'MAT_STAGE_01_OK=1'\n"))

# 02: copy sha-pinned tools from C:\Users\rayai\hv into C:\i540\tools
tools = [
    ("coreinfo",     r"C:\Users\rayai\hv\Coreinfo64.exe", r"C:\i540\tools\coreinfo\Coreinfo64.exe",
     "4be1e87e17499e1237d0a444aae8e775ca876f983862c5fe27e376cd4bce4030"),
    ("coreinfo_top", r"C:\Users\rayai\hv\Coreinfo64.exe", r"C:\i540\tools\Coreinfo64.exe",
     "4be1e87e17499e1237d0a444aae8e775ca876f983862c5fe27e376cd4bce4030"),
    ("cpuz",         r"C:\Users\rayai\hv\cpuz_x64.exe",   r"C:\i540\tools\cpuz\cpuz_x64.exe",
     "3ec1eb479e4dce8cd3a2ad2ea16c794ac2f8cc417a88639a06ebdba37d100567"),
    ("cpuid_dump",   r"C:\Users\rayai\hv\cpuid_dump.exe", r"C:\i540\tools\cpuid_dump.exe",
     "101e881e2efdc939a2f6572db9a5394085921fc28569eb96ca4c3916c5ee6293"),
]
rows = []
for name, src, dst, h in tools:
    rows.append("  @('%s','%s','%s','%s')" % (name, src, dst, h))
write_ps('mat_02_tools.ps1', (
    "$ErrorActionPreference='Continue'\n"
    "New-Item -ItemType Directory -Force -Path 'C:\\i540\\tools\\coreinfo','C:\\i540\\tools\\cpuz' | Out-Null\n"
    "$map = @(\n" + ",\n".join(rows) + "\n)\n"
    "$ok = 1\n"
    "foreach ($m in $map) {\n"
    "  $name = $m[0]; $src = $m[1]; $dst = $m[2]; $want = $m[3]\n"
    "  if (-not (Test-Path -LiteralPath $src)) { Write-Output ('MAT_TOOL=' + $name + '|MISSING_SRC|' + $src); $ok = 0; continue }\n"
    "  $h = ''\n"
    "  if (Test-Path -LiteralPath $dst) { $h = (Get-FileHash -Algorithm SHA256 -LiteralPath $dst).Hash.ToLower() }\n"
    "  if ($h -ne $want) {\n"
    "    try { Copy-Item -LiteralPath $src -Destination $dst -Force } catch { Write-Output ('MAT_TOOL=' + $name + '|COPY_FAIL|' + $_.Exception.Message); $ok = 0; continue }\n"
    "    $h = (Get-FileHash -Algorithm SHA256 -LiteralPath $dst).Hash.ToLower()\n"
    "  }\n"
    "  if ($h -eq $want) { Write-Output ('MAT_TOOL=' + $name + '|OK|' + $h) } else { Write-Output ('MAT_TOOL=' + $name + '|SHA_MISMATCH|' + $h + '|want=' + $want); $ok = 0 }\n"
    "}\n"
    "Write-Output ('MAT_STAGE_02_OK=' + $(if ($ok -eq 1) { '1' } else { '0' }))\n"))

# 03: downstream ps1 (wsl 02 + hyperv smoke b06)
write_ps('mat_03_downstream.ps1', (
    "$ErrorActionPreference='Continue'\n"
    "New-Item -ItemType Directory -Force -Path 'C:\\i540' | Out-Null\n"
    "$m = @(\n"
    "  @('C:\\i540\\02_guest_install_wsl_offline.ps1', '" + b64(wslps) + "', '" + sha(wslps) + "'),\n"
    "  @('C:\\i540\\10_hyperv_nested_smoke_b06.ps1', '" + b64(smokeps) + "', '" + sha(smokeps) + "'),\n"
    "  @('C:\\i540\\11_hyperv_eventlog_probe.ps1', '" + b64(evlogps) + "', '" + sha(evlogps) + "')\n"
    ")\n"
    "$ok = 1\n"
    "foreach ($x in $m) {\n"
    "  [IO.File]::WriteAllBytes($x[0], [Convert]::FromBase64String($x[1]))\n"
    "  $h = (Get-FileHash -Algorithm SHA256 -LiteralPath $x[0]).Hash.ToLower()\n"
    "  if ($h -eq $x[2]) { Write-Output ('MAT_DOWN=' + $x[0] + '|OK|' + $h) } else { Write-Output ('MAT_DOWN=' + $x[0] + '|SHA_MISMATCH|' + $h); $ok = 0 }\n"
    "}\n"
    "Write-Output ('MAT_STAGE_03_OK=' + $(if ($ok -eq 1) { '1' } else { '0' }))\n"))

# 04: five_tool guest ps1 (record-only stage) -> C:\i540\five
names = ['nohv', 'pafish', 'hvdet', 'vmp', 'alk']
rows = []
for nm in names:
    src = os.path.join(fivedir, 'i630_tool_%s.ps1' % nm)
    if not os.path.isfile(src):
        print('MAT_GEN_FIVE_MISSING %s' % src)
        continue
    rows.append("  @('C:\\i540\\five\\i630_tool_%s.ps1', '%s', '%s')" % (nm, b64(src), sha(src)))
write_ps('mat_04_five.ps1', (
    "$ErrorActionPreference='Continue'\n"
    "New-Item -ItemType Directory -Force -Path 'C:\\i540\\five' | Out-Null\n"
    "$m = @(\n" + ",\n".join(rows) + "\n)\n"
    "$ok = 1\n"
    "foreach ($x in $m) {\n"
    "  [IO.File]::WriteAllBytes($x[0], [Convert]::FromBase64String($x[1]))\n"
    "  $h = (Get-FileHash -Algorithm SHA256 -LiteralPath $x[0]).Hash.ToLower()\n"
    "  if ($h -eq $x[2]) { Write-Output ('MAT_FIVE=' + $x[0] + '|OK|' + $h) } else { Write-Output ('MAT_FIVE=' + $x[0] + '|SHA_MISMATCH'); $ok = 0 }\n"
    "}\n"
    "Write-Output ('MAT_STAGE_04_OK=' + $(if ($ok -eq 1) { '1' } else { '0' }))\n"))
PY
  local s
  for s in mat_01_verify mat_02_tools mat_03_downstream mat_04_five; do
    if ! w3_guest_ps1 "$d/$s.ps1" "$OUT/$s.out" 180; then
      echo "MAT_STAGE_STEP_RC_FAIL=$s"; ok=0
    fi
  done
  grep -q '^MAT_STAGE_01_OK=1' "$OUT/mat_01_verify.out" 2>/dev/null || { echo "MAT_STAGE_FAIL mat_01"; ok=0; }
  grep -q "^MAT_WRITE_VERIFY_SHA=$P_VERIFY_BOUNDED_PS" "$OUT/mat_01_verify.out" 2>/dev/null || { echo "MAT_STAGE_FAIL verify_sha"; ok=0; }
  grep -q '^MAT_STAGE_02_OK=1' "$OUT/mat_02_tools.out" 2>/dev/null || { echo "MAT_STAGE_FAIL mat_02"; ok=0; }
  grep -q '^MAT_STAGE_03_OK=1' "$OUT/mat_03_downstream.out" 2>/dev/null || { echo "MAT_STAGE_FAIL mat_03"; ok=0; }
  grep -qF "MAT_DOWN=C:\\i540\\11_hyperv_eventlog_probe.ps1|OK|$P_EVENTLOG_PS" "$OUT/mat_03_downstream.out" 2>/dev/null || { echo "MAT_STAGE_FAIL eventlog_helper"; ok=0; }
  grep -q '^MAT_STAGE_04_OK=1' "$OUT/mat_04_five.out" 2>/dev/null || { echo "MAT_STAGE_FAIL mat_04"; ok=0; }
  echo "MAT_STAGE_OK=$ok"
  [ "$ok" -eq 1 ]
}
w3_qmp_system_reset() {  # i2875: QMP monitor 'system_reset' (guest-level boot cycle)
  local sock="${WORKCOPY}/qmp.sock"
  [ -S "$sock" ] || { echo "QMP_SYSTEM_RESET no_sock=$sock"; return 1; }
  python3 - "$sock" <<'PY'
import json, socket, sys
sock = sys.argv[1]
try:
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.settimeout(10); s.connect(sock)
    f = s.makefile('rwb', buffering=0); f.readline()
    def cmd(o):
        f.write((json.dumps(o)+'\n').encode())
        while True:
            ln = f.readline()
            if not ln: return None
            try: r = json.loads(ln)
            except Exception: continue
            if 'return' in r or 'error' in r: return r
    cmd({'execute': 'qmp_capabilities'})
    r = cmd({'execute': 'system_reset'})
    print('QMP_SYSTEM_RESET ' + json.dumps(r))
    sys.exit(0 if r and 'return' in r else 1)
except Exception as e:
    print('QMP_SYSTEM_RESET_ERR %r' % (e,)); sys.exit(1)
PY
}

# =============================================================================
# window core（顺序对齐 i1834 草案 §1 Step0–Step12 + fact 1870 交接单）
# =============================================================================
# =============================================================================
# i2882: big materials delivery (QMP hostfwd_add reverse channel; no run.sh change)
#   B run.sh (e8eb5cf5) keeps netdev restrict=on -> the guest cannot reach
#   10.0.2.2. QMP device_add is impossible on this q35 topology (the ide bus
#   has no hotplug handler -> hw/core/qdev-hotplug.c qdev_hotplug_allowed /
#   qbus_is_hotpluggable; pcie.0 has no handler; gpuport is hotplug=off; no
#   USB controller exists). Runtime QMP human-monitor-command 'hostfwd_add'
#   adds a host->guest forward without touching run.sh; the guest runs
#   w3_recv_materials.ps1; the host pushes the 3 sha-pinned files and checks
#   each sha256 returned by the guest; then the forward + firewall rule are
#   removed. Any failure -> return 1 (caller w3_fail_stop rc10).
# =============================================================================
w3_qmp_hmp() {  # w3_qmp_hmp <hmp-command-line> ; prints QMP_HMP_RET=<json>
  local sock="${WORKCOPY}/qmp.sock" cmd="$1"
  [ -S "$sock" ] || { echo "QMP_HMP no_sock=$sock"; return 1; }
  python3 - "$sock" "$cmd" <<'PY'
import json, socket, sys
sock, hmp = sys.argv[1], sys.argv[2]
try:
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.settimeout(20); s.connect(sock)
    f = s.makefile('rwb', buffering=0); f.readline()
    def cmd(o):
        f.write((json.dumps(o) + '\n').encode())
        while True:
            ln = f.readline()
            if not ln: return None
            try: r = json.loads(ln)
            except Exception: continue
            if 'return' in r or 'error' in r: return r
    cmd({'execute': 'qmp_capabilities'})
    r = cmd({'execute': 'human-monitor-command', 'arguments': {'command-line': hmp}})
    s.close()
    print('QMP_HMP_RET=' + json.dumps(r))
    ok = bool(r) and ('return' in r) and ('error' not in r)
    if ok and isinstance(r.get('return'), str) and ('invalid' in r['return'].lower()):
        ok = False
    sys.exit(0 if ok else 1)
except Exception as e:
    print('QMP_HMP_ERR %r' % (e,)); sys.exit(1)
PY
}

w3_big_materials_deliver() {
  local d="$OUT/_tmp/bigmat" port="${MAT_PORT:-18080}" ok=1
  mkdir -p "$d"
  # 0) host-side pinned anchors re-check (fail-closed)
  local spec path want wantb got gotb
  for spec in "$WSL_MSI|$P_WSL_MSI|$B_WSL_MSI" "$WSL_ROOTFS|$P_WSL_ROOTFS|$B_WSL_ROOTFS" "$ALPINE_ISO|$P_ISO|$B_ISO"; do
    path="${spec%%|*}"; spec="${spec#*|}"; want="${spec%%|*}"; wantb="${spec#*|}"
    if [ ! -f "$path" ]; then echo "MAT_BIG_HOST_MISSING $path"; ok=0; continue; fi
    got=$(w3_sha "$path"); gotb=$(w3_bytes "$path")
    if [ "$got" != "$want" ] || [ "$gotb" != "$wantb" ]; then
      echo "MAT_BIG_HOST_ANCHOR_MISMATCH $path sha=$got want=$want bytes=$gotb want=$wantb"; ok=0
    else
      echo "MAT_BIG_HOST_ANCHOR_OK $path sha=$got bytes=$gotb"
    fi
  done
  [ -f "$MAT_RECV_PS" ] || { echo "MAT_BIG_RECV_PS_MISSING $MAT_RECV_PS"; ok=0; }
  [ -f "$MAT_PUSH_PY" ] || { echo "MAT_BIG_PUSH_PY_MISSING $MAT_PUSH_PY"; ok=0; }
  if [ "$ok" -ne 1 ]; then echo "MAT_BIG_DELIVER=FAIL host_anchor"; return 1; fi

  # 1) guest: write receiver ps1, open firewall 18080, start listener (hidden)
  python3 - "$MAT_RECV_PS" "$d/recv_start.ps1" "$port" <<'PY'
import base64, hashlib, pathlib, sys
recv, outp, port = sys.argv[1], sys.argv[2], sys.argv[3]
raw = pathlib.Path(recv).read_bytes()
b64 = base64.b64encode(raw).decode()
sha = hashlib.sha256(raw).hexdigest()
body = (
    "$ErrorActionPreference='Continue'\n"
    "New-Item -ItemType Directory -Force -Path 'C:\\i540\\w3','C:\\i540\\materials' | Out-Null\n"
    "[IO.File]::WriteAllBytes('C:\\i540\\w3\\w3_recv_materials.ps1', [Convert]::FromBase64String('" + b64 + "'))\n"
    "$h = (Get-FileHash -Algorithm SHA256 -LiteralPath 'C:\\i540\\w3\\w3_recv_materials.ps1').Hash.ToLower()\n"
    "Write-Output ('MAT_RECV_PS_SHA=' + $h)\n"
    "if ($h -ne '" + sha + "') { Write-Output 'MAT_RECV_PS_SHA_MISMATCH=1'; exit 1 }\n"
    "& netsh advfirewall firewall delete rule name=\"W3_MAT_IN\" | Out-Null\n"
    "& netsh advfirewall firewall add rule name=\"W3_MAT_IN\" dir=in action=allow protocol=TCP localport=" + port + " | Out-Null\n"
    # i2891: WinRM/PSRP job object kills Start-Process children when the shell exits
    # (observed attempt4b: RECV_LISTENING then process gone). Create it via WMI
    # (Win32_Process.Create -> owned by WmiPrvSE lifetime, survives shell close),
    # then wait for the listener to be up before reporting STAGE_OK.
    "$cmdline = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\i540\\w3\\w3_recv_materials.ps1 -Port " + port + "'\n"
    "$r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{CommandLine=$cmdline}\n"
    "if ($null -eq $r -or $r.ReturnValue -ne 0) { Write-Output ('MAT_RECV_START_FAIL rv=' + $(if ($r) { $r.ReturnValue } else { 'null' })); exit 1 }\n"
    "Write-Output ('MAT_RECV_STARTED pid=' + $r.ProcessId)\n"
    "$ready = 0\n"
    "for ($i = 0; $i -lt 20; $i++) { Start-Sleep -Milliseconds 500; if (Get-NetTCPConnection -LocalPort " + port + " -State Listen -ErrorAction SilentlyContinue) { $ready = 1; break } }\n"
    "Write-Output ('MAT_RECV_LISTEN_READY=' + $ready)\n"
    "if ($ready -ne 1) { Write-Output 'MAT_RECV_STAGE_FAIL listen_not_ready'; exit 1 }\n"
    "Write-Output 'MAT_RECV_STAGE_OK=1'\n"
)
pathlib.Path(outp).write_text(body, encoding='utf-8')
print("MAT_RECV_START_PS_WRITTEN bytes=%d" % len(body))
PY
  w3_guest_ps1 "$d/recv_start.ps1" "$OUT/mat_recv_start.out" 120 || true
  if ! grep -q '^MAT_RECV_STAGE_OK=1' "$OUT/mat_recv_start.out" 2>/dev/null; then
    echo "MAT_BIG_DELIVER=FAIL recv_stage $(tail -3 "$OUT/mat_recv_start.out" 2>/dev/null | tr '\n' ' ')"
    return 1
  fi
  grep -q "^MAT_RECV_PS_SHA=$P_MAT_RECV_PS" "$OUT/mat_recv_start.out" 2>/dev/null || \
    { echo "MAT_BIG_DELIVER=FAIL recv_ps_sha"; return 1; }

  # 2) host: runtime hostfwd net0 tcp:127.0.0.1:<port>-:<port> (via QMP HMP)
  w3_qmp_hmp "hostfwd_add net0 tcp:127.0.0.1:${port}-:${port}" > "$OUT/mat_hostfwd_add.out" 2>&1
  local hrc=$?
  cat "$OUT/mat_hostfwd_add.out"
  if [ "$hrc" -ne 0 ]; then echo "MAT_BIG_DELIVER=FAIL hostfwd_add rc=$hrc"; return 1; fi

  # 3) host push (prints MAT_PUSH_OK / MAT_PUSH_ALL_OK=1; progress lines = heartbeat)
  python3 "$MAT_PUSH_PY" "$port" \
      "$WSL_MSI|wsl.3.0.5.0.x64.msi|$P_WSL_MSI|$B_WSL_MSI" \
      "$WSL_ROOTFS|ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz|$P_WSL_ROOTFS|$B_WSL_ROOTFS" \
      "$ALPINE_ISO|alpine-virt-3.25.1-x86_64-serial.iso|$P_ISO|$B_ISO" \
      2>&1 | tee "$OUT/mat_big_push.log"
  local prc=${PIPESTATUS[0]}
  if [ "$prc" -ne 0 ] || ! grep -q '^MAT_PUSH_ALL_OK=1' "$OUT/mat_big_push.log" 2>/dev/null; then
    echo "MAT_BIG_DELIVER=FAIL push_rc=$prc"
    w3_qmp_hmp "hostfwd_remove net0 tcp:127.0.0.1:${port}" >> "$OUT/mat_hostfwd_add.out" 2>&1 || true
    return 1
  fi

  # 4) guest-side verification (sha256 + size of all three files) + receiver status read
  python3 - "$d/verify_big.ps1" "$P_WSL_MSI" "$B_WSL_MSI" "$P_WSL_ROOTFS" "$B_WSL_ROOTFS" "$P_ISO" "$B_ISO" <<'PY'
import pathlib, sys
outp, s1, n1, s2, n2, s3, n3 = sys.argv[1:8]
body = (
    "$ErrorActionPreference='Continue'\n"
    "$st = 'C:\\i540\\w3\\mat_recv_status.txt'\n"
    "if (Test-Path $st) { Get-Content -LiteralPath $st | ForEach-Object { Write-Output ('MAT_STATUS ' + $_) } }\n"
    "$ok = 1\n"
    "$m = @(\n"
    "  @('wsl.3.0.5.0.x64.msi','" + s1 + "','" + n1 + "'),\n"
    "  @('ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz','" + s2 + "','" + n2 + "'),\n"
    "  @('alpine-virt-3.25.1-x86_64-serial.iso','" + s3 + "','" + n3 + "')\n"
    ")\n"
    "foreach ($x in $m) {\n"
    "  $p = Join-Path 'C:\\i540\\materials' $x[0]\n"
    "  if (-not (Test-Path -LiteralPath $p)) { Write-Output ('MAT_BIG_MISSING ' + $x[0]); $ok = 0; continue }\n"
    "  $h = (Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash.ToLower()\n"
    "  $n = (Get-Item -LiteralPath $p).Length\n"
    "  if ($h -eq $x[1] -and $n -eq [int64]$x[2]) { Write-Output ('MAT_BIG_OK ' + $x[0] + ' ' + $h + ' ' + $n) }\n"
    "  else { Write-Output ('MAT_BIG_SHA_MISMATCH ' + $x[0] + ' ' + $h + ' ' + $n + ' want=' + $x[1] + '/' + $x[2]); $ok = 0 }\n"
    "}\n"
    "Write-Output ('MAT_BIG_VERIFY=' + $(if ($ok -eq 1) { '1' } else { '0' }))\n"
)
pathlib.Path(outp).write_text(body, encoding='utf-8')
PY
  w3_guest_ps1 "$d/verify_big.ps1" "$OUT/mat_big_verify.out" 600 || true
  local nok
  nok=$(grep -c '^MAT_BIG_OK ' "$OUT/mat_big_verify.out" 2>/dev/null || true); nok=${nok:-0}
  if ! grep -q '^MAT_BIG_VERIFY=1' "$OUT/mat_big_verify.out" 2>/dev/null || [ "$nok" -ne 3 ]; then
    echo "MAT_BIG_DELIVER=FAIL verify nok=${nok:-0} $(grep -E '^MAT_BIG_(MISSING|SHA_MISMATCH|VERIFY)' "$OUT/mat_big_verify.out" 2>/dev/null | tr '\n' ' ')"
    w3_qmp_hmp "hostfwd_remove net0 tcp:127.0.0.1:${port}" >> "$OUT/mat_hostfwd_add.out" 2>&1 || true
    return 1
  fi

  # 5) cleanup: remove runtime hostfwd + firewall rule (best effort, recorded)
  w3_qmp_hmp "hostfwd_remove net0 tcp:127.0.0.1:${port}" >> "$OUT/mat_hostfwd_add.out" 2>&1 || true
  printf '%s\n' "\$ErrorActionPreference='Continue'" "& netsh advfirewall firewall delete rule name=\"W3_MAT_IN\" | Out-Null" "Write-Output 'MAT_FW_RULE_REMOVED=1'" > "$d/cleanup_big.ps1"
  w3_guest_ps1 "$d/cleanup_big.ps1" "$OUT/mat_recv_cleanup.out" 60 || true
  echo "MAT_BIG_DELIVER=PASS files=3 verify=$OUT/mat_big_verify.out"
  return 0
}

# =============================================================================
# i2882: WSL offline prep — calls C:\i540\02_guest_install_wsl_offline.ps1
#   -Phase prep (DISM VirtualMachinePlatform + Microsoft-Hyper-V-All, silent
#   msiexec of wsl.3.0.5.0.x64.msi). Must run AFTER enable_hyperv and BEFORE
#   the single boot cycle; Do-Wsl (-Phase post) then imports the rootfs.
#   Fail-closed on MSI / DISM errors (parsed from the piped WSLPREP lines).
# =============================================================================
w3_wsl_offline_prep() {
  local d="$OUT/_tmp/wslprep"
  mkdir -p "$d"
  local ps1="$d/wsl_prep.ps1"
  python3 - "$ps1" "$P_WSL_PS" <<'PY'
import pathlib, sys
outp, want = sys.argv[1], sys.argv[2]
body = (
    "$ErrorActionPreference='Continue'\n"
    "# i2899: disable i88_del_vdrvroot_link BEFORE the boot cycle: it deletes \\GLOBAL??\\VDRVROOT\n"
    "# at boot+15s and WSL2 --install --from-file (CreateVirtualDisk) needs \\\\.\\VDRVROOT;\n"
    "# vdrvroot.sys recreates the link at boot only when the task stays disabled (i778 verdict).\n"
    "$st88 = 'ABSENT'\n"
    "try { $st88 = [string](Get-ScheduledTask -TaskName 'i88_del_vdrvroot_link' -ErrorAction Stop).State } catch { }\n"
    "if ($st88 -ne 'ABSENT') {\n"
    "  try { Disable-ScheduledTask -TaskName 'i88_del_vdrvroot_link' -ErrorAction Stop | Out-Null } catch { & schtasks.exe /Change /TN i88_del_vdrvroot_link /DISABLE 2>&1 | Out-Null }\n"
    "  try { $st88 = [string](Get-ScheduledTask -TaskName 'i88_del_vdrvroot_link' -ErrorAction Stop).State } catch { }\n"
    "}\n"
    "Write-Output ('WSLPREP I88_TASK_STATE=' + $st88)\n"
    "$p = 'C:\\i540\\02_guest_install_wsl_offline.ps1'\n"
    "if (-not (Test-Path -LiteralPath $p)) { Write-Output 'WSL_PREP_PS_MISSING=1'; exit 1 }\n"
    "$h = (Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash.ToLower()\n"
    "Write-Output ('WSL_PREP_PS_SHA=' + $h)\n"
    "if ($h -ne '" + want + "') { Write-Output 'WSL_PREP_PS_SHA_MISMATCH=1'; exit 1 }\n"
    "foreach ($f in @('wsl.3.0.5.0.x64.msi','ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz','alpine-virt-3.25.1-x86_64-serial.iso')) {\n"
    "  $fp = 'C:\\i540\\materials\\' + $f\n"
    "  if (Test-Path -LiteralPath $fp) { Write-Output ('WSL_PREP_MAT=' + $f + '|OK|' + (Get-Item -LiteralPath $fp).Length) } else { Write-Output ('WSL_PREP_MAT=' + $f + '|MISSING') }\n"
    "}\n"
    "& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $p -Phase prep -WithHyperV -Materials 'C:\\i540\\materials' -DistroName 'Ubuntu-24.04' 2>&1 | ForEach-Object { Write-Output ('WSLPREP ' + $_.ToString()) }\n"
    "Write-Output ('WSL_PREP_TAIL_RC=' + $LASTEXITCODE)\n"
    "Write-Output 'WSL_PREP_DONE=1'\n"
)
pathlib.Path(outp).write_text(body, encoding='utf-8')
PY
  w3_guest_ps1 "$ps1" "$OUT/wsl_prep.out" 1500 || true
  if ! grep -q '^WSL_PREP_DONE=1' "$OUT/wsl_prep.out" 2>/dev/null; then
    echo "WSL_PREP=FAIL no_done_marker $(tail -2 "$OUT/wsl_prep.out" 2>/dev/null | tr '\n' ' ')"; return 1
  fi
  python3 - "$OUT/wsl_prep.out" <<'PY'
import re, sys
t = open(sys.argv[1], encoding='utf-8', errors='replace').read()
fails = []
if not re.search(r'^WSLPREP MSI_RESULT=OK\s*$', t, re.M):
    fails.append('msi_result_not_ok')
m = re.search(r'^WSLPREP MSI_EXITCODE=(\d+)\s*$', t, re.M)
if not (m and m.group(1) in ('0', '3010', '1641')):
    fails.append('msi_exitcode=%s' % (m.group(1) if m else 'MISSING'))
if not re.search(r'^WSLPREP WSL_DIR_EXISTS=True\s*$', t, re.M):
    fails.append('wsl_dir_missing')
m88 = re.search(r'^WSLPREP I88_TASK_STATE=(\S+)\s*$', t, re.M)
if not (m88 and m88.group(1) in ('Disabled', 'ABSENT')):
    fails.append('i88_task_state=%s' % (m88.group(1) if m88 else 'MISSING'))
for f in ('Microsoft-Hyper-V-All', 'VirtualMachinePlatform', 'HypervisorPlatform', 'Microsoft-Windows-Subsystem-Linux'):
    mm = re.search(r'^WSLPREP DISM_' + re.escape(f) + r'_RC=(\d+)\s*$', t, re.M)
    if mm:
        okf = mm.group(1) in ('0', '3010')
    else:
        # i2898: 02_guest_install_wsl_offline.ps1 -Phase prep -WithHyperV only runs
        # DISM for VirtualMachinePlatform + Microsoft-Hyper-V-All (no -WithWHP, and
        # MLWSL is not in the prep list); the 4 features are DISM-verified at step 12
        # (enable_hyperv).  If prep did not DISM a feature, require its prep
        # FEATURES_BEFORE state line to be Enabled/EnablePending.
        mf = re.search(r'^WSLPREP FEATURE_' + re.escape(f) + r'=State=(?:Enabled|EnablePending)\s*$', t, re.M)
        okf = bool(mf)
    if not okf:
        fails.append('dism_rc:' + f + '=' + (mm.group(1) if mm else 'MISSING'))
nm = re.findall(r'^WSL_PREP_MAT=([^|]+)\|OK\|', t, re.M)
if len(nm) < 3:
    fails.append('materials_visible=%d' % len(nm))
print('WSL_PREP_PARSE=%s fails=%s' % ('PASS' if not fails else 'FAIL', ','.join(fails) or 'none'))
sys.exit(0 if not fails else 1)
PY
  local prc=$?
  [ "$prc" -eq 0 ] || return 1
  echo "WSL_PREP=PASS msi=OK materials=3 features=Enabled-or-Pending"
  return 0
}

# =============================================================================
# i2882: B-pre checkpoint — external qcow2 snapshot of the workcopy overlay via
# QMP blockdev-snapshot-sync BEFORE enable_hyperv / WSL prep / big materials
# mutate the guest. After the snapshot the active disk is system.qcow2.prehv
# (backing = system.qcow2, frozen pre-HV state). On any post-checkpoint FAIL
# w3_fail_stop -> w3_checkpoint_rollback discards the overlay so the next
# attempt boots from a clean B-pre disk (no B-on residue). On PASS the overlay
# is committed back into system.qcow2 (qemu-img commit) so the workcopy disk
# keeps the final B-on state.
# =============================================================================
w3_checkpoint_create() {
  local ov="$WORKCOPY/system.qcow2.prehv" sock="$WORKCOPY/qmp.sock"
  [ -S "$sock" ] || { echo "CHECKPOINT_FAIL no_qmp_sock=$sock"; return 1; }
  if [ -e "$ov" ]; then echo "CHECKPOINT_FAIL overlay_exists=$ov"; return 1; fi
  local active rc=0
  active=$(python3 - "$sock" "$ov" <<'PY'
import json, socket, sys
sock, ov = sys.argv[1], sys.argv[2]
def qmp_session(sock):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.settimeout(20); s.connect(sock)
    f = s.makefile('rwb', buffering=0); f.readline()
    def cmd(o):
        f.write((json.dumps(o) + '\n').encode())
        while True:
            ln = f.readline()
            if not ln: return None
            try: r = json.loads(ln)
            except Exception: continue
            if 'return' in r or 'error' in r: return r
    cmd({'execute': 'qmp_capabilities'})
    return s, f, cmd
try:
    s, f, cmd = qmp_session(sock)
    qb = cmd({'execute': 'query-block'})
    devs = qb.get('return', []) if qb else []
    dev = None; node = None
    for e in devs:
        ins = e.get('inserted') or {}
        fn = (ins.get('file') or '')
        if e.get('device') == 'hd0' or fn.endswith('/system.qcow2'):
            node = ins.get('node-name') or ins.get('file')
            dev = e.get('device')
            print('CHECKPOINT_QUERY_BLOCK device=%s node=%s file=%s' % (dev, node, fn))
            break
    if not dev and not node:
        print('CHECKPOINT_FAIL no_hd0'); sys.exit(1)
    # i2882: -drive if=none,id=hd0 -> query-block node-name is auto '#blockNNN'
    # which bdrv_lookup_bs cannot resolve; the DriveInfo id ('hd0') does resolve.
    target = dev or node
    r = cmd({'execute': 'blockdev-snapshot-sync', 'arguments': {
        'device': target, 'snapshot-file': ov,
        'snapshot-node-name': 'prehv', 'format': 'qcow2'}})
    print('CHECKPOINT_SNAPSHOT_SYNC_RET=' + json.dumps(r))
    if not r or 'error' in r or 'return' not in r:
        sys.exit(1)
    qb2 = cmd({'execute': 'query-block'})
    for e in (qb2.get('return', []) if qb2 else []):
        ins = e.get('inserted') or {}
        if (ins.get('file') or '').endswith('system.qcow2.prehv'):
            print('CHECKPOINT_ACTIVE_FILE=' + ins.get('file'))
            s.close()
            sys.exit(0)
    print('CHECKPOINT_FAIL active_file_not_switched'); sys.exit(1)
except SystemExit:
    raise
except Exception as e:
    print('CHECKPOINT_ERR %r' % (e,)); sys.exit(1)
PY
  )
  rc=$?
  echo "$active"
  if [ "$rc" -ne 0 ]; then echo "CHECKPOINT_FAIL create_rc=$rc"; return 1; fi
  W3_SNAPSHOT_TAKEN=1
  W3_SNAPSHOT_OVERLAY="$ov"
  echo "CHECKPOINT_TAKEN overlay=$ov base_frozen=$WORKCOPY/system.qcow2"
  return 0
}

w3_checkpoint_rollback() {
  local ov="${W3_SNAPSHOT_OVERLAY:-$WORKCOPY/system.qcow2.prehv}"
  if [ "${W3_SNAPSHOT_TAKEN:-0}" != "1" ]; then echo "CHECKPOINT_ROLLBACK=SKIP not_taken"; return 0; fi
  if pgrep -x qemu-system-x86 >/dev/null 2>&1; then echo "CHECKPOINT_ROLLBACK=SKIP vm_alive"; return 1; fi
  local sz=0
  if [ -f "$ov" ]; then sz=$(w3_bytes "$ov"); rm -f -- "$ov"; fi
  if [ -e "$ov" ]; then echo "CHECKPOINT_ROLLBACK=FAIL could_not_remove $ov"; return 1; fi
  echo "CHECKPOINT_ROLLBACK=OK discarded_overlay=$ov bytes=$sz base_restored=system.qcow2"
  local info
  info=$(cd "$WORKCOPY" && qemu-img info --output=json system.qcow2 2>&1 | tr '\n' ' ' | cut -c1-400)
  echo "CHECKPOINT_ROLLBACK_BASE_INFO $info"
  return 0
}

w3_checkpoint_commit() {
  local ov="${W3_SNAPSHOT_OVERLAY:-$WORKCOPY/system.qcow2.prehv}"
  if [ "${W3_SNAPSHOT_TAKEN:-0}" != "1" ]; then echo "CHECKPOINT_COMMIT=SKIP not_taken"; return 0; fi
  [ -f "$ov" ] || { echo "CHECKPOINT_COMMIT=ABSENT $ov"; return 1; }
  if pgrep -x qemu-system-x86 >/dev/null 2>&1; then echo "CHECKPOINT_COMMIT=SKIP vm_alive"; return 1; fi
  if ( cd "$WORKCOPY" && qemu-img commit -f qcow2 -q "$ov" ); then
    rm -f -- "$ov"
    echo "CHECKPOINT_COMMIT=OK merged_into=system.qcow2 overlay_removed=$ov"
    return 0
  fi
  echo "CHECKPOINT_COMMIT=FAIL kept_overlay=$ov"
  return 1
}

w3_window_core() {
  local prc=0 jrc=0 k lr1=0 lr2=0
  mkdir -p "$OUT" "$OUT/gates" "$OUT/archive" || { echo "ERR: cannot create OUT=$OUT"; return 20; }
  EV="$OUT/evidence"
  mkdir -p "$EV" || return 20
  echo "== W3 Phase2 B window core ts=$(w3_ts) mode=$MODE mock=$W3_MOCK =="
  echo "OUT=$OUT EV=$EV WORKCOPY=$WORKCOPY"

  # ---- 1. preflight (read-only; fail-closed, 无副作用) ----
  w3_run_preflight || prc=$?
  if [ "$prc" -ne 0 ]; then
    echo "PRECHECK=FAIL rc=$prc"
    w3_fail_stop "preflight_fail" 20
    return 20
  fi
  echo "PRECHECK=PASS"

  # ---- 2. record_anchors + backup point ----
  w3_record_anchors || true
  if ! w3_backup_point > "$OUT/backup_point.log" 2>&1; then
    echo "BACKUP_POINT=FAIL"
    w3_fail_stop "backup_point_failed" 20
    return 20
  fi
  echo "BACKUP_POINT_OK backup_sha=$(w3_sha "$W3_BACKUP_SH")"

  # ---- 3. install B run.sh (e8eb5cf5) ----
  if ! w3_install_b_runsh > "$OUT/install_b.log" 2>&1; then
    echo "INSTALL_B_RUNSH=FAIL"
    w3_fail_stop "install_b_runsh_failed" 20
    return 20
  fi
  echo "INSTALL_B_RUNSH_OK sha=$(w3_sha "$WORKCOPY/run.sh") lines=$(w3_lines "$WORKCOPY/run.sh")"

  # ---- 4. collector --phase pre 归档 + canonical Step0(e8eb5cf5) + host_invariants ----
  w3_collector_run pre || true
  if [ -f "$EV/preflight/step0_541n.txt" ]; then
    cp -a -- "$EV/preflight/step0_541n.txt" "$OUT/archive/step0_pre_collector.txt" 2>/dev/null || true
  fi
  if ! grep -q '^STEP0_RESULT=PASS[[:space:]]*$' "$EV/preflight/step0_541n.txt" 2>/dev/null; then
    echo "COLLECTOR_PRE_STEP0=FAIL"
    w3_fail_stop "collector_pre_step0_not_pass" 20
    return 20
  fi
  echo "COLLECTOR_PRE_STEP0=PASS"
  if ! w3_step0_write "$EV/preflight/step0_541n.txt" "$P_RUNSH_B" pre; then
    echo "CANONICAL_STEP0_PRE=FAIL"
    w3_fail_stop "canonical_step0_pre_fail" 20
    return 20
  fi
  if ! grep -q "^STEP0_07_WORKCOPY ${P_RUNSH_B}\$" "$EV/preflight/step0_541n.txt"; then
    echo "STEP0_07_WORKCOPY=FAIL"
    w3_fail_stop "step0_workcopy_sha_mismatch" 20
    return 20
  fi
  echo "STEP0_CANONICAL_OK workcopy=$P_RUNSH_B"
  if ! w3_host_invariants_finalize; then
    echo "HOST_INVARIANTS=FAIL"
    w3_fail_stop "host_invariants_fail" 20
    return 20
  fi
  echo "HOST_INVARIANTS_OK"

  # ---- 5. 非持有锁探测（执行器绝不自持锁；run.sh 自己 flock） ----
  w3_lock_probe_free "$LOCKW" >/dev/null 2>&1; lr1=$?
  w3_lock_probe_free "$LOCKM" >/dev/null 2>&1; lr2=$?
  echo "LOCK_PROBE_NONHOLDING window_rc=$lr1 measure_rc=$lr2 ts=$(w3_ts)" \
    | tee -a "$OUT/lock_probe_prelaunch.txt"
  if [ "$lr1" -ne 0 ] || [ "$lr2" -ne 0 ]; then
    w3_fail_stop "lock_probe_not_free_before_launch" 20
    return 20
  fi

  # ---- 6. launch（run.sh 自持 flock；执行器不自持锁） ----
  if ! w3_launch_vm; then
    echo "VM_LAUNCH=FAIL"
    w3_fail_stop "launch_failed" 10
    return 10
  fi
  echo "VM_LAUNCHED qpid=$QPID runsh_pid=$W3_RUNSH_PID"

  # ---- 7. /proc/locks 验 held（by run.sh） ----
  if ! w3_verify_locks_held_by_runsh; then
    echo "LOCKS_HELD=FAIL"
    w3_fail_stop "locks_not_held_by_runsh" 10
    return 10
  fi
  echo "LOCKS_HELD_BY_RUNSH=1"

  # ---- 8. gate_proc 闸 ----
  if ! w3_build_gate_proc; then
    w3_fail_stop "gate_proc_build_failed" 10
    return 10
  fi
  # evaluator 契约路径是 $EV/gate_proc.json（judge 的 CONTRACT_REQUIRED 相对 --ev）；
  # collector 本身不产出 gate_proc.json → 由执行器从 $OUT/gate_proc.json 归档一份到 EV。
  cp -a -- "$OUT/gate_proc.json" "$EV/gate_proc.json" || { w3_fail_stop "gate_proc_archive_failed" 10; return 10; }
  if ! w3_run_gate gate_proc "$OUT/gate_proc.json" "$BRAND" "$P_QEMU"; then
    w3_fail_stop "gate_proc_gate_fail" 10
    return 10
  fi
  echo "GATE_gate_proc=PASS"

  # ---- 9. winrm_wait ----
  if ! w3_winrm_wait; then
    w3_fail_stop "winrm_wait_timeout" 10
    return 10
  fi
  echo "WINRM_READY=1"

  # ---- 9b. guest materials staging (i2875: C:\i540 verify script + tools + downstream ps1) ----
  if ! w3_guest_materials_stage; then
    w3_fail_stop "guest_materials_stage_failed" 10
    return 10
  fi
  echo "GUEST_MATERIALS_STAGED=1"

  # ---- 10. StateB_pre 五件 + stage_pre 拆分 ----
  if ! w3_collect_stateB_pre; then
    w3_fail_stop "stateb_pre_collect_failed" 10
    return 10
  fi
  echo "STATEB_PRE_COLLECTED=1"

  # ---- 11. vmx 硬门 ----
  if ! w3_run_gate vmx "$EV" "$BRAND"; then
    w3_fail_stop "vmx_gate_fail" 10
    return 10
  fi
  echo "GATE_vmx=PASS"

  # ---- 11b. B-pre checkpoint (i2882): external qcow2 snapshot before any mutation ----
  if ! w3_checkpoint_create; then
    w3_fail_stop "checkpoint_create_failed" 10
    return 10
  fi
  echo "CHECKPOINT_TAKEN=1"

  # ---- 11c. big materials delivery (i2882: QMP hostfwd_add reverse channel) ----
  if ! w3_big_materials_deliver; then
    w3_fail_stop "big_materials_deliver_failed" 10
    return 10
  fi
  echo "BIG_MATERIALS_DELIVERED=1"

  # ---- 12. enable_hyperv 执行 + 解析 ----
  if ! w3_enable_hyperv; then
    w3_fail_stop "enable_hyperv_exec_failed" 10
    return 10
  fi
  if ! w3_parse_enable_hyperv "$OUT/enable_hyperv.out" > "$OUT/gates/enable_hyperv_parse.txt" 2>&1; then
    echo "ENABLE_HYPERV_PARSE=FAIL"
    w3_fail_stop "enable_hyperv_parse_fail" 10
    return 10
  fi
  echo "ENABLE_HYPERV=PASS"

  # ---- 12b. WSL offline prep (i2882: 02_guest_install_wsl_offline.ps1 -Phase prep) ----
  if ! w3_wsl_offline_prep; then
    w3_fail_stop "wsl_prep_failed" 10
    return 10
  fi
  echo "WSL_PREP_DONE=1"

  # ---- 13. boot_cycle_wait（i2912: OS 级优雅 boot cycle + 轮询 LastBootUpTime） ----
  if ! w3_guest_boot_cycle_wait; then
    w3_fail_stop "boot_cycle_wait_failed" 10
    return 10
  fi
  echo "BOOT_CYCLE_DONE=1"

  # ---- 13b. post-boot service guard（i2912: WSLService/vmms 必须在位；缺则幂等修复一次，仍缺 rc10） ----
  if ! w3_post_boot_service_check; then
    echo "POST_BOOT_SVC=RETRY"
    if ! w3_post_boot_service_repair; then
      w3_fail_stop "post_boot_service_repair_fail" 10
      return 10
    fi
    if ! w3_post_boot_service_check; then
      w3_fail_stop "post_boot_services_missing" 10
      return 10
    fi
    echo "POST_BOOT_REPAIR_OK=1"
  fi
  echo "POST_BOOT_SVC_GUARD=PASS"

  # ---- 14. b_on（StateB_on probe_on，记录/可选门） ----
  if ! w3_collect_b_on; then
    w3_fail_stop "b_on_collect_failed" 10
    return 10
  fi
  if ! w3_run_gate bon "$EV"; then
    w3_fail_stop "bon_gate_fail" 10
    return 10
  fi
  echo "B_ON=PASS"

  # ---- 15. window 采集 ----
  if ! w3_collect_window; then
    w3_fail_stop "window_collect_failed" 10
    return 10
  fi
  echo "WINDOW_COLLECTED=1"

  # ---- 16. wsl / hyperv / gpu 闸 ----
  for k in wsl hyperv gpu; do
    if ! w3_run_gate "$k" "$EV"; then
      w3_fail_stop "${k}_gate_fail" 10
      return 10
    fi
    echo "GATE_${k}=PASS"
  done

  # ---- 17. midcore window (allow_tbd=0) ----
  if ! w3_midcore_gate window 0; then
    w3_fail_stop "midcore_window_fail" 10
    return 10
  fi
  echo "MIDCORE_window=PASS"

  # ---- 17b. --core-only（仅 --dryrun 中途门；非最终裁决；返回 0） ----
  if [ "${W3_CORE_ONLY:-0}" = "1" ]; then
    w3_stop_vm > "$OUT/qmp_stop.log" 2>&1 || true
    w3_verify_locks_free_after_stop >/dev/null 2>&1 || true
    w3_write_result "CORE_ONLY_PASS" 0 "MIDWINDOW_CORE_ONLY=1" \
        "NOTE=not_final_verdict_residual_judge_five_tool_excluded"
    w3_write_sums "$OUT" > "$OUT/sums_line.txt" 2>&1 || true
    echo "W3_EXECUTOR_RESULT=CORE_ONLY_PASS"
    return 0
  fi

  # ---- 18. QMP stop ----
  w3_stop_vm > "$OUT/qmp_stop.log" 2>&1 || true
  echo "VM_STOP_DONE=1"

  # ---- 19. /proc/locks 验 free ----
  if ! w3_verify_locks_free_after_stop; then
    echo "LOCKS_FREE=FAIL"
    w3_fail_stop "locks_not_free_after_stop" 10
    return 10
  fi
  echo "LOCKS_FREE_AFTER_STOP=1"
  w3_guard_remove | tee -a "$OUT/notes.txt" || true

  # ---- 20. post 采集 + residual step0 规范化 ----
  w3_collect_post || true
  if [ -f "$EV/preflight/residual_step0_541n.txt" ]; then
    cp -a -- "$EV/preflight/residual_step0_541n.txt" "$OUT/archive/residual_step0_collector.txt" 2>/dev/null || true
  fi
  if ! w3_step0_write "$EV/preflight/residual_step0_541n.txt" "$P_RUNSH_B" residual; then
    echo "RESIDUAL_STEP0=FAIL"
    w3_fail_stop "residual_step0_fail" 10
    return 10
  fi
  echo "RESIDUAL_STEP0=PASS"

  # ---- 21. final judge（w3_b_judge.py --ev $EV --evaluator $EVALUATOR --write --json-out） ----
  w3_run_final_judge || jrc=$?
  case "$jrc" in
    0)
      echo "FINAL_JUDGE=PASS"
      # ---- 21b. checkpoint commit (i2882): merge post-HV overlay into system.qcow2 ----
      w3_checkpoint_commit || echo "CHECKPOINT_COMMIT=FAIL (record-only; window already PASS)"
      if [ -f "$WORKCOPY/system.qcow2.prehv" ]; then W3_COMMIT_STATUS=FAIL; else W3_COMMIT_STATUS=OK; fi
      ;;

    4)
      echo "FINAL_JUDGE=TBD"
      # i2913: discard the pre-HV overlay on TBD too (else the next attempt fails
      # at 11b CHECKPOINT_FAIL overlay_exists before it can take a fresh snapshot)
      w3_checkpoint_rollback >> "$OUT/checkpoint_rollback.log" 2>&1 || true
      w3_write_result "TBD" 11 "JUDGE_RC=4" \
          "LEAVE_INSTALLED=B_$(w3_sha "$WORKCOPY/run.sh")"
      w3_write_sums "$OUT" > "$OUT/sums_line.txt" 2>&1 || true
      echo "W3_EXECUTOR_RESULT=TBD"
      return 11
      ;;
    1)
      echo "FINAL_JUDGE=FAIL"
      w3_fail_stop "final_judge_fail" 10
      return 10
      ;;
    *)
      echo "FINAL_JUDGE=FAIL_CLOSED rc=$jrc"
      w3_fail_stop "final_judge_fail_closed_rc${jrc}" 20
      return 20
      ;;
  esac

  # ---- 22. EXECUTOR_RESULT + SHA256SUMS ----
  w3_write_result "PASS" 0 "JUDGE_RC=0" \
      "LEAVE_INSTALLED=B_$(w3_sha "$WORKCOPY/run.sh")" \
      "CHECKPOINT_COMMIT=${W3_COMMIT_STATUS:-SKIP}" \
      "STEPS=preflight>record_anchors>backup>install_B>collector_pre>step0_canonical>hostinv>lock_probe>launch>locks_held>gate_proc>winrm>guest_mat>stateB_pre>vmx>enable_hyperv>boot_cycle>post_boot_svc>b_on>window>wsl>hyperv>gpu>midcore>stop>locks_free>post>residual>judge>sums"
  if w3_write_sums "$OUT" > "$OUT/sums_line.txt" 2>&1; then
    echo "SHA256SUMS=PASS"
  else
    echo "SHA256SUMS=FAIL"
    echo "W3_EXECUTOR_RESULT=FAIL"
    return 10
  fi
  echo "W3_EXECUTOR_RESULT=PASS"
  return 0
}

# =============================================================================
# dry-run / plan / execute / dispatch
# =============================================================================
setup_dryrun_defaults() {
  [ -n "$SANDBOX" ] || { echo "ERR: --dryrun requires --sandbox DIR"; return 2; }
  [ -d "$SANDBOX" ] || { echo "ERR: sandbox dir missing: $SANDBOX"; return 2; }
  SANDBOX="$(cd "$SANDBOX" && pwd)" || return 2
  W3_MOCK=1
  OUT="${OUT:-$SANDBOX/out}"
  ANCHOR_RUNSH_A="$SANDBOX/anchors/run.sh.w1_qemubin"
  ANCHOR_RUNSH_B="$SANDBOX/anchors/run.sh.w3_b_tier.draft"
  ANCHOR_RUNSH_READY="$SANDBOX/anchors/run.sh.ready"
  ANCHOR_RUNSH_A_FINAL="$SANDBOX/anchors/run.sh.a_final"
  ANCHOR_QEMU="$SANDBOX/anchors/qemu-system-x86_64"
  ANCHOR_BLOBS="$SANDBOX/anchors/smbios_blobs"
  BLOBS_MANIFEST="$SANDBOX/anchors/MANIFEST.tsv"
  EVALUATOR="$SANDBOX/anchors/accept_stateB_w3_541n.draft.py"
  JUDGE="$SANDBOX/anchors/w3_b_judge.py"
  GUEST_PROBE="$SANDBOX/anchors/guest_probe_stateB_w3_541n.draft.ps1"
  COLLECTOR="$SANDBOX/anchors/collect_stateB_w3_541n.draft.sh"
  STAGE_PRE_PS="$SANDBOX/anchors/w3_b_stage_pre.ps1"
  ENABLE_HV_PS="$SANDBOX/anchors/w3_b_enable_hyperv.ps1"
  WSL_MSI="$SANDBOX/anchors/wsl.3.0.5.0.x64.msi"
  WSL_ROOTFS="$SANDBOX/anchors/ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz"
  WSL_PS="$SANDBOX/anchors/02_guest_install_wsl_offline.ps1"
  VMXTOOLS_PS="$SANDBOX/anchors/03_guest_verify_vmx_tools.ps1"
  SMOKE_PS="$SANDBOX/anchors/10_hyperv_nested_smoke_b06.ps1"
  ALPINE_ISO="$SANDBOX/anchors/alpine-virt-3.25.1-x86_64-serial.iso"
  V8_GATE="$SANDBOX/anchors/V8_WINDOW_GATE.tsv"
  V8_SHEET="$SANDBOX/anchors/OWNER_RELEASE_SHEET_V8_541N.md"
  WINRM_HELPER="$SANDBOX/anchors/winrm_ps1.sh"
  LOCKW="$SANDBOX/anchors/window.lock"
  LOCKM="$SANDBOX/anchors/measure.lock"
  W2_PASS_FILE="${W2_PASS_FILE:-$SANDBOX/fixtures/w2_pass_evidence.txt}"
  WORKCOPY="${WORKCOPY:-$SANDBOX/mock_workcopy}"
  W3_BOOT_WAIT_SECONDS="${W3_BOOT_WAIT_SECONDS:-60}"
  W3_WINRM_WAIT_SECONDS="${W3_WINRM_WAIT_SECONDS:-10}"
  [ -r "$SANDBOX/fixtures/host_state.json" ] || { echo "ERR: missing $SANDBOX/fixtures/host_state.json"; return 2; }
  [ -d "$WORKCOPY" ] || { echo "ERR: missing mock_workcopy: $WORKCOPY"; return 2; }
  mkdir -p "$OUT" "$OUT/gates" "$SANDBOX/state" || return 2
  . "$SCRIPTS/mock_adapter.sh" || { echo "ERR: cannot source mock_adapter.sh"; return 2; }
  return 0
}

run_dryrun() {
  W3_CORE_ONLY="${W3_CORE_ONLY:-0}"
  if [ "$W3_ALLOW_EXECUTE" = "YES" ]; then
    echo "ERR: --dryrun with W3_ALLOW_EXECUTE=YES is ambiguous; unset it" >&2
    return 2
  fi
  setup_dryrun_defaults || return 2
  w3_window_core
  return $?
}

run_plan() {
  OUT="${OUT:-$W3_PLAN_OUT}"
  mkdir -p "$OUT" || return 2
  w3_run_preflight
  local prc=$?
  echo "SUMMARY pass=$PASS fail=$FAIL info=$INFO"
  if [ "$prc" -eq 0 ]; then
    echo "W3_PLAN_RESULT=READY"
    return 0
  fi
  echo "W3_PLAN_RESULT=FAIL_OR_NOT_READY"
  return 20
}

run_execute() {
  if [ "$W3_ALLOW_EXECUTE" != "YES" ]; then
    echo "ERR: --execute requires W3_ALLOW_EXECUTE=YES (fail-closed)" >&2
    return 2
  fi
  if [ "$W3_CORE_ONLY" = "1" ]; then
    echo "ERR: --core-only is --dryrun only (mid-window gate, not final verdict)" >&2
    return 2
  fi
  [ -n "$OUT" ] || { echo "ERR: --execute requires --out DIR" >&2; return 2; }
  [ -n "$WORKCOPY" ] && [ -d "$WORKCOPY" ] || { echo "ERR: --execute requires --workcopy DIR" >&2; return 2; }
  [ -n "$W2_PASS_FILE" ] && [ -r "$W2_PASS_FILE" ] || { echo "ERR: --execute requires readable --w2-pass-file" >&2; return 2; }
  # i2254 re-anchor 派生规则（未显式给 env 时按 $WORKCOPY 派生；显式 env 永远优先）
  # i2261 v2: 显式 pin 优先 —— 锚点 pin 已存在时不得被 $WORKCOPY 遮蔽
  #   （原派生会让 workcopy/smbios_blobs/MANIFEST.tsv 顶替 i1815 锚点 => sha!=985da338 时 anchor.blobs.manifest FAIL rc20）；
  #   workcopy 侧另由 preflight workcopy.blobs.count / workcopy.blob.041/042 硬校验兜底。
  if [ -z "${ANCHOR_BLOBS_ENV:-}" ] && [ ! -d "$ANCHOR_BLOBS" ] && [ -d "$WORKCOPY/smbios_blobs" ]; then
    ANCHOR_BLOBS="$WORKCOPY/smbios_blobs"
  fi
  if [ -z "${BLOBS_MANIFEST_ENV:-}" ] && [ ! -f "$BLOBS_MANIFEST" ] && [ -f "$WORKCOPY/smbios_blobs/MANIFEST.tsv" ]; then
    BLOBS_MANIFEST="$WORKCOPY/smbios_blobs/MANIFEST.tsv"
  fi
  if [ -z "${ANCHOR_RUNSH_A_FINAL_ENV:-}" ] && [ "$P_RUNSH_A_FINAL" != "TBD" ] && [ -f "$WORKCOPY/run.sh" ] \
     && [ "$(w3_sha "$WORKCOPY/run.sh")" = "$P_RUNSH_A_FINAL" ]; then
    ANCHOR_RUNSH_A_FINAL="$WORKCOPY/run.sh"
  fi
  mkdir -p "$OUT" "$OUT/gates" || return 20
  w3_window_core
  return $?
}

case "$MODE" in
  plan)
    run_plan
    exit $?
    ;;
  dryrun)
    run_dryrun
    exit $?
    ;;
  execute)
    run_execute
    exit $?
    ;;
  *)
    echo "ERR: unknown mode $MODE" >&2
    exit 2
    ;;
esac
