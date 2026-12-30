#!/usr/bin/env bash
# =============================================================================
# window20_full_run.sh — 第 20 窗 完整窗执行脚本（i2504 i2493 槽 WIRED 版；基 i2496 fd526b30）
#
# Intent 2504 / i2504 (base: i2496 / intent 2499, sha fd526b30). Zero-window static
# delivery: this file was NEVER executed against the host. It orchestrates the
# already-tested 16th-window executor (non-sweep / full-window path) for the
# "found final nohv_locky params" window, with the i2493 collector-r4 slot WIRED:
#   --i2493-hook <kit> (or I2493_COLLECTOR_R4_HOOK) =>
#     kit sha gate -> apply_stage_i2469 --stage <executor_dir>/collector
#     (STAGE_BACKUP_DIR/STAGE_MANIFEST recorded) -> verify staged pins
#     -> 6-line executor pin -> window-local wrapper copy (f80e2b9a)
#     -> expected pin-diff whitelist (exactly 4 assertions; anything else rc20)
#     -> executor phase3.B collector = collect_stateA_541n r4 (7128b37c):
#        pre_pafish_settle (quiet gate x2 + guest idle ps1 + settle>=60s)
#        -> MAIN pafish FIRST (raw89 PAFRAW x89 observability, PAFISH_REQUIRE_RAW89=0)
#        -> guest_cpu_raw -> nohv -> hvdet -> vmp -> alk -> GPU
#        -> evaluator 47e5bf27 -> W1_PASS_FILE 14 keys -> rollback 508485f5
#
# Base i2496 header (unchanged semantics):
#
#   variant A apply (run.sh 0ccc68fe / 153L / 45 -smbios + 4 type7 blobs)
#     -> GATE_PREFLIGHT_VARIANT=A (preflight A, BEFORE boot, fail-closed)
#     -> boot -> WinRM 127.0.0.1:45987 ready -> uptime >= 33 min + quiet gate
#     -> 5 tools (nohv33 / pafish64 / al-khaser / hvdet64 / vmpcheck via collector)
#     -> GPU regression (4x code=0, NVIDIA_SMI_RC=0, CUDA_OK mismatches=0)
#     -> combo evaluator 47e5bf27 (--tier XSAVE_EXPOSED --expected-sig 000206c2)
#     -> W1_PASS_FILE 14 keys (numeric, no TBD) + evidence SHA256SUMS
#     -> close + workcopy restored to 508485f5 (+ standalone --rollback)
#
# Fail-closed: every gate is asserted; any violation before the window -> rc 20
# with zero side effect; inside the window the executor always runs its close
# stage (TERM qemu -> guard removed -> locks free -> restore 508485f5 -> post
# residual 19 keys), and this wrapper re-verifies/rolls back afterwards.
#
# SLOTS (i2504):
#   SLOT i2493 (collector r4 hook) — WIRED:
#       --i2493-hook <kit> (or env I2493_COLLECTOR_R4_HOOK) binds the i2498 wiring kit
#       (apply_stage_i2469.sh 2693c505, collect r4 adaeec22, guest ps1 1746cd50,
#        raw89 pafish ps1 e8266609, wrapper base 40cf7472, wrapper local copy f80e2b9a).
#       Wiring runs BEFORE the window pre-gate and fails closed (rc20) on any drift.
#       Expected pin diffs = exactly 4 assertion entries (see WHITELIST_PY output):
#         asset.collector_env_path L739 / asset.collector_env_sha L740 /
#         asset.eof_pafish_ps1 L762 / asset.wrapper L737 (+ wrapper L187 check_eof_tools)
#   SLOT i2494 (guest probe insertion) — RESERVED (EMPTY contract; binding -> rc20):
#       insertion point = after phase2 uptime>=33 & quiet, before phase3.D quiet al-khaser
#       contract = guest probe ps1 via winrm_ps1.sh -> $WIN/out/locky_probe/ per i2494/i2500
#
# Exit codes:
#   0  window procedure PASS and W1_A_PASS=1 (goal evidence complete)
#   10 window procedure PASS but W1_A_PASS=0 (evaluator recorded, NOT fail-closed)
#   20 fail-closed (arg / precondition / in-window assertion / post verify / rollback)
#   2  usage error
# =============================================================================
set -uo pipefail

T10="${T10:-/var/lib/rayai/data/tasks/10}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
I2504="$(cd "$HERE/.." && pwd)"
EXEC_BASE="${WINDOW20_EXEC_BASE:-$I2504/executor/16th_window_w1_1408_executor_r3_slope.sh}"
EXEC_WIRED="${WINDOW20_EXEC_WIRED:-$I2504/executor/16th_window_w1_1408_executor_r3_slope_wired.sh}"
EXEC="$EXEC_BASE"
BUILDER="$I2504/executor/scripts/build_w1_pass_file_i2144.py"
DEFAULT_WORK="/root/vfio541-work-1815"
LOCKS_DIR="$T10/i585-ab"

# ---- static pins (all observed; read-only) ----
VARIANT="A"                                   # owner ruling: this window is variant A only
EVALUATOR_DEFAULT="$T10/i2080/drafts/evaluator_combo_cb4_identity_i2080.py"
EVALUATOR_SHA_DEFAULT="47e5bf27d8d29d21742188c3e46ace3cf7311cd9af94fcf61e2d1ce34a15383d"
PREFLIGHT_A="$T10/i2132/patched/preflight_i2095_variant_A.py"
PREFLIGHT_A_SHA="225f8e598d8f5d70eb274bc3640f39c8741e35129d1978bf4db9111a031e23d4"
TARGET_RUNSH_A="$T10/i2109/drafts/run.sh.type7_variant"
TARGET_RUNSH_A_SHA="0ccc68fe894de6fec00958a1ee32cc469f496c72ae49bbc689a129fbdcd7f32b"
TARGET_RUNSH_A_LINES=153
TARGET_RUNSH_A_SMBIOS=45
RUNSH_W1R2_SRC="$T10/i1814/private/run.sh.w1_qemubin"
RUNSH_W1R2_SHA="508485f5f3f3e31eb79e2a54da68375f4808a887ef91807437da20ddf1699238"
T7_SRC="$T10/i2109/drafts/smbios_type7"
T7_NAMES=(007_type07_l1d_cache.bin 008_type07_l1i_cache.bin 009_type07_l2_cache.bin 010_type07_l3_cache.bin)
T7_SHAS=(0d49b5a8f4df5dd4245ef554af2c9dccda55f4ca9e8a4829dabb656fef86297a adb6ed0b89bbd2007f46dc6a39ed67df1bd390f267030e74e52cfa9ef233e6b5 810b851a9e8e818913e71a57834132758f228d3f1006b125aa02cba71fd3b69b 9dc9f879cd6277779af9582b9a3327d4f7088861a53ef37828ee50436e7e34a9)
T7_SIZES=(34 41 29 29)

# ---- i2504 i2493 collector r4 wiring pins (observed; diffs in slots/i2504_*.diff) ----
BASE_EXEC_SHA="9cddf9dc21a05cd824bc46cd2b9128c4faa72da6924359e1555c807f429e2854"
WIRED_EXEC_SHA="6977ab72950e364cb6333f5826dc93f87a412b636a5aca8b17a3ba1d1a82ccf5"
WRAPPER_BASE_SHA="40cf7472062250f50f611a4fb4f3fe2ccf875a7db147cee16767b274e9f676ea"
WRAPPER_LOCAL_SHA="f80e2b9ae915b168c986ea84de4338a8648ce62b61eb59a0ae8e0db818c105ef"
APPLY_STAGE_SHA="2693c5051e1e3e460dde366d3a6cd5695f16520d5e8faf4d697306d6d51a23bb"
COLLECTOR_R4_SHA="adaeec225129993f14cfc02b838df9a1f815b9e2c3f44a094b3fb8e50d9a66b3"
COLLECTOR_GUEST_PS1_SHA="1746cd50a32fea8bf2b8c34a864dbd41071e58d20fb09bb74cf40c002a885868"
PAFISH_RAW89_SHA="e826660909be4411971fa92b888b15fbb04a7fee150e53a8a9e7b3bae1df23cc"
EOF_ALK_SHA="a3dd2b06dd332e35f9b2edd638da1148d7f894d4eabce1e1014485e5887c41bc"
EOF_HVDET_SHA="466494e2ef688837102806e24c120c0ec73daa66b4259eeca6b1e316b5bd893d"
EOF_VMP_SHA="527cb3351c27235e363707e65b55ad464b451ae330adcc4793a3f94058a50ed7"
EOF_NOHV_SHA="bb554de506c2e46844d5fdccaae1caae5ce21c4323be02d376bc062355adafa8"
WHITELIST_PY="$HERE/wiring/pin_diff_whitelist_i2504.py"
STAGE_DIR="${I2493_STAGE_DIR:-$(dirname "$EXEC_BASE")/collector}"
SLOT2493_WIRED=0
SLOT2493_DRYRUN_KIT_OK=0
STAGE_BACKUP_DIR=""
STAGE_MANIFEST=""
WIRE_STAGE_OUT=""
WIRE_WHITELIST_OUT=""
WIRE_KIT=""
PAFISH_REQUIRE_RAW89="${PAFISH_REQUIRE_RAW89:-0}"

WIN=""
WORK="$DEFAULT_WORK"
SB=""
SANDBOX=0
DRY_RUN=0
ROL=""
CONFIRM=0
BUDGET_MIN=90
INTERVAL=60
BOOT_TIMEOUT_SEC=360
UPTIME_WAIT_MAX_SEC=2400
POLL_SEC=30
UPLOAD_TOOLS=0
SLOT2493="${I2493_COLLECTOR_R4_HOOK:-}"
SLOT2494="${I2494_GUEST_PROBE_PS1:-}"
SLOT2493_SET=0; SLOT2494_SET=0
[ -n "$SLOT2493" ] && SLOT2493_SET=1
[ -n "$SLOT2494" ] && SLOT2494_SET=1

usage() {
  cat <<'U'
window20_full_run.sh — 第 20 窗完整窗执行脚本（i2496；零窗口静态件）

  --variant A             固定 A（type7 变体 0ccc68fe）；其它值 fail-closed
  --win DIR               窗口目录（evidence 根）；非 dry-run 必填
  --work DIR              workcopy（默认 /root/vfio541-work-1815）
  --dry-run               只打印完整窗计划；零副作用；rc 0
  --rollback              回滚 workcopy run.sh -> W1R2 508485f5（先要求 qemu/swtpm=0、
                          GUARD 缺席、双锁 FREE；隔离 smbios_type7，mv 不删）
  --confirm-window        实窗运行必需
  --sandbox-root DIR      TEST ONLY：在私有 mock 沙盒内跑（不进实窗）
  --budget-min N          预算分钟（默认 90）
  --interval N            pafish 静窗 3x 间隔秒（默认 60；<60 fail-closed）
  --boot-timeout-sec N    wait WinRM 上限（默认 360）
  --uptime-wait-max-sec N 等 uptime>=33 & quiet 上限（默认 2400）
  --poll-sec N            轮询间隔（默认 30）
  --upload-tools          guest 内上传 4 个本地工具后再做在位断言
  --i2493-hook PATH       RESERVED SLOT（i2493 collector r4）——本构建未接线，绑定即 rc20
  --i2494-probe PATH      RESERVED SLOT（i2494 guest probe）——本构建未接线，绑定即 rc20
  -h|--help
U
}

while [ $# -gt 0 ]; do
  case "$1" in
    --variant) VARIANT="${2:-}"; shift 2 ;;
    --win) WIN="${2:-}"; shift 2 ;;
    --work) WORK="${2:-}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --rollback) ROL=1; shift ;;
    --confirm-window) CONFIRM=1; shift ;;
    --sandbox-root) SB="${2:-}"; shift 2 ;;
    --budget-min) BUDGET_MIN="${2:-}"; shift 2 ;;
    --interval) INTERVAL="${2:-}"; shift 2 ;;
    --boot-timeout-sec) BOOT_TIMEOUT_SEC="${2:-}"; shift 2 ;;
    --uptime-wait-max-sec) UPTIME_WAIT_MAX_SEC="${2:-}"; shift 2 ;;
    --poll-sec) POLL_SEC="${2:-}"; shift 2 ;;
    --upload-tools) UPLOAD_TOOLS=1; shift ;;
    --i2493-hook) SLOT2493="${2:-}"; SLOT2493_SET=1; shift 2 ;;
    --i2494-probe) SLOT2494="${2:-}"; SLOT2494_SET=1; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "ERR: unknown arg $1" >&2; exit 2 ;;
  esac
done

# ---- arg validation (fail-closed; before touching anything) ----
ARGS_FAILS=0
afail() { echo "ASSERT FAIL arg.$1 ${2:-}"; ARGS_FAILS=$((ARGS_FAILS + 1)); }
aok()   { echo "ASSERT PASS arg.$1 ${2:-}"; }

[ "$VARIANT" = "A" ] && aok variant_a "variant=$VARIANT" || afail variant_a "got=${VARIANT:-<empty>} want=A"
[ "$INTERVAL" -ge 60 ] 2>/dev/null && aok interval_ge_60 "interval=$INTERVAL" || afail interval_ge_60 "interval=${INTERVAL}"
[ "$BUDGET_MIN" -ge 1 ] 2>/dev/null && aok budget_min "budget_min=$BUDGET_MIN" || afail budget_min "budget_min=${BUDGET_MIN}"
for v in BOOT_TIMEOUT_SEC UPTIME_WAIT_MAX_SEC POLL_SEC; do
  case "${!v}" in ''|*[!0-9]*) afail "$v" "nonnumeric=${!v}" ;; *) aok "$v" "${!v}" ;; esac
done
if [ "$DRY_RUN" = "0" ] && [ "$ROL" != "1" ]; then
  [ "$CONFIRM" = "1" ] && aok confirm_window "--confirm-window" || afail confirm_window "--confirm-window required for a real window run"
  [ -n "$WIN" ] && aok win_dir "win=$WIN" || afail win_dir "--win DIR required (non-dry-run)"
fi

# ---- SLOT validation: i2493 = WIRED (i2504, wired later in main); i2494 = RESERVED ----
SLOT_FAILS=0
if [ "$SLOT2493_SET" = "1" ]; then
  echo "SLOT_I2493_STATE=BOUND path=$SLOT2493"
else
  echo "SLOT_I2493_STATE=EMPTY insertion_point=executor_phase1_preflight_PASS_before_phase3B_collector"
fi
if [ "$SLOT2494_SET" = "1" ]; then
  echo "SLOT_I2494_STATE=BOUND_NOT_WIRED path=$SLOT2494"
  echo "SLOT_I2494_ERR=slot i2494 (guest probe) is reserved only and not wired in window20_full_run.sh (needs executor phase2/3 hook after uptime>=33 and before phase3.D alk; see i2500)"
  SLOT_FAILS=$((SLOT_FAILS + 1))
else
  echo "SLOT_I2494_STATE=EMPTY insertion_point=after_phase2_uptime33_quiet_before_phase3D_alk"
fi
if [ "$SLOT_FAILS" -gt 0 ]; then
  echo "WINDOW20_RESULT=FAIL_CLOSED_SLOT_UNWIRED"
  echo "WINDOW20_EXIT_RC=20"
  exit 20
fi

if [ "$ARGS_FAILS" -gt 0 ]; then
  echo "WINDOW20_RESULT=FAIL_CLOSED_ARGS"
  echo "WINDOW20_EXIT_RC=20"
  exit 20
fi

if [ -n "$SB" ]; then
  SANDBOX=1
  SB="$(cd "$SB" && pwd)"
  if [ "$SANDBOX" = "1" ] && [ -z "${WORK_OVERRIDE:-}" ]; then WORK="$SB/work"; fi
fi


# ---------------- helpers ----------------
SUDO=""
if [ "$(id -u)" -ne 0 ] && [ "$SANDBOX" = "0" ]; then SUDO="sudo -n"; fi
root_sha()  { if [ "$SANDBOX" = "1" ]; then sha256sum "$1" 2>/dev/null | awk '{print $1}'; else $SUDO sha256sum "$1" 2>/dev/null | awk '{print $1}'; fi; }
plain_sha() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }
root_test() { if [ "$SANDBOX" = "1" ]; then test "$@"; else $SUDO test "$@"; fi; }
root_cp()   { if [ "$SANDBOX" = "1" ]; then cp "$@"; else $SUDO cp "$@"; fi; }

# ---- i2597: workcopy dir visibility (root-0700 invisible vs missing) ----
# visible   : current user can enter the dir
# root_only : exists but this non-root user cannot access it (e.g. /root 0700
#             or a root-0700 workcopy) -> "workcopy requires root / root-only run"
# missing   : truly absent
workcopy_dir_probe() {
  local d="${1:-$WORK}" e
  if [ -d "$d" ]; then
    if [ -x "$d" ]; then echo visible; return 0; fi
    echo root_only; return 0
  fi
  if [ "$(id -u)" -ne 0 ]; then
    e=$(stat -c '%a' "$d" 2>&1 >/dev/null || true)
    case "$e" in *Permission\ denied*|*权限*) echo root_only; return 0 ;; esac
  fi
  echo missing
}

st() { cat "$SB/state/$1" 2>/dev/null | tr -d '\r' | head -1; }

probe_locks() {
  if [ "$SANDBOX" = "1" ]; then st locks; echo; return; fi
  python3 - "$LOCKS_DIR" <<'PY'
import os, subprocess, sys
d = sys.argv[1]
busy = []
r = subprocess.run(['fuser', f'{d}/window.lock', f'{d}/measure.lock'], capture_output=True, text=True)
if r.returncode == 0 and (r.stdout.strip() or r.stderr.strip()):
    busy.append('fuser')
try:
    inodes = {}
    for n in ('window.lock', 'measure.lock'):
        stt = os.stat(f'{d}/{n}')
        inodes[stt.st_ino] = n
    for line in open('/proc/locks'):
        p = line.split()
        if 'FLOCK' in p:
            try:
                ino = int(p[5].split(':')[-1])
            except Exception:
                continue
            if ino in inodes:
                busy.append(inodes[ino])
except Exception as e:
    busy.append('err:' + str(e))
print('FREE' if not busy else 'HELD:' + ','.join(sorted(set(busy))))
PY
}
probe_procs() {
  if [ "$SANDBOX" = "1" ]; then st procs; echo; return; fi
  local q s
  q=$(pgrep -c -x qemu-system-x86 2>/dev/null || true); s=$(pgrep -c -x swtpm 2>/dev/null || true)
  echo "qemu=${q:-0} swtpm=${s:-0}"
}
probe_guard() { if root_test -e "$WORK/GUARD_WINDOW_OPEN"; then echo present; else echo absent; fi; }
probe_ports() {
  if [ "$SANDBOX" = "1" ]; then cat "$SB/state/ports" 2>/dev/null | tr -d '\r'; return; fi
  ss -lntH 2>/dev/null | awk '{print $4}' | grep -E ':(5901|33389|45987|3389|5985)$' \
    | sed -E 's/^.*:([0-9]+)$/\1\t&/' || true
}
ports_public_violations() {
  local line port bind
  while IFS=$'\t' read -r port bind; do
    [ -n "${bind:-}" ] || continue
    case "$bind" in
      127.0.0.1:*|\[::1\]:*) ;;
      *) echo "$port $bind" ;;
    esac
  done < <(probe_ports)
}
ports_idle_violations() { probe_ports | sed 's/\t/ /g'; }
probe_paused_queued() {
  if [ "$SANDBOX" = "1" ]; then st task10; echo; return; fi
  python3 -c "import sqlite3;print(*sqlite3.connect('file:/var/lib/rayai/data/artex.sqlite?mode=ro',uri=True).execute('select paused,queued from tasks where id=10').fetchone())" 2>/dev/null || echo ERR
}
probe_vfio() {
  if [ "$SANDBOX" = "1" ]; then
    local v; v=$(st vfio)
    if [ "$v" = "ok" ]; then echo "ok=1 group46_count=4 dev_vfio46=1 dev_kvm=1"; else echo "ok=0 group46_count=${v:-0} dev_vfio46=0 dev_kvm=0"; fi
    return
  fi
  local good=1 f drv grp cnt dv dk
  for f in 0 1 2 3; do
    drv=$(basename "$(readlink -f "/sys/bus/pci/devices/0000:03:00.$f/driver" 2>/dev/null)" 2>/dev/null)
    grp=$(basename "$(readlink -f "/sys/bus/pci/devices/0000:03:00.$f/iommu_group" 2>/dev/null)" 2>/dev/null)
    { [ "$drv" = "vfio-pci" ] && [ "$grp" = "46" ]; } || good=0
  done
  cnt=$(ls -1 /sys/kernel/iommu_groups/46/devices 2>/dev/null | wc -l)
  [ "$cnt" = "4" ] || good=0
  dv=$([ -c /dev/vfio/46 ] && echo 1 || echo 0); dk=$([ -c /dev/kvm ] && echo 1 || echo 0)
  [ "$dv" = "1" ] || good=0; [ "$dk" = "1" ] || good=0
  echo "ok=$good group46_count=$cnt dev_vfio46=$dv dev_kvm=$dk"
}
probe_disk() {
  if [ "$SANDBOX" = "1" ]; then st disk; echo; return; fi
  local a b
  a=$(stat -c '%d:%i:%s:%Y:%Z' /home/win11-vm/win11.qcow2 2>/dev/null)
  b=$($SUDO cat "$WORK/baseline/disk.stat" 2>/dev/null | tr -d '\n')
  if [ -n "$a" ] && [ "$a" = "$b" ]; then echo MATCH; else echo DIFF; fi
}
probe_arx() {
  if [ "$SANDBOX" = "1" ]; then st arx; echo; return; fi
  local a h
  a=$(systemctl is-active rayai 2>/dev/null); h=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8787/ 2>/dev/null)
  echo "$a $h"
}
probe_kali() {
  if [ "$SANDBOX" = "1" ]; then st kali; echo; return; fi
  $SUDO chroot /opt/kali-rootfs /bin/true 2>/dev/null && echo KALI_OK || echo FAIL
}

# ---------------- gate helper ----------------
GATE_FAILS=0
WORKCOPY_ROOT_ONLY=0
gate() { # gate <key> <0|1> <detail>
  if [ "$2" = "1" ]; then echo "GATE PASS $1 ${3:-}"; else echo "GATE FAIL $1 ${3:-}"; GATE_FAILS=$((GATE_FAILS + 1)); fi
}

static_gate() {
  # executor + evaluator pins are asserted in BOTH modes (real files on host)
  if bash -n "$EXEC" 2>/dev/null; then gate executor_syntax 1 "path=$EXEC"; else gate executor_syntax 0 "bash -n failed path=$EXEC"; fi
  if [ -f "$BUILDER" ]; then gate builder_present 1 "path=$BUILDER"; else gate builder_present 0 "missing=$BUILDER"; fi
  if [ -f "$EVALUATOR_DEFAULT" ] && [ "$(plain_sha "$EVALUATOR_DEFAULT")" = "$EVALUATOR_SHA_DEFAULT" ]; then
    gate evaluator_47e5bf27 1 "sha=$EVALUATOR_SHA_DEFAULT"
  else
    gate evaluator_47e5bf27 0 "got=$(plain_sha "$EVALUATOR_DEFAULT") want=$EVALUATOR_SHA_DEFAULT path=$EVALUATOR_DEFAULT"
  fi
  if [ "$SANDBOX" = "1" ]; then
    # mock assets: existence only; host pins are asserted in the live path
    if [ -f "$SB/bin/preflight.sh" ]; then gate preflight_variant_a 1 "sandbox mock GATE_PREFLIGHT_VARIANT=A"; else gate preflight_variant_a 0 "missing mock $SB/bin/preflight.sh"; fi
    local i allok=1
    for i in 0 1 2 3; do [ -f "$SB/type7_src/${T7_NAMES[$i]}" ] || allok=0; done
    gate type7_src_4 "$allok" "sandbox mock type7_src 4 blobs"
    gate target_runsh_a_src 1 "sandbox mock (live pin 0ccc68fe skipped)"
    gate w1r2_src 1 "sandbox mock (live pin 508485f5 skipped)"
    return 0
  fi
  if [ -f "$PREFLIGHT_A" ] && [ "$(plain_sha "$PREFLIGHT_A")" = "$PREFLIGHT_A_SHA" ]; then
    gate preflight_variant_a 1 "sha=$PREFLIGHT_A_SHA GATE_PREFLIGHT_VARIANT=A"
  else
    gate preflight_variant_a 0 "got=$(plain_sha "$PREFLIGHT_A") want=$PREFLIGHT_A_SHA"
  fi
  if [ -f "$TARGET_RUNSH_A" ] && [ "$(plain_sha "$TARGET_RUNSH_A")" = "$TARGET_RUNSH_A_SHA" ]; then
    gate target_runsh_a_src 1 "sha=$TARGET_RUNSH_A_SHA"
  else
    gate target_runsh_a_src 0 "got=$(plain_sha "$TARGET_RUNSH_A") want=$TARGET_RUNSH_A_SHA"
  fi
  local i ok4=1
  for i in 0 1 2 3; do
    if [ -f "$T7_SRC/${T7_NAMES[$i]}" ] && [ "$(plain_sha "$T7_SRC/${T7_NAMES[$i]}")" = "${T7_SHAS[$i]}" ] && [ "$(stat -c '%s' "$T7_SRC/${T7_NAMES[$i]}" 2>/dev/null)" = "${T7_SIZES[$i]}" ]; then :; else ok4=0; fi
  done
  gate type7_src_4 "$ok4" "4 blobs sha+size"
  if [ -f "$RUNSH_W1R2_SRC" ] && [ "$(plain_sha "$RUNSH_W1R2_SRC")" = "$RUNSH_W1R2_SHA" ]; then
    gate w1r2_src 1 "sha=$RUNSH_W1R2_SHA"
  else
    gate w1r2_src 0 "got=$(plain_sha "$RUNSH_W1R2_SRC") want=$RUNSH_W1R2_SHA"
  fi
}

host_gate() {
  local lk pc gd pi pp pq vf ds ar kl cur rsh
  lk=$(probe_locks); [ "$lk" = "FREE" ] && gate locks_free 1 "$lk" || gate locks_free 0 "$lk"
  pc=$(probe_procs); [ "$pc" = "qemu=0 swtpm=0" ] && gate no_qemu_swtpm 1 "$pc" || gate no_qemu_swtpm 0 "$pc"
  gd=$(probe_guard); [ "$gd" = "absent" ] && gate guard_absent 1 "$gd" || gate guard_absent 0 "$gd"
  pi=$(ports_idle_violations); [ -z "$pi" ] && gate ports_idle 1 "5 ports free" || gate ports_idle 0 "$(echo "$pi" | tr '\n' '|')"
  pp=$(ports_public_violations); [ -z "$pp" ] && gate ports_no_public 1 "none" || gate ports_no_public 0 "$(echo "$pp" | tr '\n' '|')"
  pq=$(probe_paused_queued); [ "$pq" = "0 0" ] && gate paused0_queued0 1 "$pq" || gate paused0_queued0 0 "$pq"
  vf=$(probe_vfio); case "$vf" in *ok=1*) gate vfio_4x_group46 1 "$vf" ;; *) gate vfio_4x_group46 0 "$vf" ;; esac
  ds=$(probe_disk); [ "$ds" = "MATCH" ] && gate disk_stat_match 1 "$ds" || gate disk_stat_match 0 "$ds"
  ar=$(probe_arx); [ "$ar" = "active 307" ] && gate arx_active 1 "$ar" || gate arx_active 0 "$ar"
  kl=$(probe_kali); [ "$kl" = "KALI_OK" ] && gate kali_ok 1 "$kl" || gate kali_ok 0 "$kl"
  cur=$(root_sha "$WORK/run.sh")
  case "$cur" in
    "$RUNSH_W1R2_SHA"|"$TARGET_RUNSH_A_SHA") gate workcopy_runsh_state 1 "sha=$cur (W1R2 or variant A target)" ;;
    *) gate workcopy_runsh_state 0 "sha=${cur:-MISSING} want 508485f5 or 0ccc68fe path=$WORK/run.sh" ;;
  esac
  wd=$(workcopy_dir_probe "$WORK")
  case "$wd" in
    visible)   gate workcopy_dir 1 "$WORK" ;;
    root_only) gate workcopy_dir 0 "root_only $WORK (workcopy requires root / root-only run; non-root cannot access it)"; WORKCOPY_ROOT_ONLY=1 ;;
    *)         gate workcopy_dir 0 "missing $WORK" ;;
  esac
}


# ---------------- dry-run plan ----------------
print_plan() {
  echo "=== WINDOW20 COMPLETE-WINDOW DRY-RUN PLAN (no host touched) ==="
  echo "DRY_RUN=1"
  echo "variant=$VARIANT work=$WORK win=${WIN:-<unset>} sandbox=$SANDBOX"
  echo "executor=$EXEC"
  echo "evaluator=$EVALUATOR_DEFAULT sha=$EVALUATOR_SHA_DEFAULT"
  echo "GATE_PREFLIGHT_VARIANT=$VARIANT preflight_A=$PREFLIGHT_A sha=$PREFLIGHT_A_SHA"
  echo "target.run.sh.src=$TARGET_RUNSH_A"
  echo "target.run.sh.sha=$TARGET_RUNSH_A_SHA lines=$TARGET_RUNSH_A_LINES smbios=$TARGET_RUNSH_A_SMBIOS"
  echo "type7.blobs=$T7_SRC/{$(IFS=,; echo "${T7_NAMES[*]}")} -> \$WORK/smbios_type7/ (4, sha+size asserted)"
  echo "w1r2.run.sh.src=$RUNSH_W1R2_SRC sha=$RUNSH_W1R2_SHA"
  echo "expected_sig=000206c2 tier=XSAVE_EXPOSED"
  echo "budget_min=$BUDGET_MIN interval=${INTERVAL}s boot_timeout=${BOOT_TIMEOUT_SEC}s uptime_wait_max=${UPTIME_WAIT_MAX_SEC}s poll=${POLL_SEC}s"
  echo "upload_tools=$UPLOAD_TOOLS"
  echo "--- gate pre (before touching anything; any FAIL -> rc20 zero side effect):"
  echo "    confirm_window; variant=A; interval>=60; executor bash -n; builder present;"
  echo "    evaluator sha 47e5bf27; preflight A sha 225f8e59 (GATE_PREFLIGHT_VARIANT=A);"
  echo "    target run.sh 0ccc68fe (153L/45 smbios) + 4 type7 blobs sha+size; w1r2 src 508485f5;"
  echo "    locks FREE; no qemu/swtpm; GUARD absent; 5 ports idle/no public; paused=0 queued=0;"
  echo "    vfio group46 4x vfio-pci + /dev/vfio/46 + /dev/kvm; disk.stat MATCH; ARX active 307; kali OK;"
  echo "    workcopy run.sh in {508485f5, 0ccc68fe};"
  echo "    slots: SLOT_I2493=$([ "$SLOT2493_SET" = 1 ] && echo WIRED || echo EMPTY) SLOT_I2494=$([ "$SLOT2494_SET" = 1 ] && echo BOUND || echo EMPTY) (i2494 reserved: bind -> rc20)"
  if [ "$SLOT2493_SET" = "1" ]; then
    echo "--- i2493 collector r4 wiring (WIRED):"
    echo "    kit=$SLOT2493"
    echo "    step1 apply_stage_i2469.sh --stage \$EXEC_DIR/collector (mv-not-rm; STAGE_BACKUP_DIR/STAGE_MANIFEST recorded)"
    echo "    step2 staged pins: collect r4 adaeec22 / guest ps1 1746cd50 / raw89 pafish ps1 e8266609 (+4 tools unchanged)"
    echo "    step3 6-line executor pin -> wired executor sha=$WIRED_EXEC_SHA (base b1c6067c)"
    echo "    step4 window-local wrapper copy -> collector/w1r2_collect_alk_guard_wrapper.sh sha=$WRAPPER_LOCAL_SHA"
    echo "    step5 pin-diff whitelist: exactly 4 assertion entries"
    echo "          asset.collector_env_path L739 | asset.collector_env_sha L740 |"
    echo "          asset.eof_pafish_ps1 L762 | asset.wrapper L737 + wrapper L187 check_eof_tools"
    echo "          (any other difference -> fail-closed rc20)"
    echo "    phase3.B collector r4 order: pre_pafish_settle (quiet gate x2 + guest idle ps1 + settle>=60s)"
    echo "      -> MAIN pafish FIRST (raw89 PAFRAW= x89 observability; PAFISH_REQUIRE_RAW89=${PAFISH_REQUIRE_RAW89})"
    echo "      -> guest_cpu_raw -> nohv33 -> hvdet64 -> vmpcheck -> al-khaser -> GPU guest-check"
    echo "      -> evaluator 47e5bf27 -> W1_PASS_FILE 14 keys -> rollback 508485f5"
    echo "    post gate: SETTLE_SEC_REQ>=60 / SETTLE_ELAPSED>=60 / OW15_GUEST_DONE=1 / quiet x2 QUIET_RC=0"
  fi
  echo "--- apply variant A (executor phase1): backup W1R2 508485f5 -> \$WIN/backup/run.sh.w1r2_508485f5;"
  echo "    install run.sh 0ccc68fe + 4 type7 blobs into \$WORK/smbios_type7/;"
  echo "    preflight A (PREFLIGHT_VARIANT=A, BEFORE boot) -> preflight_541n_pre.txt rc0 / TOTAL FAIL 0 /"
  echo "    variant.select PASS / devirt.type7_blobs_present_sha PASS (4/4);"
  echo "    GUARD_WINDOW_OPEN create; boot ./run.sh; wait WinRM 127.0.0.1:45987 (<=${BOOT_TIMEOUT_SEC}s); ports loopback only"
  echo "--- phase2 guest: i1964 wrapper --i1964-precheck-only; bcdedit Off readback; tool presence assert;"
  echo "    wait uptime>=33min && quiet gate True (<=${UPTIME_WAIT_MAX_SEC}s, poll ${POLL_SEC}s)"
  echo "--- phase3 collect: quiet pafish64 3x (interval=${INTERVAL}s); collector window via wrapper (5 tools:"
  echo "    nohv33 / pafish64 / al-khaser / hvdet64 / vmpcheck); GPU evidence assert (4x code=0,"
  echo "    NVIDIA_SMI_RC=0, CUDA_OK mismatches=0); quiet al-khaser; quiet nohv33"
  echo "--- phase4 close: TERM qemu -> wait exit; rm GUARD; locks FREE; ports idle/no public;"
  echo "    restore workcopy run.sh 508485f5 + sha verify; wrapper --phase post -> residual_check.txt (19 keys)"
  echo "--- phase5 evaluate: python3 $EVALUATOR_DEFAULT --ev \$WIN/evidence --write --tier XSAVE_EXPOSED"
  echo "    --expected-sig 000206c2 --json-out \$WIN/evidence/eval_result.json"
  echo "--- phase6 passfile: evidence SHA256SUMS (LC_ALL=C relative, excludes itself) + sha256sum -c;"
  echo "    W1_PASS_FILE 14 keys numeric (W1_A_PASS nohv33_pass/fail/skip pafish_fail hvdet_passed/total"
  echo "    vmpcheck_IsProtected/IsVM al_khaser_new_bad gpu_code0_count nvidia_smi_rc cuda_rc evidence_sha256sums_rc)"
  echo "--- post verify: workcopy run.sh == 508485f5; GUARD absent; locks FREE; qemu/swtpm 0;"
  echo "    W1_PASS_FILE check-only rc0; eval_result.json overall; W1_A_PASS"
  echo "--- rollback: any fail-closed -> executor close restores 508485f5; wrapper re-verifies,"
  echo "    attempts --rollback if not; --rollback standalone: qemu/swtpm=0 + GUARD absent + locks FREE ->"
  echo "    copy backup/src 508485f5 -> \$WORK/run.sh -> sha verify -> quarantine smbios_type7 (mv)"
  echo "--- slots:"
  echo "    SLOT_I2493 collector r4 hook @ executor phase1 preflight PASS -> phase3.B collector (WIRED when --i2493-hook bound; else EMPTY)"
  echo "    SLOT_I2494 guest probe @ after phase2 uptime>=33 & quiet, before phase3.D quiet al-khaser (EMPTY; reserved)"
  echo "--- exit_codes: 0 PASS+W1_A_PASS=1 ; 10 procedure PASS but W1_A_PASS=0 (recorded) ; 20 fail-closed"
  echo "=== END WINDOW20 DRY-RUN PLAN ==="
}

# ---------------- rollback (workcopy -> W1R2 508485f5) ----------------
do_rollback() { # do_rollback <tag>  ; returns 0 ok / 20 fail
  local tag="${1:-manual}" lk pc gd bk bsha cur q
  lk=$(probe_locks); pc=$(probe_procs); gd=$(probe_guard)
  if [ "$pc" != "qemu=0 swtpm=0" ] || [ "$gd" = "present" ] || [ "$lk" != "FREE" ]; then
    echo "ROLLBACK_REFUSED=$tag reason=window_not_quiescent procs=$pc guard=$gd locks=$lk"
    return 20
  fi
  bk=""
  if [ -n "$WIN" ] && [ -f "$WIN/backup/run.sh.w1r2_508485f5" ] && [ "$(plain_sha "$WIN/backup/run.sh.w1r2_508485f5")" = "$RUNSH_W1R2_SHA" ]; then
    bk="$WIN/backup/run.sh.w1r2_508485f5"
  elif [ -f "$RUNSH_W1R2_SRC" ] && [ "$(plain_sha "$RUNSH_W1R2_SRC")" = "$RUNSH_W1R2_SHA" ]; then
    bk="$RUNSH_W1R2_SRC"
  fi
  if [ -z "$bk" ]; then
    echo "ROLLBACK_FAILED=$tag reason=no_valid_508485f5_source"
    return 20
  fi
  root_cp -f "$bk" "$WORK/run.sh" || { echo "ROLLBACK_FAILED=$tag reason=copy_failed"; return 20; }
  cur=$(root_sha "$WORK/run.sh")
  if [ "$cur" != "$RUNSH_W1R2_SHA" ]; then
    echo "ROLLBACK_FAILED=$tag reason=sha_mismatch got=$cur want=$RUNSH_W1R2_SHA"
    return 20
  fi
  if root_test -d "$WORK/smbios_type7"; then
    local qd="${WIN:-$WORK}/backup/rollback"
    mkdir -p "$qd" 2>/dev/null || true
    local dst="$qd/smbios_type7_${tag}_$(date +%s)"
    if root_test -e "$dst"; then dst="${dst}_$$"; fi
    mv "$WORK/smbios_type7" "$dst" 2>/dev/null || $SUDO mv "$WORK/smbios_type7" "$dst" 2>/dev/null || true
    if root_test -e "$WORK/smbios_type7"; then echo "ROLLBACK_WARN=$tag smbios_type7_not_quarantined"; else echo "ROLLBACK_QUARANTINE=$dst"; fi
  fi
  echo "ROLLBACK_RESULT=PASS tag=$tag sha=$cur"
  return 0
}

# ---------------- post verify ----------------
POST_FAILS=0
pcheck() { if [ "$2" = "1" ]; then echo "WINDOW20_POST PASS $1 ${3:-}"; else echo "WINDOW20_POST FAIL $1 ${3:-}"; POST_FAILS=$((POST_FAILS + 1)); fi; }

post_verify() {
  local cur gd lk pc
  cur=$(root_sha "$WORK/run.sh")
  [ "$cur" = "$RUNSH_W1R2_SHA" ] && pcheck workcopy_runsh_508485f5 1 "sha=$cur" || pcheck workcopy_runsh_508485f5 0 "sha=${cur:-MISSING} want=$RUNSH_W1R2_SHA"
  gd=$(probe_guard); [ "$gd" = "absent" ] && pcheck guard_absent 1 "$gd" || pcheck guard_absent 0 "$gd"
  lk=$(probe_locks); [ "$lk" = "FREE" ] && pcheck locks_free 1 "$lk" || pcheck locks_free 0 "$lk"
  pc=$(probe_procs); [ "$pc" = "qemu=0 swtpm=0" ] && pcheck no_qemu_swtpm 1 "$pc" || pcheck no_qemu_swtpm 0 "$pc"
  if [ -s "$WIN/W1_PASS_FILE" ] && python3 "$BUILDER" --check-only "$WIN/W1_PASS_FILE" >/dev/null 2>&1; then
    pcheck w1_pass_file_14keys 1 "path=$WIN/W1_PASS_FILE"
  else
    pcheck w1_pass_file_14keys 0 "missing or check-only failed path=$WIN/W1_PASS_FILE"
  fi
  local ej="$WIN/evidence/eval_result.json"
  if [ -s "$ej" ]; then
    local ov
    ov=$(python3 - "$ej" <<'PY'
import json,sys
try:
    print(json.load(open(sys.argv[1])).get("overall",""))
except Exception:
    print("")
PY
)
    # evaluator overall is a MEASUREMENT (not a procedure assertion): present+parseable
    # is required, PASS vs FAIL drives rc 0 vs rc 10 (recorded, not fail-closed).
    case "$ov" in PASS|FAIL|WARN|TBD) pcheck eval_result_present 1 "overall=$ov" ;; *) pcheck eval_result_present 0 "overall=${ov:-EMPTY}" ;; esac
  else
    pcheck eval_result_present 0 "missing $ej"
  fi
  local w1=""
  [ -s "$WIN/W1_PASS_FILE" ] && w1=$(grep -E '^W1_A_PASS=' "$WIN/W1_PASS_FILE" | tail -1 | cut -d= -f2-)
  echo "WINDOW20_W1_A_PASS=${w1:-MISSING}"
  W1_A_PASS_VAL="${w1:-}"
  if [ "$SLOT2493_WIRED" = "1" ]; then i2493_post_gate; fi
  return 0
}


write_slots_manifest() {
  mkdir -p "$WIN/out/slots" 2>/dev/null || true
  {
    if [ "$SLOT2493_SET" = "1" ] && [ "$SLOT2493_WIRED" = "1" ]; then
      echo "SLOT_I2493_COLLECTOR_R4=WIRED"
      echo "  status=WIRED (i2504)"
      echo "  hook_kit=$WIRE_KIT"
      echo "  insertion_point=executor phase1 preflight PASS -> phase3.B collector window (via wrapper env seam I1964_COLLECTOR)"
      echo "  collector_r4=$STAGE_DIR/collect/collect_stateA_541n.sh sha=$COLLECTOR_R4_SHA"
      echo "  guest_ps1=$STAGE_DIR/collect/guest_collect_stateA_541n.ps1 sha=$COLLECTOR_GUEST_PS1_SHA"
      echo "  tools_eof=$STAGE_DIR/tools_eof (pafish raw89 ps1 sha=$PAFISH_RAW89_SHA)"
      echo "  wrapper_local=$STAGE_DIR/w1r2_collect_alk_guard_wrapper.sh sha=$WRAPPER_LOCAL_SHA"
      echo "  wired_executor=$EXEC_WIRED sha=$WIRED_EXEC_SHA (base=$BASE_EXEC_SHA + 6-line pin)"
      echo "  stage_backup_dir=$STAGE_BACKUP_DIR"
      echo "  stage_manifest=$STAGE_MANIFEST"
      echo "  pin_whitelist=PASS entries=4"
      echo "  expected_pin_diffs=asset.collector_env_path(L739);asset.collector_env_sha(L740);asset.eof_pafish_ps1(L762);asset.wrapper(L737)+wrapper_L187_check_eof_tools"
      echo "  pre_pafish_settle=quiet_gate x2 (pre_idle,pre_pafish) + guest idle ps1(OW15_GUEST_DONE=1) + settle>=60s"
      echo "  main_pafish=first (raw89 PAFRAW= x89 observability; PAFISH_REQUIRE_RAW89=${PAFISH_REQUIRE_RAW89})"
      echo "  call_order=pre_pafish_settle -> pafish -> guest_cpu_raw -> nohv -> hvdet -> vmp -> alk -> GPU -> evaluator 47e5bf27 -> W1_PASS_FILE 14 keys -> rollback 508485f5"
    else
      echo "SLOT_I2493_COLLECTOR_R4=EMPTY"
      echo "  insertion_point=executor phase1 preflight PASS -> before phase3.B collector window"
      echo "  contract=collect_stateA_541n_r4.sh (i2469 sha 7128b37c) + I1964_COLLECTOR pin rebase; bind --i2493-hook <kit> to wire (i2504)"
      echo "  status=NOT_BOUND (EMPTY)"
    fi
    echo "SLOT_I2494_GUEST_PROBE=EMPTY"
    echo "  insertion_point=after phase2 uptime>=33 & quiet gate, before phase3.D quiet al-khaser"
    echo "  contract=guest probe ps1 via winrm_ps1.sh -> \$WIN/out/locky_probe/ per i2494"
    echo "  status=NOT_BOUND (reserved only; binding via --i2494-probe fails closed)"
    echo "TS=$(date -Is)"
  } > "$WIN/out/slots/slots_manifest.txt"
  if [ "$SLOT2493_WIRED" = "1" ]; then
    printf '%s\n' "$WIRE_STAGE_OUT" > "$WIN/out/slots/i2493_stage.txt"
    printf '%s\n' "$WIRE_WHITELIST_OUT" > "$WIN/out/slots/i2493_pin_whitelist.txt"
  fi
  echo "SLOTS_MANIFEST=$WIN/out/slots/slots_manifest.txt"
}


# ---------------- i2504: i2493 collector r4 wiring ----------------
# ---------------- i2504: i2493 collector r4 wiring ----------------
kit_check() { # kit_check <kit-dir> ; rc 0 ok / 1 fail (read-only; no side effect)
  local kit="${1:-}" fails=0 rel want got spec
  if [ ! -d "$kit" ]; then echo "SLOT_I2493_KIT=FAIL missing_dir=$kit"; return 1; fi
  if [ ! -f "$kit/KIT_MANIFEST.tsv" ]; then echo "SLOT_I2493_KIT=FAIL missing KIT_MANIFEST.tsv"; fails=$((fails + 1)); fi
  for spec in \
    "apply_stage_i2469.sh|$APPLY_STAGE_SHA" \
    "collect_stateA_541n_r4_i2469.sh|$COLLECTOR_R4_SHA" \
    "guest_collect_stateA_541n.ps1|$COLLECTOR_GUEST_PS1_SHA" \
    "tools_eof/i630_tool_pafish.ps1|$PAFISH_RAW89_SHA" \
    "w1r2_collect_alk_guard_wrapper.base.sh|$WRAPPER_BASE_SHA" \
    "w1r2_collect_alk_guard_wrapper.local_copy.sh|$WRAPPER_LOCAL_SHA"; do
    rel="${spec%%|*}"; want="${spec##*|}"
    got="$(plain_sha "$kit/$rel")"
    if [ "$got" = "$want" ]; then echo "SLOT_I2493_KIT OK $rel sha=$got"
    else echo "SLOT_I2493_KIT FAIL $rel got=${got:-MISSING} want=$want"; fails=$((fails + 1)); fi
  done
  if ! bash -n "$kit/apply_stage_i2469.sh" 2>/dev/null; then echo "SLOT_I2493_KIT FAIL apply_stage_syntax"; fails=$((fails + 1)); fi
  if [ -f "$WHITELIST_PY" ]; then :; else echo "SLOT_I2493_KIT FAIL missing_whitelist_py=$WHITELIST_PY"; fails=$((fails + 1)); fi
  if [ "$fails" = "0" ]; then echo "SLOT_I2493_KIT=PASS kit=$kit"; return 0; fi
  echo "SLOT_I2493_KIT=FAIL kit=$kit fails=$fails"
  return 1
}

wire_i2493() { # wire_i2493 ; binds --i2493-hook kit -> stage -> 6-line pin -> wrapper -> whitelist
  local kit="$SLOT2493" fails=0 so src rel want got spec wsha lsha wo wrc2
  echo "=== WINDOW20 WIRE i2493 (collector r4) @ $(date -Is) ==="
  kit_check "$kit" || { echo "SLOT_I2493_WIRE=FAIL kit_check"; return 20; }
  WIRE_KIT="$kit"
  # ---- A. apply_stage -> STAGE_DIR (stage-only; STAGE_BACKUP_DIR and STAGE_MANIFEST recorded)
  so=$(bash "$kit/apply_stage_i2469.sh" --stage "$STAGE_DIR" 2>&1); src=$?
  WIRE_STAGE_OUT="$so"
  echo "$so"
  [ "$src" = "0" ] || { echo "SLOT_I2493_WIRE=FAIL apply_stage_rc=$src"; return 20; }
  echo "$so" | grep -q '^STAGE_RESULT=PASS' || { echo "SLOT_I2493_WIRE=FAIL stage_result_not_pass"; return 20; }
  STAGE_BACKUP_DIR=$(echo "$so" | sed -n 's/^STAGE_BACKUP_DIR=//p' | tail -1)
  STAGE_MANIFEST=$(echo "$so" | sed -n 's/^STAGE_MANIFEST=//p' | tail -1)
  if [ -z "$STAGE_BACKUP_DIR" ] || [ -z "$STAGE_MANIFEST" ] || [ ! -f "$STAGE_MANIFEST" ]; then
    echo "SLOT_I2493_WIRE=FAIL stage_backup_or_manifest_missing dir=${STAGE_BACKUP_DIR:-EMPTY} man=${STAGE_MANIFEST:-EMPTY}"
    return 20
  fi
  echo "SLOT_I2493_STAGE_BACKUP_DIR=$STAGE_BACKUP_DIR"
  echo "SLOT_I2493_STAGE_MANIFEST=$STAGE_MANIFEST"

  # ---- B. staged pins (exact)
  for spec in \
    "collect/collect_stateA_541n.sh|$COLLECTOR_R4_SHA" \
    "collect/guest_collect_stateA_541n.ps1|$COLLECTOR_GUEST_PS1_SHA" \
    "tools_eof/i630_tool_pafish.ps1|$PAFISH_RAW89_SHA" \
    "tools_eof/i630_tool_alk.ps1|$EOF_ALK_SHA" \
    "tools_eof/i630_tool_hvdet.ps1|$EOF_HVDET_SHA" \
    "tools_eof/i630_tool_vmp.ps1|$EOF_VMP_SHA" \
    "tools_eof/i630_tool_nohv.ps1|$EOF_NOHV_SHA"; do
    rel="${spec%%|*}"; want="${spec##*|}"
    got="$(plain_sha "$STAGE_DIR/$rel")"
    if [ "$got" = "$want" ]; then echo "SLOT_I2493_STAGED OK $rel sha=$got"
    else echo "SLOT_I2493_STAGED FAIL $rel got=${got:-MISSING} want=$want"; fails=$((fails + 1)); fi
  done
  [ "$fails" = "0" ] || { echo "SLOT_I2493_WIRE=FAIL staged_pins fails=$fails"; return 20; }
  # ---- C. 6-line pin -> wired executor (deterministic replacement from EXEC_BASE)
  if [ ! -f "$EXEC_BASE" ]; then echo "SLOT_I2493_WIRE=FAIL missing_base_exec=$EXEC_BASE"; return 20; fi
  local bsha; bsha=$(plain_sha "$EXEC_BASE")
  if [ "$bsha" != "$BASE_EXEC_SHA" ]; then echo "SLOT_I2493_WIRE=FAIL base_exec_sha got=$bsha want=$BASE_EXEC_SHA"; return 20; fi
  mkdir -p "$(dirname "$EXEC_WIRED")" 2>/dev/null || true
  if ! python3 "$WHITELIST_PY" --emit-wired --base "$EXEC_BASE" --out "$EXEC_WIRED" >/dev/null 2>&1; then
    echo "SLOT_I2493_WIRE=FAIL pin_apply_py"; return 20
  fi
  chmod 755 "$EXEC_WIRED" 2>/dev/null || true
  wsha=$(plain_sha "$EXEC_WIRED")
  if [ "$wsha" != "$WIRED_EXEC_SHA" ]; then echo "SLOT_I2493_WIRE=FAIL wired_exec_sha got=$wsha want=$WIRED_EXEC_SHA"; return 20; fi
  if ! bash -n "$EXEC_WIRED" 2>/dev/null; then echo "SLOT_I2493_WIRE=FAIL wired_exec_bash_n"; return 20; fi
  echo "SLOT_I2493_WIRED_EXEC=$EXEC_WIRED sha=$wsha"

  # ---- D. window-local wrapper copy into STAGE_DIR
  if ! cp -p "$kit/w1r2_collect_alk_guard_wrapper.local_copy.sh" "$STAGE_DIR/w1r2_collect_alk_guard_wrapper.sh" 2>/dev/null; then
    echo "SLOT_I2493_WIRE=FAIL wrapper_copy"; return 20
  fi
  lsha=$(plain_sha "$STAGE_DIR/w1r2_collect_alk_guard_wrapper.sh")
  if [ "$lsha" != "$WRAPPER_LOCAL_SHA" ]; then echo "SLOT_I2493_WIRE=FAIL wrapper_sha got=$lsha want=$WRAPPER_LOCAL_SHA"; return 20; fi
  if ! grep -q '^I1964_EOF_PAFISH_SHA_PIN="e826660909be4411971fa92b888b15fbb04a7fee150e53a8a9e7b3bae1df23cc"$' "$STAGE_DIR/w1r2_collect_alk_guard_wrapper.sh"; then
    echo "SLOT_I2493_WIRE=FAIL wrapper_pin_line"; return 20
  fi
  echo "SLOT_I2493_WRAPPER=$STAGE_DIR/w1r2_collect_alk_guard_wrapper.sh sha=$lsha"

  # ---- E. expected pin-diff whitelist (exactly 4 assertion entries; anything else fail-closed)
  wo=$(python3 "$WHITELIST_PY" --base-exec "$EXEC_BASE" --wired-exec "$EXEC_WIRED" \
        --base-wrapper "$kit/w1r2_collect_alk_guard_wrapper.base.sh" \
        --wired-wrapper "$STAGE_DIR/w1r2_collect_alk_guard_wrapper.sh" 2>&1); wrc2=$?
  WIRE_WHITELIST_OUT="$wo"
  echo "$wo"
  if [ "$wrc2" != "0" ]; then echo "SLOT_I2493_WIRE=FAIL pin_whitelist_rc=$wrc2"; return 20; fi

  EXEC="$EXEC_WIRED"
  SLOT2493_WIRED=1
  echo "SLOT_I2493_STATE=WIRED kit=$kit wired_exec=$EXEC_WIRED sha=$wsha"
  echo "SLOT_I2493_WIRE=PASS"
  return 0
}


i2493_post_gate() { # window-level i2493 (collector r4) post assertions; fail -> POST_FAILS
  local EV="$WIN/evidence" ps req el rawn reqraw q idl rs
  ps="$EV/five_tool/pafish_pre_settle.txt"
  if [ -f "$ps" ]; then
    req=$(grep -aE '^SETTLE_SEC_REQ=' "$ps" | tail -1 | cut -d= -f2- | tr -d '\r')
    el=$(grep -aE '^SETTLE_ELAPSED=' "$ps" | tail -1 | cut -d= -f2- | tr -d '\r')
    if [ "${req:-0}" -ge 60 ] 2>/dev/null; then pcheck i2493_settle_sec_req_ge_60 1 "req=$req elapsed=${el:-?}"
    else pcheck i2493_settle_sec_req_ge_60 0 "got=${req:-MISSING} want>=60"; fi
    if [ "${el:-0}" -ge 60 ] 2>/dev/null; then pcheck i2493_settle_elapsed_ge_60 1 "elapsed=$el"
    else pcheck i2493_settle_elapsed_ge_60 0 "got=${el:-MISSING} want>=60"; fi
  else
    pcheck i2493_pre_settle_file 0 "missing $ps"
  fi
  idl="$EV/five_tool/StateA_idle_pre_pafish.out"
  if [ -s "$idl" ] && grep -aq 'OW15_GUEST_DONE=1' "$idl"; then pcheck i2493_guest_idle_ow15_done 1 "$idl"
  else pcheck i2493_guest_idle_ow15_done 0 "missing/no OW15_GUEST_DONE=1 path=$idl"; fi
  for q in pafish_pre_quiet_pre_idle pafish_pre_quiet_pre_pafish; do
    if [ -s "$EV/five_tool/$q/quiet.txt" ] && grep -aq '^QUIET_RC=0' "$EV/five_tool/$q/quiet.txt"; then
      pcheck "i2493_quiet_gate_$q" 1 "QUIET_RC=0"
    else
      pcheck "i2493_quiet_gate_$q" 0 "missing or QUIET_RC!=0 ($EV/five_tool/$q/quiet.txt)"
    fi
  done
  rs="$EV/five_tool/pafish_raw89_status.txt"
  rawn=""
  if [ -f "$rs" ]; then rawn=$(grep -aE '^PAFISH_RAW_LINES=' "$rs" | tail -1 | cut -d= -f2- | tr -d '\r'); fi
  reqraw="$PAFISH_REQUIRE_RAW89"
  if [ "$reqraw" = "1" ]; then
    if [ "$rawn" = "89" ]; then pcheck i2493_pafish_raw89 1 "PAFISH_RAW_LINES=$rawn (require=1)"
    else pcheck i2493_pafish_raw89 0 "PAFISH_RAW_LINES=${rawn:-MISSING} want=89 (require=1)"; fi
  else
    echo "WINDOW20_POST INFO i2493_pafish_raw89 record_only PAFISH_RAW_LINES=${rawn:-MISSING} PAFISH_REQUIRE_RAW89=0"
  fi
  return 0
}

main() {
  if [ "$ROL" = "1" ]; then
    echo "=== WINDOW20 ROLLBACK (workcopy -> W1R2 508485f5) @ $(date -Is) ==="
    if do_rollback manual; then echo "WINDOW20_RESULT=ROLLBACK_OK"; echo "WINDOW20_EXIT_RC=0"; exit 0; fi
    echo "WINDOW20_RESULT=ROLLBACK_FAILED"; echo "WINDOW20_EXIT_RC=20"; exit 20
  fi

  # ---- i2504: i2493 collector r4 slot (WIRED; dry-run validates kit only, no staging)
  if [ "$SLOT2493_SET" = "1" ]; then
    if [ "$DRY_RUN" = "1" ]; then
      if ! kit_check "$SLOT2493"; then
        echo "WINDOW20_RESULT=FAIL_CLOSED_SLOT_I2493"
        echo "WINDOW20_EXIT_RC=20"
        exit 20
      fi
      SLOT2493_DRYRUN_KIT_OK=1
      echo "SLOT_I2493_STATE=WIRED kit=$SLOT2493 dry_run=1 (staging skipped)"
    else
      if ! wire_i2493; then
        echo "WINDOW20_RESULT=FAIL_CLOSED_SLOT_I2493"
        echo "WINDOW20_EXIT_RC=20"
        exit 20
      fi
    fi
  fi

  if [ "$DRY_RUN" = "1" ]; then
    print_plan
    echo "WINDOW20_RESULT=DRY_RUN_OK"
    echo "WINDOW20_EXIT_RC=0"
    exit 0
  fi

  echo "=== WINDOW20 PRE-GATE @ $(date -Is) ==="
  static_gate
  host_gate
  echo "GATE_TOTAL_FAILS=$GATE_FAILS"
  if [ "$GATE_FAILS" -gt 0 ]; then
    if [ "$WORKCOPY_ROOT_ONLY" = "1" ]; then
      echo "WINDOW20_RESULT=FAIL_CLOSED_WORKCOPY_REQUIRES_ROOT"
      echo "WINDOW20_HINT=workcopy requires root / root-only run (non-root cannot access $WORK); rerun this same command as root (or prefix with: sudo -n) - optional explicit path, no escalation attempted here; zero side effect"
    else
      echo "WINDOW20_RESULT=FAIL_CLOSED_PRECONDITION"
    fi
    echo "WINDOW20_EXIT_RC=20"
    exit 20
  fi
  echo "GATE_PREFLIGHT_VARIANT=$VARIANT"
  echo "WINDOW20_PRECHECK=PASS"

  mkdir -p "$WIN/logs" "$WIN/out" 2>/dev/null || true
  write_slots_manifest

  local -a ea=( --variant "$VARIANT" --win "$WIN" --work "$WORK" --confirm-window
                --interval "$INTERVAL" --budget-min "$BUDGET_MIN"
                --boot-timeout-sec "$BOOT_TIMEOUT_SEC"
                --uptime-wait-max-sec "$UPTIME_WAIT_MAX_SEC" --poll-sec "$POLL_SEC" )
  [ "$SANDBOX" = "1" ] && ea+=( --sandbox-root "$SB" )
  [ "$UPLOAD_TOOLS" = "1" ] && ea+=( --upload-tools )

  local WLOG="$WIN/logs/window20_executor.log"
  echo "WINDOW20_EXECUTOR_START=$(date -Is) cmd=bash $EXEC ${ea[*]}"
  bash "$EXEC" "${ea[@]}" > "$WLOG" 2>&1
  local ex_rc=$?
  cat "$WLOG"
  echo "WINDOW20_EXECUTOR_RC=$ex_rc"

  POST_FAILS=0
  W1_A_PASS_VAL=""
  post_verify
  echo "WINDOW20_POST_TOTAL_FAILS=$POST_FAILS"

  # failed or non-restored -> make sure rollback happened
  local cur; cur=$(root_sha "$WORK/run.sh")
  if [ "$cur" != "$RUNSH_W1R2_SHA" ]; then
    echo "WINDOW20_POST_ROLLBACK_NEEDED=1 cur=$cur"
    do_rollback post || true
    cur=$(root_sha "$WORK/run.sh")
    [ "$cur" = "$RUNSH_W1R2_SHA" ] || POST_FAILS=$((POST_FAILS + 1))
  fi

  if [ "$ex_rc" -ne 0 ] || [ "$POST_FAILS" -gt 0 ]; then
    echo "WINDOW20_RESULT=FAIL_CLOSED"
    echo "WINDOW20_EXIT_RC=20"
    exit 20
  fi
  if [ "$W1_A_PASS_VAL" = "1" ]; then
    echo "WINDOW20_RESULT=PASS"
    echo "WINDOW20_EXIT_RC=0"
    exit 0
  fi
  echo "WINDOW20_RESULT=EVAL_FAIL_RECORDED"
  echo "WINDOW20_EXIT_RC=10"
  exit 10
}

main
