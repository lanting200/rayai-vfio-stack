#!/bin/bash
# i3014  NON-APPLIED  host-side helper (does NOT modify run.sh)
#
# Purpose: pin the QEMU vCPU threads of guest CPUs 0..7 (the 8 CPUs that
# r3_multicore_cpuid_contention affinitizes its 8 worker threads to) onto
# 8 distinct host physical cores, so the 256-CPUID windows are not hit by
# SMT sibling sharing or CFS housekeeping preemption.
#
# Host topology assumed (verified 2026-12-30 on this host):
#   Xeon E5-2673 v4, 20 cores / 40 threads; SMT siblings are (i, i+20).
#   host CPUs 0..7 -> core_ids 0,1,2,3,4,8,9,10 (all distinct physical cores)
#   host CPUs 20..27 are the siblings, left free for host housekeeping.
#
# Guest vCPU thread names (QEMU 10.2.1 accel/kvm/kvm-accel-ops.c:71):
#   "CPU <n>/KVM"   -> /proc/<qemu_pid>/task/<tid>/comm
#
# Usage:
#   ./04_host_pin_vcpu0_7_i3014.sh --check [QEMU_PID_OR_PIDFILE]
#   ./04_host_pin_vcpu0_7_i3014.sh --apply [--renice -5] [QEMU_PID_OR_PIDFILE]
# Default pidfile: /root/vfio541-work-1815/qemu.pid
# --apply needs root (taskset -pc / renice on root-owned qemu threads).
# Revert: ./04_host_pin_vcpu0_7_i3014.sh --unpin  (restore all-CPU affinity
# for CPU 0..7 threads, renice back to 0).
set -u

MODE="--check"
RENICE_NICE=""
PIDARG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --check|--apply|--unpin) MODE="$1"; shift ;;
    --renice) RENICE_NICE="$2"; shift 2 ;;
    *) PIDARG="$1"; shift ;;
  esac
done
PIDFILE="${PIDARG:-/root/vfio541-work-1815/qemu.pid}"
if [[ -r "$PIDFILE" && "$PIDFILE" =~ \.pid$ ]]; then
  QPID="$(cat "$PIDFILE" 2>/dev/null)"
else
  QPID="$PIDFILE"
fi
[[ "$QPID" =~ ^[0-9]+$ ]] || { echo "no qemu pid ($QPID)" >&2; exit 2; }
[[ -d "/proc/$QPID/task" ]] || { echo "qemu pid $QPID not running" >&2; exit 2; }

echo "== qemu pid $QPID comm=$(cat /proc/$QPID/comm 2>/dev/null) =="
echo "== host topology of candidate pin targets (host cpu: core_id siblings) =="
for n in 0 1 2 3 4 5 6 7; do
  if [[ -r /sys/devices/system/cpu/cpu$n/topology/core_id ]]; then
    echo "  host$n : core=$(cat /sys/devices/system/cpu/cpu$n/topology/core_id) siblings=$(cat /sys/devices/system/cpu/cpu$n/topology/thread_siblings_list)"
  else
    echo "  host$n : MISSING (host cpu count $(nproc))"
  fi
done
echo "== vCPU threads of guest CPUs 0..7 =="
declare -A TID
for n in 0 1 2 3 4 5 6 7; do
  tids=""
  for t in /proc/"$QPID"/task/*; do
    [[ -r "$t/comm" ]] || continue
    if [[ "$(cat "$t/comm" 2>/dev/null)" == "CPU $n/KVM" ]]; then
      tids="$tids ${t##*/}"
    fi
  done
  TID[$n]="$tids"
  echo "  guest CPU $n : tids=[${tids# }]  current_affinity=[$(for t in $tids; do taskset -pc "$t" 2>/dev/null | sed 's/.*: //'; done | tr '\n' ';')]"
done

if [[ "$MODE" == "--check" ]]; then
  echo "check only (no change). use --apply to pin."
  exit 0
fi

if [[ "$MODE" == "--unpin" ]]; then
  for n in 0 1 2 3 4 5 6 7; do
    for t in ${TID[$n]}; do
      taskset -pc "0-$(( $(nproc) - 1 ))" "$t" >/dev/null 2>&1 || true
      renice -n 0 -p "$t" >/dev/null 2>&1 || true
    done
  done
  echo "== unpinned guest CPU 0..7 vCPU threads =="
  exit 0
fi

# --apply
rc=0
for n in 0 1 2 3 4 5 6 7; do
  if [[ -z "${TID[$n]}" ]]; then
    echo "WARN: no thread named 'CPU $n/KVM' found" >&2; rc=1; continue
  fi
  for t in ${TID[$n]}; do
    taskset -pc "$n" "$t" >/dev/null 2>&1 || { echo "WARN: taskset failed for tid $t" >&2; rc=1; }
    if [[ -n "$RENICE_NICE" ]]; then
      renice -n "$RENICE_NICE" -p "$t" >/dev/null 2>&1 || true
    fi
  done
done
echo "== readback after --apply =="
for n in 0 1 2 3 4 5 6 7; do
  for t in ${TID[$n]}; do
    echo "  guest CPU $n tid $t affinity=[$(taskset -pc "$t" 2>/dev/null | sed 's/.*: //')] nice=$(ps -o nice= -p "$t" 2>/dev/null | tr -d ' ')"
  done
done
exit $rc
