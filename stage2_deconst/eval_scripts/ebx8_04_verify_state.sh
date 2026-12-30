#!/usr/bin/env bash
# i3068 · 04_verify_state.sh — READ-ONLY state verification for the EBX=8 QEMU package.
#   usage: bash 04_verify_state.sh        (as rayai; uses sudo -n only for read-only probes)
# Prints KEY=VALUE lines; never modifies anything (no window, no compile, no WinRM).
set -uo pipefail

D="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC=/var/lib/rayai/data/tasks/10/i1814/work/src/qemu-10.2.1
CPU_C="$SRC/target/i386/cpu.c"
BUILD="$SRC/build"
ANCHOR=/var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64
NEW_DIR=/var/lib/rayai/data/tasks/10/i1814/private_ebx8
NEW_BIN="$NEW_DIR/qemu-system-x86_64"
W=/root/vfio541-work-1815
L=/var/lib/rayai/data/tasks/10/i585-ab

RUNSHA=62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d
XSSHA=88a8ab92128779316587af478d4e4b0651b70ead98b6cc2b595b2df73b868e52
ANCHOR_SHA=1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3
CPU_C_ORIG=db07b2cc4bcb4128b718d5edcd82f421d3da748c584dffef6cc6e38da8423ed8
CPU_C_PATCHED=e1044384724ec9573284fd6b78b957dd20112eb1d65de635540c6e729a378e14

sha() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }

echo "=== i3068 04_verify_state @ $(date -Is) (READ-ONLY) ==="

# ---- window state ----
if sudo -n test -e "$W/GUARD_WINDOW_OPEN" 2>/dev/null; then echo "GUARD_WINDOW_OPEN=PRESENT -> $(sudo -n cat "$W/GUARD_WINDOW_OPEN" 2>/dev/null)"; else echo "GUARD_WINDOW_OPEN=absent"; fi
echo -n "qemu_procs="; pgrep -x qemu-system-x86 2>/dev/null | tr '\n' ' '; echo
echo -n "swtpm_procs="; pgrep -x swtpm 2>/dev/null | tr '\n' ' '; echo
for f in qmp.sock swtpm.sock qemu.pid; do
  if sudo -n test -e "$W/$f" 2>/dev/null; then echo "STALE_OR_LIVE.$f=present"; else echo "STALE_OR_LIVE.$f=absent"; fi
done

# ---- run.sh ----
rs="$(sudo -n sha256sum "$W/run.sh" 2>/dev/null | awk '{print $1}')"
case "$rs" in
  "$RUNSHA") echo "LIVE_RUNSH=$rs STATE=OFFICIAL_62a7c46f" ;;
  "$XSSHA")  echo "LIVE_RUNSH=$rs STATE=XS_CAND_88a8ab92 (xsave window i3067 open/not restored)" ;;
  *)         echo "LIVE_RUNSH=$rs STATE=OTHER_OR_UNREADABLE" ;;
esac

# ---- anchor + new binary ----
echo "ANCHOR=$ANCHOR"
echo "ANCHOR_SHA=$(sha "$ANCHOR") ANCHOR_SIZE=$(stat -c '%s' "$ANCHOR" 2>/dev/null) ANCHOR_OK=$([ "$(sha "$ANCHOR")" = "$ANCHOR_SHA" ] && echo YES || echo NO)"
if [ -e "$NEW_BIN" ]; then
  echo "NEW_BIN=$NEW_BIN"
  echo "NEW_BIN_SHA=$(sha "$NEW_BIN") NEW_BIN_SIZE=$(stat -c '%s' "$NEW_BIN")"
else
  echo "NEW_BIN=$NEW_BIN NEW_BIN=ABSENT (build not run yet)"
fi
if [ -f "$D/BUILD_RECORD.txt" ]; then
  echo "--- BUILD_RECORD.txt ---"
  sed 's/^/  /' "$D/BUILD_RECORD.txt"
else
  echo "BUILD_RECORD.txt=ABSENT"
fi
if [ -f "$D/REVERT_RECORD.txt" ]; then
  echo "--- REVERT_RECORD.txt ---"
  sed 's/^/  /' "$D/REVERT_RECORD.txt"
fi

# ---- source tree ----
cs="$(sha "$CPU_C")"
case "$cs" in
  "$CPU_C_ORIG")    echo "CPU_C_SHA=$cs STATE=PRISTINE_ORIGINAL" ;;
  "$CPU_C_PATCHED") echo "CPU_C_SHA=$cs STATE=PATCHED_EBX8" ;;
  *)                echo "CPU_C_SHA=$cs STATE=UNKNOWN" ;;
esac
echo "CPU_C_BACKUPS=$(ls -1 "$SRC"/target/i386/cpu.c.bak_pre_ebx8_* 2>/dev/null | wc -l) count"
echo "BUILD_BIN_SHA=$(sha "$BUILD/qemu-system-x86_64") BUILD_BIN_SIZE=$(stat -c '%s' "$BUILD/qemu-system-x86_64" 2>/dev/null)"
echo "BUILD_BIN_EQUALS_ANCHOR=$([ "$(sha "$BUILD/qemu-system-x86_64")" = "$ANCHOR_SHA" ] && echo YES || echo NO)"

# ---- baseline (must NOT contain the private QEMU) ----
bq="$(sudo -n grep -c 'i1814/private' "$W/baseline/original.sha256" 2>/dev/null)"
echo "BASELINE_PRIVATE_QEMU_LINES=${bq:-0} (expect 0)"
( cd / && sudo -n sha256sum -c --quiet "$W/baseline/original.sha256" >/dev/null 2>&1 && echo "BASELINE_CHECK=OK" || echo "BASELINE_CHECK=FAIL" )

# ---- kvm ----
echo "KVM_SV=$(cat /sys/module/kvm_intel/srcversion 2>/dev/null)"
echo "KOZST_SHA=$(sha /lib/modules/7.0.0-48-generic/kernel/arch/x86/kvm/kvm-intel.ko.zst)"
for p in nohv_tf_dbfix nohv_locky_B nohv_locky_SLOPE nohv_locky_MIN nohv_locky_FLOOR; do
  echo "PARAM.$p=$(cat /sys/module/kvm_intel/parameters/$p 2>/dev/null)"
done

# ---- locks / vfio / ports / disk ----
for f in "$L/window.lock" "$L/measure.lock"; do
  flock -n "$f" -c "echo LOCK_FREE $f" 2>/dev/null || echo "LOCK_BUSY $f"
done
echo "VFIO_GROUP46_COUNT=$(ls -1 /sys/kernel/iommu_groups/46/devices/ 2>/dev/null | wc -l)"
for f in 0 1 2 3; do
  p=/sys/bus/pci/devices/0000:03:00.$f
  echo "VFIO.03:00.$f.driver=$(basename "$(readlink -f "$p/driver" 2>/dev/null)" 2>/dev/null)"
done
if ss -lntH 2>/dev/null | grep -Eq ':(5901|33389|45987)\b'; then echo "VM_PORTS=LISTENING"; else echo "VM_PORTS=NOT_LISTENING"; fi
echo "DISK_AVAIL_BYTES=$(df --output=avail -B1 / | tail -1 | tr -d ' ')"

# ---- sudo env_reset demonstration (why export must be inside the root script) ----
echo "SUDO_ENV_STRIP_QEMU_BIN_LINES=$(QEMU_BIN=/x QEMU_BIN_SHA256=deadbeef sudo -n env 2>/dev/null | grep -c '^QEMU_BIN') (expect 0 -> env_reset strips caller env)"
echo "WATCHDOG_SCRIPT=$([ -f /var/lib/rayai/data/tasks/10/i2690/watchdog/window23_wallclock_watchdog.sh ] && echo present || echo MISSING)"
echo "=== VERIFY_STATE_DONE ==="
