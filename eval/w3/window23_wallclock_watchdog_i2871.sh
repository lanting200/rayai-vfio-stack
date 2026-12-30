#!/usr/bin/env bash
# =============================================================================
# window23_wallclock_watchdog.sh — i2690 out-of-band ROOT wall-clock watchdog
#                                 (NON-APPLIED, zero-window static package)
#
# WHY (operator 22:10 CST instruction, fact 2685):
#   window22 (candidate E) hung ~3h because window-side guards (i2645/i2657
#   wait_uptime_quiet budget_step, i2648 CPU-Z bounded / WinRM probe) all live
#   INSIDE the executor chain and did not fire.  This is the OUT-OF-BAND hard
#   guarantee: an independent setsid root daemon whose wall clock starts at
#   window open (GUARD_WINDOW_OPEN) and which, at the deadline (default
#   90 min, configurable), UNCONDITIONALLY fail-closed closes the window:
#
#     TERM whole chain (executor / chain / run.sh + descendants)
#       -> after 5s TERM qemu/swtpm
#       -> clear <work>/GUARD_WINDOW_OPEN
#       -> verify: double locks FREE / ports loopback-only / vfio 4x present
#                  / no residual processes / guard absent
#       -> write close log + exit code
#
#   Fast path for "guest unresponsive": after --fast-grace-min, either
#     (a) WinRM /wsman reachability probe over loopback hostfwd 45987 fails
#         --fast-probe-fails consecutive times (each bounded by timeout), OR
#     (b) executor log mtime stale >= --fast-log-stale-min while the executor
#         pid is still alive
#   -> close early using the same hard close sequence.
#
# INDEPENDENCE: reads NO executor internal state and NO chain variables.
#   Only: wall clock, /proc (pids/cmdline/cwd), workcopy GUARD marker file,
#   qemu.pid, the executor log file MTIME (not content), loopback port state
#   (ss), /proc/locks (lock inodes), sysfs vfio state.  Zero hunks against
#   the i2633/i2645/i2648/i2672/i2678 chain tree: this is a NEW standalone
#   file, never patched into the w23 tree.  Compatible with (and independent
#   of) the i2672 full robustness stack and i2678 source-anchor fix package.
#
# EXIT CODES (recorded as WATCHDOG_EXIT_RC):
#   0   window ended normally before deadline (or no window appeared) — NO kill
#   10  watchdog ENFORCED close and all post-conditions PASS
#   20  fail-closed: enforced close but post-condition FAILED / misuse
#   2   arg error / not root / red-line path refused (zero side effect)
#
# RED LINES (hard-coded refusals + static verify):
#   * never touches /root/vfio541-native | /root/vfio541-native.bak-*
#   * never touches /home/win11-vm/win11.qcow2 or vfio-pci bindings
#   * never writes sysfs, never loads modules, never compiles, never kprobes
#   * never changes any evaluator threshold / expectation / -vmx gate / quiet
#     criterion (it does not read/write any of them)
#   * refuses to run as non-root (live mode); --sandbox-root is TEST ONLY
# =============================================================================
set -uo pipefail

WALL_MIN=90
WALL_SEC=""
POLL_SEC=10
FAST_PROBE_FAILS=6
FAST_PROBE_INTERVAL=60
FAST_PROBE_TMO=8
FAST_LOG_STALE_MIN=25
FAST_LOG_STALE_SEC=""
FAST_GRACE_MIN=12
FAST_GRACE_SEC=""
TERM_QEMU_DELAY=5
HARD_KILL_AFTER=15
AWAIT_WINDOW=600
LOCKS_DIR="/var/lib/rayai/data/tasks/10/i585-ab"
PORTS="5901 33389 45987 5985 3389"
WINRM_PORT=45987
WORK="/root/vfio541-work-1815"
WIN=""
EXEC_LOG=""
CLOSE_LOG=""
SUMMARY_FILE=""
PROBE_CMD=""
START_EPOCH=""
SANDBOX=""
PLAN=0

usage() {
  cat <<'U'
window23_wallclock_watchdog.sh — i2690 out-of-band root wall-clock watchdog (NON-APPLIED)

  --work DIR                 workcopy dir (default /root/vfio541-work-1815)
  --win DIR                  window evidence dir (required; logs go to <win>/logs)
  --executor-log FILE        executor log path (default <win>/logs/window20_executor.log)
  --wall-min N               wall-clock hard cap from window open (default 90)
  --poll-sec N               main loop poll (default 10)
  --fast-probe-fails N       consecutive WinRM probe fails to trigger (default 6)
  --fast-probe-interval-sec N probe interval (default 60)
  --fast-probe-timeout-sec N probe timeout (default 8)
  --fast-log-stale-min N     executor-log mtime stale trigger while pid alive
                             (default 25; 0 = disabled)
  --fast-grace-min N         arm fast path only after this many minutes (default 12)
  --term-qemu-delay-sec N    wait after TERM chain before TERM qemu/swtpm (default 5)
  --hard-kill-after-sec N    SIGKILL escalation wait after TERM (default 15)
  --await-window-sec N       wait for GUARD/chain to appear (default 600)
  --locks-dir DIR            lock files dir (default tasks/10/i585-ab)
  --ports "P1 P2 ..."        the 5 monitored ports (default 5901 33389 45987 5985 3389)
  --winrm-port N             WinRM loopback hostfwd port for probe (default 45987)
  --probe-cmd CMD            override probe (rc0=responding); default built-in
                             HTTP GET /wsman over 127.0.0.1:<winrm-port>
  --start-epoch N            override window-start epoch (default: GUARD mtime/now)
  --close-log FILE           close log (default <win>/logs/watchdog_close.log)
  --summary-file FILE        summary kv file (default <win>/logs/watchdog_close_summary.txt)
  --wall-sec N               TEST override of --wall-min (seconds)
  --fast-grace-sec N         TEST override of --fast-grace-min (seconds)
  --fast-log-stale-sec N     TEST override of --fast-log-stale-min (seconds)
  --sandbox-root DIR         TEST ONLY mock sandbox (no host probes/kills)
  --plan                     print plan and exit 0 (zero side effect)
  -h|--help
U
}

while [ $# -gt 0 ]; do
  case "$1" in
    --work) WORK="${2:-}"; shift 2 ;;
    --win) WIN="${2:-}"; shift 2 ;;
    --executor-log) EXEC_LOG="${2:-}"; shift 2 ;;
    --wall-min) WALL_MIN="${2:-}"; shift 2 ;;
    --poll-sec) POLL_SEC="${2:-}"; shift 2 ;;
    --fast-probe-fails) FAST_PROBE_FAILS="${2:-}"; shift 2 ;;
    --fast-probe-interval-sec) FAST_PROBE_INTERVAL="${2:-}"; shift 2 ;;
    --fast-probe-timeout-sec) FAST_PROBE_TMO="${2:-}"; shift 2 ;;
    --fast-log-stale-min) FAST_LOG_STALE_MIN="${2:-}"; shift 2 ;;
    --fast-grace-min) FAST_GRACE_MIN="${2:-}"; shift 2 ;;
    --term-qemu-delay-sec) TERM_QEMU_DELAY="${2:-}"; shift 2 ;;
    --hard-kill-after-sec) HARD_KILL_AFTER="${2:-}"; shift 2 ;;
    --await-window-sec) AWAIT_WINDOW="${2:-}"; shift 2 ;;
    --locks-dir) LOCKS_DIR="${2:-}"; shift 2 ;;
    --ports) PORTS="${2:-}"; shift 2 ;;
    --winrm-port) WINRM_PORT="${2:-}"; shift 2 ;;
    --probe-cmd) PROBE_CMD="${2:-}"; shift 2 ;;
    --start-epoch) START_EPOCH="${2:-}"; shift 2 ;;
    --close-log) CLOSE_LOG="${2:-}"; shift 2 ;;
    --summary-file) SUMMARY_FILE="${2:-}"; shift 2 ;;
    --wall-sec) WALL_SEC="${2:-}"; shift 2 ;;
    --fast-grace-sec) FAST_GRACE_SEC="${2:-}"; shift 2 ;;
    --fast-log-stale-sec) FAST_LOG_STALE_SEC="${2:-}"; shift 2 ;;
    --sandbox-root) SANDBOX="${2:-}"; shift 2 ;;
    --plan) PLAN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "ERR: unknown arg $1" >&2; exit 2 ;;
  esac
done

# ---- numeric validation (fail-closed, zero side effect) ----
numfail=0
for v in WALL_MIN POLL_SEC FAST_PROBE_FAILS FAST_PROBE_INTERVAL FAST_PROBE_TMO \
         FAST_LOG_STALE_MIN FAST_GRACE_MIN TERM_QEMU_DELAY HARD_KILL_AFTER \
         AWAIT_WINDOW WINRM_PORT; do
  case "${!v}" in ''|*[!0-9]*) echo "ERR: nonnumeric $v=${!v}" >&2; numfail=1 ;; esac
done
for v in WALL_SEC FAST_LOG_STALE_SEC FAST_GRACE_SEC; do
  case "${!v}" in ''|*[!0-9]*) [ -n "${!v}" ] && { echo "ERR: nonnumeric $v=${!v}" >&2; numfail=1; } ;; esac
done
[ "$POLL_SEC" -ge 1 ] 2>/dev/null || { echo "ERR: --poll-sec must be >=1" >&2; numfail=1; }
[ "$FAST_PROBE_FAILS" -ge 1 ] 2>/dev/null || { echo "ERR: --fast-probe-fails must be >=1" >&2; numfail=1; }
[ "$FAST_PROBE_INTERVAL" -ge 1 ] 2>/dev/null || { echo "ERR: --fast-probe-interval-sec must be >=1" >&2; numfail=1; }
[ "$numfail" = "0" ] || exit 2

WALL_SECONDS="${WALL_SEC:-$((WALL_MIN * 60))}"
FAST_GRACE_SECONDS="${FAST_GRACE_SEC:-$((FAST_GRACE_MIN * 60))}"
FAST_LOG_STALE_SECONDS="${FAST_LOG_STALE_SEC:-$((FAST_LOG_STALE_MIN * 60))}"

if [ -n "$SANDBOX" ]; then
  # TEST ONLY: sandbox overrides work / locks / executor log
  SANDBOX="$(cd "$SANDBOX" 2>/dev/null && pwd || echo "$SANDBOX")"
  WORK="$SANDBOX/work"
  LOCKS_DIR="$SANDBOX/locks"
  [ -z "$EXEC_LOG" ] && EXEC_LOG="$SANDBOX/win/logs/window20_executor.log"
fi
[ -n "$WIN" ] || WIN="${EXEC_LOG:+$(dirname "$(dirname "$EXEC_LOG")")}"; [ -n "$WIN" ] || WIN="$WORK"
[ -z "$EXEC_LOG" ] && EXEC_LOG="$WIN/logs/window20_executor.log"
[ -z "$CLOSE_LOG" ] && CLOSE_LOG="$WIN/logs/watchdog_close.log"
[ -z "$SUMMARY_FILE" ] && SUMMARY_FILE="$WIN/logs/watchdog_close_summary.txt"

log() { printf '[%s] %s\n' "$(date -Is 2>/dev/null || date)" "$*"; }

print_plan() {
  cat <<P
WATCHDOG_PLAN (read-only; nothing executed, no host touched)
  work=$WORK win=$WIN exec_log=$EXEC_LOG locks_dir=$LOCKS_DIR sandbox=${SANDBOX:-0}
  wall_cap_sec=$WALL_SECONDS (wall_min=$WALL_MIN)
  poll_sec=$POLL_SEC await_window_sec=$AWAIT_WINDOW
  fast_path: grace_sec=$FAST_GRACE_SECONDS probe_fails=$FAST_PROBE_FAILS probe_interval_sec=$FAST_PROBE_INTERVAL probe_tmo_sec=$FAST_PROBE_TMO log_stale_sec=$FAST_LOG_STALE_SECONDS (0=off)
  close_seq: TERM chain(chain/executor/run.sh+desc) -> wait ${TERM_QEMU_DELAY}s -> TERM qemu/swtpm -> wait ${HARD_KILL_AFTER}s -> SIGKILL escalation if needed -> unlink GUARD_WINDOW_OPEN -> verify locks FREE / ports loopback-only / vfio 4x / residual procs 0 / guard absent
  ports="$PORTS" winrm_port=$WINRM_PORT probe_cmd=${PROBE_CMD:-<builtin HTTP /wsman probe>}
  close_log=$CLOSE_LOG summary=$SUMMARY_FILE
  exit: 0 normal-close/no-window | 10 enforced close PASS | 20 fail-closed | 2 arg
WATCHDOG_PLAN=1
P
}

if [ "$PLAN" = "1" ]; then print_plan; exit 0; fi

# ---- root / red-line guards (before touching anything) ----
case "$WORK" in
  /root/vfio541-native|/root/vfio541-native/*|/root/vfio541-native.bak*|/root/vfio541-native.bak*/*)
    echo "ERR: refusing --work=$WORK (native / .bak is read-only red line)" >&2; exit 2 ;;
esac
if [ -z "$SANDBOX" ] && [ "$(id -u)" -ne 0 ]; then
  echo "ERR: live watchdog must run as root (sudo -n / root 起窗); use --sandbox-root only for TEST" >&2
  exit 2
fi
[ -d "$WORK" ] || { echo "ERR: work dir missing: $WORK" >&2; exit 2; }
mkdir -p "$WIN/logs" 2>/dev/null || true
: >> "$CLOSE_LOG" 2>/dev/null || true

# signal handling: log, do NOT abort an armed watchdog (operator can kill -KILL)
trap 'log "WATCHDOG_SIGNAL_IGNORED (armed watchdog keeps running; use SIGKILL to force)"' TERM INT HUP

# =============================================================================
# discovery: PIDs ONLY (no executor state, no log content, no chain variables)
#   live   : /proc cmdline + cwd + comm + qemu.pid + ppid-descendants
#   sandbox: $SANDBOX/state/roles.tsv  (role<TAB>pid<TAB>cmd)
# =============================================================================
discover_targets() { # lines: role<TAB>pid<TAB>cmd
  if [ -n "$SANDBOX" ]; then
    [ -f "$SANDBOX/state/roles.tsv" ] || return 0
    while IFS=$'\t' read -r role pid cmd; do
      [ -n "${role:-}" ] || continue
      case "$pid" in ''|*[!0-9]*) continue ;; esac
      [ -d "/proc/$pid" ] || continue
      _st=$(sed 's/.*) //' "/proc/$pid/stat" 2>/dev/null | awk '{print $1}')
      [ "$_st" = "Z" ] && continue
      printf '%s\t%s\t%s\n' "$role" "$pid" "${cmd:-sandbox:$role}"
    done < "$SANDBOX/state/roles.tsv"
    return 0
  fi
  python3 - "$WORK" <<'PY'
import os, sys
work = os.path.realpath(sys.argv[1])
me = {os.getpid(), os.getppid()}
procs = {}
children = {}
for d in os.listdir('/proc'):
    if not d.isdigit():
        continue
    pid = int(d)
    if pid in me:
        continue
    try:
        raw = open(f'/proc/{pid}/cmdline', 'rb').read().decode('utf-8', 'replace')
        cmd = ' '.join(x for x in raw.split('\0') if x)
        comm = open(f'/proc/{pid}/comm').read().strip()
        cwd = os.readlink(f'/proc/{pid}/cwd')
        stat = open(f'/proc/{pid}/stat').read()
        rp = stat.rfind(')')
        after = stat[rp + 2:].split()
        state = after[0]
        ppid = int(after[1])
    except Exception:
        continue
    if not cmd or state == 'Z':
        continue
    procs[pid] = (cmd, comm, cwd, ppid)
    children.setdefault(ppid, []).append(pid)

qpid = None
try:
    qpid = int(open(os.path.join(work, 'qemu.pid')).read().strip())
except Exception:
    pass

CHAIN_PAT = ('window23_run.sh', 'window20_full_run.sh', 'window22_run.sh', 'window21_run.sh')

def _tokens(cmd):
    return [t.strip('"\'') for t in cmd.split()]

def _script_match(cmd, pat):
    for t in _tokens(cmd):
        b = os.path.basename(t)
        if b == pat or b.startswith(pat):
            return True
    return False

role_of = {}
for pid, (cmd, comm, cwd, ppid) in procs.items():
    toks = _tokens(cmd)
    if any(_script_match(cmd, p) for p in CHAIN_PAT):
        role_of[pid] = 'chain'
    elif _script_match(cmd, '16th_window_w1_1408_executor') or _script_match(cmd, 'w3_b_window_exec'):
        role_of[pid] = 'executor'
    elif comm in ('bash', 'sh', 'dash') and cwd == work and any(os.path.basename(t) == 'run.sh' for t in toks):
        role_of[pid] = 'runsh'
    elif (comm.startswith('qemu-system-x86') or any(os.path.basename(t).startswith('qemu-system-x86') for t in toks)) and (work in cmd or cwd == work or pid == qpid):
        role_of[pid] = 'qemu'
    elif (comm == 'swtpm' or any(os.path.basename(t) == 'swtpm' for t in toks)) and (work in cmd or cwd == work):
        role_of[pid] = 'swtpm'

def mark(root, parent_role):
    for c in children.get(root, []):
        if c not in role_of:
            role_of[c] = 'child-of-' + parent_role
        mark(c, parent_role)

for p, r in list(role_of.items()):
    mark(p, r)

for pid in sorted(role_of):
    cmd, comm, cwd, ppid = procs[pid]
    print(f"{role_of[pid]}\t{pid}\t{cmd[:200]}")
PY
}

# ---------------- window state helpers ----------------
has_window_targets() { [ -n "$(discover_targets)" ]; }

window_open_present() {
  [ -e "$WORK/GUARD_WINDOW_OPEN" ] && return 0
  if [ -n "$SANDBOX" ]; then
    [ "$(cat "$SANDBOX/state/window_open" 2>/dev/null | tr -d '\r')" = "1" ] && return 0
  fi
  has_window_targets
}

window_start_epoch() { # prints epoch of window start (wall clock origin)
  if [ -n "$START_EPOCH" ]; then echo "$START_EPOCH"; return; fi
  if [ -n "$SANDBOX" ] && [ -f "$SANDBOX/state/start_epoch" ]; then
    cat "$SANDBOX/state/start_epoch"; return
  fi
  stat -c %Y "$WORK/GUARD_WINDOW_OPEN" 2>/dev/null || date +%s
}

executor_pid_alive() { discover_targets | awk -F'\t' '$1=="executor"{print $2; exit}'; }

# ---------------- probe: guest WinRM /wsman reachability (bounded) ----------------
# NOTE: a bare TCP connect to 127.0.0.1:45987 is NOT a valid guest probe — QEMU's
# hostfwd listener completes the handshake even while the guest is frozen
# (window22 fact 2654: 0B responses / HK_EXIT=1 timeouts with the qemu listener up).
# So the built-in probe sends an unauthenticated HTTP GET /wsman and requires a
# non-empty response within FAST_PROBE_TMO seconds (401/200 both count as "alive").
probe_guest() { # rc0 = guest WinRM responding; non-zero = fail/timeout
  if [ -n "$PROBE_CMD" ]; then
    timeout 30 bash -c "$PROBE_CMD" >/dev/null 2>&1
    return $?
  fi
  if [ -n "$SANDBOX" ]; then
    local f="$SANDBOX/state/probe_seq" idx=0 val
    [ -f "$f.idx" ] && idx=$(cat "$f.idx" 2>/dev/null || echo 0)
    case "$idx" in ''|*[!0-9]*) idx=0 ;; esac
    val=$(sed -n "$((idx + 1))p" "$f" 2>/dev/null | tr -d '\r')
    [ -n "$val" ] || val=$(tail -1 "$f" 2>/dev/null | tr -d '\r')
    echo $((idx + 1)) > "$f.idx"
    [ "$val" = "ok" ]
    return $?
  fi
  python3 - "$WINRM_PORT" "$FAST_PROBE_TMO" <<'PY'
import socket, sys
port = int(sys.argv[1]); tmo = float(sys.argv[2])
try:
    s = socket.create_connection(('127.0.0.1', port), timeout=min(3.0, tmo))
    s.settimeout(tmo)
    s.sendall(b'GET /wsman HTTP/1.1\r\nHost: 127.0.0.1\r\nUser-Agent: watchdog-probe\r\nConnection: close\r\n\r\n')
    data = s.recv(64)
    sys.exit(0 if data else 1)
except Exception:
    sys.exit(1)
PY
}

# ---------------- host state probes (same semantics as the executor's, independent copy) ----------------
probe_locks() { # FREE | HELD:<why>
  python3 - "$LOCKS_DIR" <<'PY'
import os, subprocess, sys
d = sys.argv[1]
busy = []
try:
    r = subprocess.run(['fuser', f'{d}/window.lock', f'{d}/measure.lock'], capture_output=True, text=True)
    if r.returncode == 0 and (r.stdout.strip() or r.stderr.strip()):
        busy.append('fuser')
except Exception:
    pass
try:
    inodes = {}
    for n in ('window.lock', 'measure.lock'):
        stt = os.stat(f'{d}/{n}')
        inodes[stt.st_ino] = n
    for line in open('/proc/locks'):
        p = line.split()
        if 'FLOCK' in p or 'POSIX' in p:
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

probe_ports() { # prints PORTS_IDLE / PORTS_LOOPBACK_ONLY / PORTS_LISTEN
  python3 - "$PORTS" "$SANDBOX" <<'PY'
import os, subprocess, sys
ports = set(sys.argv[1].split())
sb = sys.argv[2]
lines = []

def _alive(pid):
    try:
        st = open(f'/proc/{pid}/stat').read()
        return st[st.rfind(')') + 2:].split()[0] != 'Z'
    except Exception:
        return False

if sb:
    p = os.path.join(sb, 'state', 'ports')
    try:
        for ln in open(p):
            parts = ln.rstrip('\n').split('\t')
            if len(parts) < 2:
                continue
            port = parts[0].strip()
            bind = parts[1].strip()
            owner = parts[2].strip() if len(parts) > 2 else ''
            if port not in ports:
                continue
            if owner:
                if not owner.isdigit() or not _alive(owner):
                    continue
            lines.append((port, bind))
    except FileNotFoundError:
        pass
else:
    try:
        out = subprocess.run(['ss', '-lntH'], capture_output=True, text=True).stdout
        for ln in out.splitlines():
            f = ln.split()
            if len(f) < 4:
                continue
            local = f[3]
            if ':' not in local:
                continue
            port = local.rsplit(':', 1)[1]
            if port in ports:
                lines.append((port, local))
    except Exception:
        pass
def is_lo(b):
    return b.startswith('127.') or b.startswith('[::1]') or b.startswith('::1')
listening = [f"{p}={b}" for p, b in lines]
bad = [f"{p}={b}" for p, b in lines if not is_lo(b)]
print(f"PORTS_IDLE={1 if not lines else 0}")
print(f"PORTS_LOOPBACK_ONLY={1 if not bad else 0}")
print("PORTS_LISTEN=" + (",".join(listening) if listening else "none"))
PY
}

probe_vfio() { # VFIO_4X_OK=1 + group46/dev checks (read-only sysfs; sandbox state)
  if [ -n "$SANDBOX" ]; then
    if [ "$(cat "$SANDBOX/state/vfio" 2>/dev/null | tr -d '\r')" = "ok" ]; then
      echo "VFIO_4X_OK=1 GROUP46_COUNT=4 DEV_VFIO46=1 DEV_KVM=1"
    else
      echo "VFIO_4X_OK=0 GROUP46_COUNT=0 DEV_VFIO46=0 DEV_KVM=0"
    fi
    return
  fi
  local good=1 f drv grp cnt dv dk
  for f in 0 1 2 3; do
    drv=$(basename "$(readlink -f "/sys/bus/pci/devices/0000:03:00.$f/driver" 2>/dev/null)" 2>/dev/null)
    grp=$(basename "$(readlink -f "/sys/bus/pci/devices/0000:03:00.$f/iommu_group" 2>/dev/null)" 2>/dev/null)
    { [ "$drv" = "vfio-pci" ] && [ "$grp" = "46" ]; } || good=0
  done
  cnt=$(ls -1 /sys/kernel/iommu_groups/46/devices 2>/dev/null | wc -l | tr -d ' ')
  [ "$cnt" = "4" ] || good=0
  dv=$([ -c /dev/vfio/46 ] && echo 1 || echo 0); dk=$([ -c /dev/kvm ] && echo 1 || echo 0)
  [ "$dv" = "1" ] || good=0; [ "$dk" = "1" ] || good=0
  echo "VFIO_4X_OK=$good GROUP46_COUNT=$cnt DEV_VFIO46=$dv DEV_KVM=$dk"
}

# =============================================================================
# hard fail-closed close: TERM chain -> +5s TERM qemu/swtpm -> clear GUARD
#   -> verify locks FREE / ports loopback-only / vfio 4x / residual 0 / guard absent
# =============================================================================
do_close() { # $1 = trigger; always exits (10 = enforced close PASS, 20 = FAIL)
  local trigger="$1" now elapsed start_iso
  now=$(date +%s); elapsed=$((now - T_OPEN)); start_iso=$(date -Is)
  log "WATCHDOG_TRIGGER=$trigger elapsed_sec=$elapsed wall_cap_sec=$WALL_SECONDS"

  # ---- 1) TERM whole chain: chain / executor / run.sh + descendants ----
  local pids_c
  pids_c=$(discover_targets | awk -F'\t' '$1!="qemu" && $1!="swtpm"{print $2}' | sort -u | tr '\n' ' ')
  local pid
  for pid in $pids_c; do
    if [ -d "/proc/$pid" ]; then
      kill -TERM "$pid" 2>/dev/null && log "TERM_SENT group=chain pid=$pid"
    fi
  done
  log "TERM_CHAIN_DONE pids=${pids_c:-none}"

  # ---- 2) wait TERM_QEMU_DELAY (default 5s) then TERM qemu/swtpm ----
  local w=0
  while [ "$w" -lt "$TERM_QEMU_DELAY" ]; do sleep 1; w=$((w + 1)); done
  log "TERM_QEMU_DELAY_WAIT_SEC=$w"
  local pids_q
  pids_q=$(discover_targets | awk -F'\t' '$1=="qemu" || $1=="swtpm"{print $2}' | sort -u | tr '\n' ' ')
  for pid in $pids_q; do
    if [ -d "/proc/$pid" ]; then
      kill -TERM "$pid" 2>/dev/null && log "TERM_SENT group=qemu_swtpm pid=$pid"
    fi
  done
  log "TERM_QEMU_SWTPM_DONE pids=${pids_q:-none}"

  # ---- 3) wait then SIGKILL escalation (hard guarantee: window must be gone) ----
  local ddl; ddl=$(( $(date +%s) + HARD_KILL_AFTER ))
  while [ "$(date +%s)" -lt "$ddl" ]; do
    [ -z "$(discover_targets)" ] && break
    sleep 0.5
  done
  local left
  left=$(discover_targets | awk -F'\t' '{print $2}' | sort -u | tr '\n' ' ')
  if [ -n "$left" ]; then
    for pid in $left; do
      if [ -d "/proc/$pid" ]; then
        kill -KILL "$pid" 2>/dev/null && log "SIGKILL_ESCALATION pid=$pid"
      fi
    done
    sleep 1
  fi

  # ---- 4) clear the window guard marker ----
  if [ -e "$WORK/GUARD_WINDOW_OPEN" ]; then
    if unlink "$WORK/GUARD_WINDOW_OPEN" 2>/dev/null; then log "GUARD_CLEARED=1"; else log "GUARD_CLEAR_FAILED=1"; fi
  else
    log "GUARD_ALREADY_ABSENT=1"
  fi
  local guard_state=absent
  [ -e "$WORK/GUARD_WINDOW_OPEN" ] && guard_state=present

  # ---- 5) post-condition verification ----
  local locks ports_out vfio_out residual_n p_idle p_lo p_listen vfio_ok
  locks=$(probe_locks)
  ports_out=$(probe_ports)
  vfio_out=$(probe_vfio)
  residual_n=$(discover_targets | wc -l | tr -d ' ')
  p_idle=$(printf '%s\n' "$ports_out" | sed -n 's/^PORTS_IDLE=//p' | head -1)
  p_lo=$(printf '%s\n' "$ports_out" | sed -n 's/^PORTS_LOOPBACK_ONLY=//p' | head -1)
  p_listen=$(printf '%s\n' "$ports_out" | sed -n 's/^PORTS_LISTEN=//p' | head -1)
  vfio_ok=$(printf '%s\n' "$vfio_out" | sed -n 's/^VFIO_4X_OK=//p' | head -1 | awk '{print $1}')

  local pass=1
  [ "$locks" = "FREE" ] || pass=0
  [ "$p_lo" = "1" ] || pass=0
  [ "$vfio_ok" = "1" ] || pass=0
  [ "$residual_n" = "0" ] || pass=0
  [ "$guard_state" = "absent" ] || pass=0
  local verdict=PASS rc=10
  [ "$pass" = "1" ] || { verdict=FAIL; rc=20; }

  # ---- 6) close log + summary (structured kv; also written to CLOSE_LOG) ----
  {
    echo "=== WATCHDOG CLOSE @ $start_iso ==="
    echo "WATCHDOG_RESULT=ENFORCED_CLOSE"
    echo "WATCHDOG_TRIGGER=$trigger"
    echo "WATCHDOG_TRIGGER_ELAPSED_SEC=$elapsed"
    echo "WATCHDOG_WALL_CAP_SEC=$WALL_SECONDS"
    echo "WATCHDOG_CLOSE_VERDICT=$verdict"
    echo "WATCHDOG_LOCK_STATE=$locks"
    echo "WATCHDOG_PORTS_IDLE=$p_idle"
    echo "WATCHDOG_PORTS_ONLY_LOOPBACK=$p_lo"
    echo "WATCHDOG_PORTS_LISTEN=$p_listen"
    echo "WATCHDOG_VFIO=$vfio_out"
    echo "WATCHDOG_RESIDUAL_PROCS=$residual_n"
    echo "WATCHDOG_GUARD_STATE=$guard_state"
    echo "WATCHDOG_CHAIN_PIDS_TERMED=${pids_c:-none}"
    echo "WATCHDOG_QEMU_SWTPM_PIDS_TERMED=${pids_q:-none}"
    echo "WATCHDOG_EXIT_RC=$rc"
  } | tee -a "$CLOSE_LOG" | tee "$SUMMARY_FILE"
  log "WATCHDOG_RESULT=ENFORCED_CLOSE verdict=$verdict trigger=$trigger exit_rc=$rc"
  exit "$rc"
}

# =============================================================================
# main: arm on window open, then loop (wall clock + fast path)
# =============================================================================
log "WATCHDOG_START pid=$$ uid=$(id -u) work=$WORK win=$WIN sandbox=${SANDBOX:-0}"
log "WATCHDOG_CFG wall_cap_sec=$WALL_SECONDS poll_sec=$POLL_SEC fast_grace_sec=$FAST_GRACE_SECONDS fast_probe_fails=$FAST_PROBE_FAILS fast_probe_interval_sec=$FAST_PROBE_INTERVAL fast_probe_tmo_sec=$FAST_PROBE_TMO fast_log_stale_sec=$FAST_LOG_STALE_SECONDS term_qemu_delay_sec=$TERM_QEMU_DELAY hard_kill_after_sec=$HARD_KILL_AFTER winrm_port=$WINRM_PORT"

# ---- wait for the window to open (GUARD / chain pids) ----
wait_start=$(date +%s)
T_OPEN=""
while :; do
  if window_open_present; then
    T_OPEN=$(window_start_epoch)
    break
  fi
  if [ $(( $(date +%s) - wait_start )) -ge "$AWAIT_WINDOW" ]; then
    break
  fi
  sleep 2
done
if [ -z "$T_OPEN" ]; then
  log "WATCHDOG_RESULT=NO_WINDOW_SEEN awaited_sec=$(( $(date +%s) - wait_start )) (no kill; zero side effect)"
  exit 0
fi
DEADLINE=$((T_OPEN + WALL_SECONDS))
log "WATCHDOG_ARMED window_start_epoch=$T_OPEN wall_deadline_epoch=$DEADLINE wall_deadline_iso=$(date -d "@$DEADLINE" -Is 2>/dev/null || echo "$DEADLINE")"

# ---- main supervision loop ----
last_probe=$(( $(date +%s) - FAST_PROBE_INTERVAL ))
fails=0
while :; do
  now=$(date +%s)
  elapsed=$((now - T_OPEN))

  # (a) window closed normally? (guard gone AND no chain/qemu/swtpm targets)
  if ! window_open_present; then
    log "WATCHDOG_RESULT=IDLE_WINDOW_CLOSED_NORMALLY elapsed_sec=$elapsed trigger=NONE (no kill)"
    exit 0
  fi

  # (b) wall-clock hard cap: unconditional fail-closed close
  if [ "$now" -ge "$DEADLINE" ]; then
    log "WALL_DEADLINE_REACHED elapsed_sec=$elapsed wall_cap_sec=$WALL_SECONDS"
    do_close "WALL_DEADLINE"
  fi

  # (c) fast path for guest-unresponsive (armed after grace period)
  if [ "$elapsed" -ge "$FAST_GRACE_SECONDS" ]; then
    if [ "$FAST_LOG_STALE_SECONDS" -gt 0 ] && [ -f "$EXEC_LOG" ]; then
      ep=$(executor_pid_alive)
      if [ -n "$ep" ]; then
        # i2899: count collector logs as heartbeat; w3_collect_window redirects all
        # guest work to $WIN/collector_*.log while w3_execute.log stays quiet.
        newest_m=0
        for _lf in "$EXEC_LOG" "$WIN"/collector_*.log; do
          [ -f "$_lf" ] || continue
          _m=$(stat -c %Y "$_lf" 2>/dev/null || echo 0)
          [ "$_m" -gt "$newest_m" ] && newest_m=$_m
        done
        [ "$newest_m" -gt 0 ] || newest_m=$now
        age=$(( now - newest_m ))
        if [ "$age" -ge "$FAST_LOG_STALE_SECONDS" ]; then
          log "FAST_LOG_STALE age_sec=$age stale_sec=$FAST_LOG_STALE_SECONDS executor_pid=$ep"
          do_close "FAST_LOG_STALE"
        fi
      fi
    fi
    if [ $(( now - last_probe )) -ge "$FAST_PROBE_INTERVAL" ]; then
      last_probe=$now
      if probe_guest; then
        [ "$fails" -gt 0 ] && log "PROBE_RECOVERED after_fails=$fails"
        fails=0
      else
        fails=$((fails + 1))
        log "PROBE_FAIL n=${fails}/${FAST_PROBE_FAILS}"
        if [ "$fails" -ge "$FAST_PROBE_FAILS" ]; then
          do_close "FAST_GUEST_UNRESPONSIVE"
        fi
      fi
    fi
  fi

  sleep "$POLL_SEC"
done
