#!/bin/bash
# i3068 · 03_open_window_ebx8_root.sh — ROOT-only single-window wrapper that starts the
# OFFICIAL run.sh (sha 62a7c46f, unmodified) with the EBX=8 private QEMU via env override.
#
#   usage: sudo -n bash 03_open_window_ebx8_root.sh [win_dir] [wall_min]
#     win_dir  default: /var/lib/rayai/data/tasks/11/i3068/win
#     wall_min default: 50
#
# 设计（依据 fact 3066 / i3027 闸门结论）：
#   * 官方 run.sh 62a7c46f 的 L31-36 / L69-70 用 ${QEMU_BIN:-默认锚点} + ${QEMU_BIN_SHA256:-1007a416…}
#     做 fail-closed 校验，env 可覆盖；run.sh 本身一字不改（不重导 run.sh sha pin）。
#   * sudo 的 env_reset 会剥掉 caller 的 QEMU_BIN/QEMU_BIN_SHA256（实测 0 命中），
#     所以必须在【root 上下文、本脚本内】 export QEMU_BIN/QEMU_BIN_SHA256。
#   * 新二进制放 NEW 目录 /var/lib/rayai/data/tasks/10/i1814/private_ebx8/qemu-system-x86_64
#     （保 basename），锚点 1007a416… 不被覆盖/不改。
#   * 不启第二窗：GUARD/qemu/swtpm/stale sock 任一在位 → 拒绝。起窗后核对
#     /proc/<qemu_pid>/exe 确实指向新二进制（独立复核 env 覆盖真的生效）。
#   * 起窗后立即 arm wallclock watchdog（与 i3067 同款：--fast-grace-min 12 --fast-probe-fails 8）。
#   * 不改 kvm 模块/参数/门限/guest；单变量 = 仅 QEMU_BIN + QEMU_BIN_SHA256。
set -uo pipefail

D="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
W=/root/vfio541-work-1815
WIN="${1:-$D/win}"
WALL_MIN="${2:-50}"

RUNSHA=62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d   # official run.sh (unchanged)
ANCHOR=/var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64
ANCHOR_SHA=1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3
EXPECT_NEW_BIN=/var/lib/rayai/data/tasks/10/i1814/private_ebx8/qemu-system-x86_64
REC="$D/BUILD_RECORD.txt"
CLAMPFIX_SV=65844268154C8CDC0768CF5
KOZST_SHA=f7ea9fac7109fc32626bb42a6868305cc27d064fc4595c0c13dce79719a66621
K=/lib/modules/7.0.0-48-generic/kernel/arch/x86/kvm
WATCHDOG=/var/lib/rayai/data/tasks/10/i2690/watchdog/window23_wallclock_watchdog.sh

die() { echo "ERROR: $*" >&2; exit 20; }
log() { echo "[$(date -Is)] $*"; }
sha() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }

[ "$(id -u)" = "0" ] || die "must run as root: sudo -n bash $0"

echo "=================================================================="
echo " i3068 · 03_open_window_ebx8_root.sh  @ $(date -Is)"
echo " W=$W  WIN=$WIN  WALL_MIN=$WALL_MIN"
echo "=================================================================="

# ------------------------------------------------------- read BUILD_RECORD (fail-closed)
[ -f "$REC" ] || die "BUILD_RECORD missing: $REC — run 01_build_private_qemu_ebx8.sh first"
NEW_BIN="$(sed -n 's/^NEW_QEMU_BIN=//p' "$REC" | tail -1)"
NEW_SHA="$(sed -n 's/^NEW_QEMU_SHA256=//p' "$REC" | tail -1)"
REC_TS="$(sed -n 's/^TS=//p' "$REC" | tail -1)"
echo "BUILD_RECORD: ts=$REC_TS new_bin=$NEW_BIN new_sha=$NEW_SHA"
[ -n "$NEW_BIN" ] && [ -n "$NEW_SHA" ] || die "BUILD_RECORD missing NEW_QEMU_BIN/NEW_QEMU_SHA256"
echo "$NEW_SHA" | grep -Eq '^[0-9a-f]{64}$' || die "NEW_QEMU_SHA256 is not a 64-hex string: '$NEW_SHA'"
[ "$NEW_BIN" = "$EXPECT_NEW_BIN" ] || die "NEW_QEMU_BIN ($NEW_BIN) != expected $EXPECT_NEW_BIN (new dir, basename qemu-system-x86_64)"
[ "$(basename "$NEW_BIN")" = "qemu-system-x86_64" ] || die "NEW_QEMU_BIN basename must be qemu-system-x86_64"
[ "$NEW_BIN" != "$ANCHOR" ] || die "NEW_QEMU_BIN equals anchor — refusing"
[ -x "$NEW_BIN" ] || die "NEW_QEMU_BIN missing/not executable: $NEW_BIN (run 01_build_private_qemu_ebx8.sh)"
[ "$(sha "$NEW_BIN")" = "$NEW_SHA" ] || die "NEW_QEMU_BIN sha mismatch: $(sha "$NEW_BIN") != $NEW_SHA (BUILD_RECORD stale?)"
[ "$NEW_SHA" != "$ANCHOR_SHA" ] || die "NEW_QEMU_SHA256 equals anchor sha — build did not change anything"

# -------------------------------------------------------------- window preconditions
log "preconditions"
[ "$(sha "$W/run.sh")" = "$RUNSHA" ] || die "run.sh sha mismatch: $(sha "$W/run.sh") (expect OFFICIAL $RUNSHA; if 88a8ab92 xsave window is open/not restored: close it and run i3024/04_restore_official_runsh_root.sh)"
pgrep -x qemu-system-x86 >/dev/null && die "qemu already running - single window rule"
pgrep -x swtpm >/dev/null && die "swtpm already running"
[ ! -e "$W/GUARD_WINDOW_OPEN" ] || die "GUARD_WINDOW_OPEN already exists"
for f in qmp.sock swtpm.sock qemu.pid; do [ ! -e "$W/$f" ] || die "stale $f exists - inspect first"; done
[ "$(cat /sys/module/kvm_intel/srcversion 2>/dev/null)" = "$CLAMPFIX_SV" ] || die "live kvm_intel sv != clampfix: $(cat /sys/module/kvm_intel/srcversion 2>/dev/null)"
[ "$(sha "$K/kvm-intel.ko.zst")" = "$KOZST_SHA" ] || die "live kvm-intel.ko.zst sha mismatch: $(sha "$K/kvm-intel.ko.zst")"
[ "$(cat /sys/module/kvm_intel/parameters/nohv_tf_dbfix)" = "1" ] || die "nohv_tf_dbfix != 1"
[ "$(cat /sys/module/kvm_intel/parameters/nohv_locky_B)" = "3000" ] || die "nohv_locky_B != 3000"
[ "$(cat /sys/module/kvm_intel/parameters/nohv_locky_SLOPE)" = "200" ] || die "nohv_locky_SLOPE != 200"
[ "$(cat /sys/module/kvm_intel/parameters/nohv_locky_MIN)" = "2300" ] || die "nohv_locky_MIN != 2300"
[ "$(cat /sys/module/kvm_intel/parameters/nohv_locky_FLOOR)" = "5000" ] || die "nohv_locky_FLOOR != 5000"
( cd / && sha256sum -c --quiet "$W/baseline/original.sha256" ) || die "baseline sha256sum -c FAILED"
[ "$(sha "$ANCHOR")" = "$ANCHOR_SHA" ] || die "anchor sha changed: $(sha "$ANCHOR")"
[ "$(ls -1 /sys/kernel/iommu_groups/46/devices/ | wc -l)" = "4" ] || die "vfio group 46 devices != 4"
for f in 0 1 2 3; do
  p=/sys/bus/pci/devices/0000:03:00.$f
  [ "$(basename "$(readlink -f "$p/driver")")" = "vfio-pci" ] || die "03:00.$f not vfio-pci"
done
if ss -lntH | grep -Eq ':(5901|33389|45987)\b'; then die "port busy (5901/33389/45987)"; fi
[ "$(df --output=avail -B1 "$W" | tail -1)" -gt 12884901888 ] || die "free space <= 12GiB"
[ -f "$WATCHDOG" ] || die "watchdog script missing: $WATCHDOG"

# -------------------------------------- EXPORT the override IN THE ROOT CONTEXT (key step)
export QEMU_BIN="$NEW_BIN"
export QEMU_BIN_SHA256="$NEW_SHA"
log "export QEMU_BIN=$QEMU_BIN"
log "export QEMU_BIN_SHA256=$QEMU_BIN_SHA256"
ENV_HITS="$(env | grep -c '^QEMU_BIN')"
log "env QEMU_BIN* lines=$ENV_HITS (expect 2)"
[ "$ENV_HITS" -ge 2 ] || die "QEMU_BIN/QEMU_BIN_SHA256 not exported in this shell"

mkdir -p "$WIN/logs" || die "mkdir $WIN"
log "write guard marker (root 0600, token)"
install -o root -g root -m 0600 /dev/null "$W/GUARD_WINDOW_OPEN" || die "create guard"
printf 'VFIO541_WORK_WINDOW_OPEN=owner\n' > "$W/GUARD_WINDOW_OPEN" || die "write guard token"
ls -la "$W/GUARD_WINDOW_OPEN"

log "launch run.sh (OFFICIAL 62a7c46f) via setsid nohup with env QEMU_BIN override"
cd "$W" || die "cd $W"
setsid nohup env QEMU_BIN="$QEMU_BIN" QEMU_BIN_SHA256="$QEMU_BIN_SHA256" \
  bash run.sh > "$WIN/run_sh_start.log" 2>&1 < /dev/null &
sleep 10
echo "--- run.sh start log ---"; tail -20 "$WIN/run_sh_start.log" 2>/dev/null || true
ls -la "$W/qemu.pid" "$W/qmp.sock" "$W/GUARD_WINDOW_OPEN" 2>&1 || true
pgrep -a qemu-system-x86 | cut -c1-200 || true
pgrep -a swtpm | cut -c1-160 || true
if [ ! -s "$W/qemu.pid" ] || [ ! -S "$W/qmp.sock" ]; then
  echo "ERROR: qemu.pid/qmp.sock not ready - check $WIN/run_sh_start.log (guard 留在位，watchdog 未 arm；operator 按 R6 收窗)" >&2
  exit 21
fi
QPID="$(cat "$W/qemu.pid" 2>/dev/null)"

# ------------------------------------------------------------- arm wallclock watchdog
log "arm wallclock watchdog (wall_min=$WALL_MIN grace=12min fails=8)"
SE=$(date +%s)
echo "start_epoch=$SE" > "$WIN/watchdog_start.txt"
setsid nohup bash "$WATCHDOG" \
  --work "$W" --win "$WIN" --wall-min "$WALL_MIN" --start-epoch "$SE" \
  --fast-log-stale-min 0 --fast-grace-min 12 --fast-probe-fails 8 \
  > "$WIN/watchdog_out.log" 2>&1 < /dev/null &
sleep 2
head -5 "$WIN/watchdog_out.log" 2>/dev/null || true
pgrep -af window23_wallclock | head -3 || true

# ----------------------------------------- independent verification of the env override
QEXE="$(readlink -f "/proc/$QPID/exe" 2>/dev/null || true)"
NEW_REAL="$(readlink -f "$NEW_BIN" 2>/dev/null || true)"
QEXE_SHA=""
[ -r "/proc/$QPID/exe" ] && QEXE_SHA="$(sha256sum "/proc/$QPID/exe" 2>/dev/null | awk '{print $1}' || true)"
EXE_OK="NO"
[ "$QEXE" = "$NEW_REAL" ] && EXE_OK="YES"

{
  echo "ts=$(date -Is)"
  echo "qemu_pid=$QPID"
  echo "guard=$(cat "$W/GUARD_WINDOW_OPEN" 2>/dev/null)"
  echo "run_sh_sha=$(sha "$W/run.sh")"
  echo "new_qemu_bin=$NEW_BIN"
  echo "new_qemu_sha256=$NEW_SHA"
  echo "qemu_proc_exe=$QEXE"
  echo "qemu_proc_exe_sha256=$QEXE_SHA"
  echo "qemu_exe_is_new_binary=$EXE_OK"
  echo "anchor_sha=$(sha "$ANCHOR")"
  echo "kvm_intel_sv=$(cat /sys/module/kvm_intel/srcversion 2>/dev/null)"
  echo "watchdog_start_epoch=$SE"
  echo "wall_min=$WALL_MIN"
  echo "cmdline_smp=$(tr '\0' ' ' < /proc/$QPID/cmdline 2>/dev/null | grep -o -- '-smp [^ ]*' | head -1)"
  echo "cmdline_m=$(tr '\0' ' ' < /proc/$QPID/cmdline 2>/dev/null | grep -o -- '-m [^ ]*' | head -1)"
  echo "cmdline_cpu_level=$(tr '\0' ' ' < /proc/$QPID/cmdline 2>/dev/null | grep -o -- 'level=[0-9]*' | head -1)"
  echo "cmdline_xsave=$(tr '\0' ' ' < /proc/$QPID/cmdline 2>/dev/null | grep -o -- '+xsave' | head -1)"
} | tee "$WIN/window_open_state.txt"

if [ "$EXE_OK" != "YES" ]; then
  echo "FAIL_EXE_MISMATCH: /proc/$QPID/exe = '$QEXE' != new binary '$NEW_REAL' — env override did NOT take effect." >&2
  echo "Do NOT run window tests. Watchdog is armed (wall_min=$WALL_MIN) and will close the window; or close per R6." >&2
  exit 22
fi
echo "WINDOW_OPEN_OK qemu_exe=$QEXE sha=$QEXE_SHA"
exit 0
