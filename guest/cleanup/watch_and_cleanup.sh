#!/usr/bin/env bash
# watch_and_cleanup.sh - i1865 O-W1-D: poll for guest availability and execute the
# Enum\SCSI stale-subkey cleanup once per VM session while NOT in CB-bisect phase.
#
# Session key = qemu pid + /proc/<pid>/stat starttime (field 22).
# Skip rules (no action):
#   - no qemu-system-x86 process, or 127.0.0.1:45987 not listening
#   - `w1r2_cb_bisect` process running (CB rows recreate the workcopy -> changes lost)
#   - session already handled OK (or failed twice)
# Control: create STOP_WATCH file (../STOP_WATCH) to stop; MAX_SECS total budget.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG="$HERE/../logs/watch.log"
STOPFILE="$HERE/../STOP_WATCH"
EVDIR="$HERE/../evidence"
MAX_SECS="${MAX_SECS:-3600}"
POLL="${POLL:-10}"
mkdir -p "$(dirname "$LOG")" "$EVDIR"
declare -A DONE
declare -A FAILS

end=$(( $(date +%s) + MAX_SECS ))
echo "[$(date -Is)] WATCHER_START max=${MAX_SECS}s poll=${POLL}s pid=$$" >> "$LOG"
while [ "$(date +%s)" -lt "$end" ]; do
  if [ -f "$STOPFILE" ]; then
    echo "[$(date -Is)] STOPFILE seen -> exit" >> "$LOG"
    break
  fi
  pid="$(pgrep -x qemu-system-x86 | head -1 || true)"
  if [ -z "$pid" ]; then sleep "$POLL"; continue; fi
  st="$(awk '{print $22}' "/proc/$pid/stat" 2>/dev/null || echo 0)"
  sess="${pid}:${st}"
  if [ -n "${DONE[$sess]:-}" ]; then sleep "$POLL"; continue; fi
  if ! timeout 2 bash -c 'exec 3<>/dev/tcp/127.0.0.1/45987' 2>/dev/null; then
    sleep "$POLL"; continue
  fi
  if pgrep -f 'w1r2_cb_bisect' >/dev/null 2>&1; then
    # only log once per session
    if [ -z "${FAILS[skip:$sess]:-}" ]; then
      echo "[$(date -Is)] GUEST_UP session=$sess but BISECT_PHASE -> skip" >> "$LOG"
      FAILS["skip:$sess"]=1
    fi
    sleep "$POLL"; continue
  fi
  echo "[$(date -Is)] GUEST_UP session=$sess -> run cleanup (attempt $(( ${FAILS[$sess]:-0} + 1 )))" >> "$LOG"
  out="$(bash "$HERE/run_enum_cleanup.sh" --out "$EVDIR" --tag "sess-${pid}-${st}" 2>&1)"
  rc=$?
  echo "[$(date -Is)] RUN_DONE rc=$rc session=$sess" >> "$LOG"
  printf '%s\n' "$out" | tail -25 >> "$LOG"
  if [ "$rc" -eq 0 ]; then
    DONE[$sess]=1
    echo "[$(date -Is)] SESSION_OK session=$sess" >> "$LOG"
  elif [ "$rc" -eq 30 ] || [ "$rc" -eq 31 ]; then
    sleep "$POLL"
  else
    FAILS[$sess]=$(( ${FAILS[$sess]:-0} + 1 ))
    if [ "${FAILS[$sess]}" -ge 2 ]; then
      DONE[$sess]=1
      echo "[$(date -Is)] SESSION_GIVEUP session=$sess fails=${FAILS[$sess]}" >> "$LOG"
    fi
    sleep 30
  fi
  sleep 3
done
echo "[$(date -Is)] WATCHER_END" >> "$LOG"
