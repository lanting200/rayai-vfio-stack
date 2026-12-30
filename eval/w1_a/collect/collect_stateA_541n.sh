#!/usr/bin/env bash
# =============================================================================
# collect_stateA_541n.sh — State A (Phase 1 A档) evidence collector DRAFT (i1491)
#
# 状态: 草案（只写不执行 by i1491）。窗内由 owner 照单执行：
#   --phase pre    开窗前只读前置（i1445 preflight + host state）
#   --phase window 窗内采集（host 只读 + guest 经 WinRM 45987→5985，5 工具/身份/GPU）
#   --phase post   关窗后残留检查 + preflight 复跑
#
# 约束: 不取 window.lock/measure.lock；不启停 VM；不改 workcopy/原件/.bak；不改
#       vfio 绑定/group 46；不做 QMP；WinRM 仅 127.0.0.1:45987；证据只写 $WIN。
# 命名契约: i1423 §3（$WIN/evidence/...）+ 本驱动 additive（见主报告）。
# 依赖: i1445 preflight_541n.py（只读调用）、i630 5 工具 ps1（只读调用）、
#       workcopy guest-check（status/cuda/drivers，只读调用）。
# 用法:
#   bash collect_stateA_541n.sh --win /var/lib/rayai/data/tasks/10/i<WIN> --phase pre [--expected-sig 00040671|auto]
#   bash collect_stateA_541n.sh --win ... --phase window [--snapshot-id2]
#   bash collect_stateA_541n.sh --win ... --phase post
# =============================================================================
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
T10="/var/lib/rayai/data/tasks/10"
I1445="$T10/i1445"
# i1685 reanchor: window-selected preflight (112-cell guard target; default = i1445 base)
PREFLIGHT_SEL="${PREFLIGHT_SEL:-$I1445/drafts/preflight_541n.py}"
I630="$T10/i630/scripts"
# i1764 (W1 r2 stdin=EOF): window-local patched tool copies override (default: i630 originals)
I630_TOOLS="${I630_TOOLS:-$I630}"
PROBE_ANOMALY="$T10/staging/scripts/probe_a1_anomaly.ps1"
GUEST_PS1="$HERE/guest_collect_stateA_541n.ps1"

WIN=""
PHASE="window"
WORK="/root/vfio541-work-20261227-220835"
TIER="XSAVE_EXPOSED"
# v2 (i1526): forwarded to evaluator via the NEXT line (default = C-1 window 00040671;
# `auto` is allowed but prints a pre-C-1 trap warning: auto+0x000306D2 -> WARN/TBD pre-C-1).
EXPECTED_SIG="00040671"
GUEST_TOOLS='C:\Users\rayai\hv'
SNAPSHOT_ID2=0
DRY=0

SUDO=""
[ "$(id -u)" -ne 0 ] && SUDO="sudo -n"

while [ $# -gt 0 ]; do
  case "$1" in
    --win) WIN="${2:-}"; shift 2 ;;
    --phase) PHASE="${2:-}"; shift 2 ;;
    --work) WORK="${2:-}"; shift 2 ;;
    --tier) TIER="${2:-}"; shift 2 ;;
    --expected-sig) EXPECTED_SIG="${2:-}"; shift 2 ;;
    --guest-tools) GUEST_TOOLS="${2:-}"; shift 2 ;;
    --snapshot-id2) SNAPSHOT_ID2=1; shift ;;
    --dry-run) DRY=1; shift ;;
    -h|--help) sed -n '1,30p' "$0"; exit 0 ;;
    *) echo "ERR: unknown arg $1" >&2; exit 2 ;;
  esac
done
[ -n "$WIN" ] || { echo "ERR: --win <window-dir> required" >&2; exit 2; }
case "$PHASE" in pre|window|post) ;; *) echo "ERR: --phase must be pre|window|post" >&2; exit 2 ;; esac
case "$TIER" in XSAVE_EXPOSED) ;; *) echo "ERR: --tier must be XSAVE_EXPOSED (canonical A档 gate; A0 28P/2S is deprecated and FAILs under the A档 gate)" >&2; exit 2 ;; esac
case "$EXPECTED_SIG" in 00040671|000306d2|auto) ;; *) echo "ERR: --expected-sig must be auto|000306d2|00040671" >&2; exit 2 ;; esac
if [ "$EXPECTED_SIG" = "auto" ]; then
  echo "WARN: --expected-sig auto (pre-C-1 trap): auto hitting 0x000306D2 -> WARN/TBD pre-C-1, NOT a C-1 PASS; set --expected-sig 00040671 for the C-1 window" >&2
fi

EV="$WIN/evidence"
LOGS="$WIN/logs"
TMPD="$WIN/.collect_tmp"

RUBY_WINRM=$(cat <<'RB'
cp=JSON.parse(STDIN.read)
conn=WinRM::Connection.new(endpoint: "http://127.0.0.1:45987/wsman",user: cp.fetch("user"),password: cp.fetch("password"),transport: :negotiate,retry_limit: 1,operation_timeout: cp.fetch("operation_timeout").to_i,receive_timeout: cp.fetch("receive_timeout").to_i)
rc=1
conn.shell(:powershell) do |shell|
 result=shell.run(cp.fetch("script")) do |out,err|
   STDOUT.write(out) if out; STDERR.write(err) if err
 end
 rc=result.exitcode
end
puts "PS_EXIT=#{rc}"
exit(rc || 1)
RB
)

if [ "$DRY" -eq 1 ]; then
  echo "DRY_RUN=1 phase=$PHASE win=$WIN ev=$EV work=$WORK tier=$TIER expected_sig=$EXPECTED_SIG"
  echo "would NEXT: python3 $HERE/eval_stateA_541n.py --ev $EV --write --json-out $EV/eval_result.json --tier $TIER --expected-sig $EXPECTED_SIG"
  echo "would call: python3 $PREFLIGHT_SEL (phase pre/post)"
  echo "would call: $GUEST_PS1 via WinRM 127.0.0.1:45987 (phase window)"
  echo "would call: $I630_TOOLS/i630_tool_{nohv,pafish,hvdet,vmp,alk}.ps1 via WinRM 127.0.0.1:45987"
  echo "would call: $WORK/guest-check {status,cuda,drivers} (phase window)"
  exit 0
fi

mkdir -p "$EV/preflight" "$EV/five_tool" "$EV/gpu" "$EV/nested/StateA/vmx" "$LOGS" "$TMPD" || exit 2
TS="$(date -Is)"
HOSTN="$(hostname)"

stamp() {  # stamp <file>: ensure first line has ts/state/host (i1423 §3.1)
  local f="$1"
  if [ -f "$f" ] && ! head -1 "$f" | grep -q 'state=StateA'; then
    { printf 'ts=%s state=StateA host=%s\n' "$TS" "$HOSTN"; cat "$f"; } > "$f.stamp" && mv "$f.stamp" "$f"
  fi
}

run_guest_ps1() {  # run_guest_ps1 <ps1> <out> <outer_timeout> <op_timeout> <recv_timeout> <label>
  local ps1="$1" out="$2" tmo="${3:-120}" op="${4:-55}" recv="${5:-70}" label="${6:-guest}"
  python3 - "$ps1" "$op" "$recv" <<'PY' | timeout "$tmo" chroot /opt/kali-rootfs /usr/bin/ruby -rwinrm -rjson -e "$RUBY_WINRM" | tee "$out" >/dev/null
import json, pathlib, re, sys
ps1, op, recv = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
v = pathlib.Path('/var/lib/rayai/data/sessions/conv-7/vm/STATUS.md').read_text(errors='replace')
a = re.search(r'winrm -i 127\.0\.0\.1 -u (rayai) -p ([^\s`]+)', v)
if not a:
    sys.exit('Windows VM management account not configured')
print(json.dumps({"user": a[1], "password": a[2],
                  "script": pathlib.Path(ps1).read_text(encoding='utf-8', errors='replace'),
                  "operation_timeout": op, "receive_timeout": recv}))
PY
  local rc=${PIPESTATUS[1]}
  printf 'HK_EXIT=%s\n' "$rc" >> "$out"
  return "$rc"
}

host_snapshot() {  # host_snapshot <outfile>
  local out="$1"
  {
    printf 'ts=%s state=StateA host=%s\n' "$TS" "$HOSTN"
    printf 'TASK10_PAUSED_QUEUED=%s\n' "$(python3 -c "import sqlite3;print(sqlite3.connect('file:/var/lib/rayai/data/artex.sqlite?mode=ro',uri=True).execute('select paused,queued from tasks where id=10').fetchone())" 2>/dev/null)"
    printf 'PROCS_QEMU=%s\n' "$(pgrep -c -x qemu-system-x86 2>/dev/null || true)"
    printf 'PROCS_SWTPM=%s\n' "$(pgrep -c -x swtpm 2>/dev/null || true)"
    printf 'LOCK_FUSER=%s\n' "$(fuser "$T10/i585-ab/window.lock" "$T10/i585-ab/measure.lock" 2>&1 | tr '\n' ' ' || true)"
    printf 'SS_LISTEN_COUNT=%s\n' "$(ss -lntH 2>/dev/null | wc -l)"
    printf 'PORTS_FORBIDDEN=%s\n' "$(ss -lntH 2>/dev/null | grep -E ':(5901|33389|45987|3389|5985)\b' | tr '\n' '|' || true)"
    for f in 0 1 2 3; do
      p="/sys/bus/pci/devices/0000:03:00.$f"
      printf 'VFIO_%s=%s %s %s\n' "$f" "$(basename "$(readlink -f "$p/driver" 2>/dev/null)" 2>/dev/null)" "$(basename "$(readlink -f "$p/iommu_group" 2>/dev/null)" 2>/dev/null)" "$(cat "$p/device" 2>/dev/null)"
    done
    printf 'GROUP46_COUNT=%s\n' "$(ls -1 /sys/kernel/iommu_groups/46/devices/ 2>/dev/null | wc -l)"
    printf 'DEV_VFIO46=%s\n' "$([ -c /dev/vfio/46 ] && echo 1 || echo 0)"
    printf 'DEV_KVM=%s\n' "$([ -c /dev/kvm ] && echo 1 || echo 0)"
    printf 'RUN_SH_SHA=%s\n' "$($SUDO sha256sum "$WORK/run.sh" 2>/dev/null | awk '{print $1}')"
    printf 'ARX_ACTIVE=%s\n' "$(systemctl is-active rayai 2>/dev/null)"
    printf 'ARX_HTTP=%s\n' "$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8787/ 2>/dev/null)"
    printf 'KALI_CHROOT=%s\n' "$($SUDO chroot /opt/kali-rootfs /bin/true 2>/dev/null && echo KALI_OK || echo FAIL)"
  } > "$out"
}

split_guest_sections() {  # split_guest_sections <raw> -> files under $EV
  local raw="$1"
  python3 - "$raw" "$EV" <<'PY'
import os, re, sys
raw, ev = sys.argv[1], sys.argv[2]
text = open(raw, encoding='utf-8', errors='replace').read()
parts = re.split(r'^===SECTION:([^=]+)===\s*$', text, flags=re.M)
mapping = {}
for i in range(1, len(parts), 2):
    name = parts[i].strip()
    body = parts[i + 1] if i + 1 < len(parts) else ''
    if name == 'state_gate_StateA.txt':
        dest = os.path.join(ev, 'state_gate_StateA.txt')
    elif name == 'tools_hash.txt':
        dest = os.path.join(ev, 'five_tool', 'StateA_tools_hash.txt')
    else:
        dest = os.path.join(ev, 'nested', 'StateA', 'vmx', name)
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    body = body.lstrip('\n')
    with open(dest, 'w', encoding='utf-8') as f:
        f.write(body)
    mapping[name] = dest
print('SPLIT_SECTIONS=%d' % len(mapping))
for k, v in sorted(mapping.items()):
    print('SECTION %s -> %s (%d B)' % (k, v, os.path.getsize(v)))
PY
  local rc=$?
  for f in "$EV/state_gate_StateA.txt" "$EV/nested/StateA/vmx/"*.txt "$EV/five_tool/StateA_tools_hash.txt"; do
    [ -f "$f" ] && stamp "$f"
  done
  return "$rc"
}

echo "=== collect_stateA_541n phase=$PHASE win=$WIN @ $TS (tier=$TIER expected_sig=$EXPECTED_SIG) ==="

# ----------------------------------------------------------------- phase pre
if [ "$PHASE" = "pre" ]; then
  python3 "$PREFLIGHT_SEL" 2>&1 | tee "$EV/preflight/preflight_541n_pre.txt" >/dev/null
  rc=${PIPESTATUS[0]}
  printf 'PREFLIGHT_RC=%s\n' "$rc" >> "$EV/preflight/preflight_541n_pre.txt"
  host_snapshot "$EV/preflight/host_state_pre.txt"
  echo "PREFLIGHT_RC=$rc -> $EV/preflight/preflight_541n_pre.txt"
  exit 0
fi

# ------------------------------------------------------------ phase window
if [ "$PHASE" = "window" ]; then
  PIDF="$WORK/qemu.pid"
  if [ ! -s "$PIDF" ] || [ ! -S "$WORK/qmp.sock" ]; then
    echo "ERR: VM not running ($PIDF / qmp.sock missing) -> fail-closed" | tee "$EV/collect_errors.txt"
    exit 2
  fi
  PID="$(cat "$PIDF")"
  if ! ss -Hltnp sport = :45987 2>/dev/null | grep -F '127.0.0.1:45987' | grep -Fq "pid=$PID,"; then
    echo "ERR: 127.0.0.1:45987 not owned by qemu pid=$PID -> fail-closed" | tee "$EV/collect_errors.txt"
    exit 2
  fi

  # 1) gate_proc.json (no pid pin; read actual pid/cmdline/exe/version)
  python3 - "$PID" "$EV/gate_proc.json" <<'PY'
import hashlib, json, os, subprocess, sys, datetime
pid, out = int(sys.argv[1]), sys.argv[2]
exe = os.readlink('/proc/%d/exe' % pid)
cmd = [c.decode('utf-8', 'replace') for c in open('/proc/%d/cmdline' % pid, 'rb').read().split(b'\0') if c]
# i1815 (O-W1-2 P2): 记录【实际运行 exe】的 --version/sha256（私有 QEMU 副本；不硬写 /usr/bin/qemu）
qbin = exe if os.path.basename(exe) == 'qemu-system-x86_64' else '/usr/bin/qemu-system-x86_64'
ver = subprocess.run([qbin, '--version'], capture_output=True, text=True).stdout.strip()
h = hashlib.sha256(open(qbin, 'rb').read()).hexdigest()
json.dump({"ts": datetime.datetime.now().astimezone().isoformat(timespec='seconds'),
           "pid": pid, "exe": exe, "cmdline": cmd,
           "qemu_version": ver, "qemu_sha256": h}, open(out, 'w', encoding='utf-8'),
          ensure_ascii=False, indent=1)
print('GATE_PROC pid=%d exe=%s sha=%s' % (pid, exe, h[:12]))
PY

  # 2) host_invariants.txt
  {
    printf 'ts=%s state=StateA host=%s\n' "$TS" "$HOSTN"
    local_pub=$(ss -lntH 2>/dev/null | grep -E '(0\.0\.0\.0|\[::\]|\*):(5901|33389|45987|3389|5985)\b' | wc -l)
    printf 'PUBLIC_LISTEN_COUNT=%s\n' "$local_pub"
    ss -lntH 2>/dev/null | sed 's/^/LISTEN_SS=/'
    vfio_ok=1
    for f in 0 1 2 3; do
      p="/sys/bus/pci/devices/0000:03:00.$f"
      drv="$(basename "$(readlink -f "$p/driver" 2>/dev/null)" 2>/dev/null)"
      grp="$(basename "$(readlink -f "$p/iommu_group" 2>/dev/null)" 2>/dev/null)"
      [ "$drv" = "vfio-pci" ] && [ "$grp" = "46" ] || vfio_ok=0
    done
    printf 'VFIO_4X_OK=%s\n' "$vfio_ok"
    printf 'GROUP46_COUNT=%s\n' "$(ls -1 /sys/kernel/iommu_groups/46/devices/ 2>/dev/null | wc -l)"
    printf 'DEV_VFIO46=%s\n' "$([ -c /dev/vfio/46 ] && echo 1 || echo 0)"
    printf 'DEV_KVM=%s\n' "$([ -c /dev/kvm ] && echo 1 || echo 0)"
    printf 'ARX_ACTIVE=%s\n' "$(systemctl is-active rayai 2>/dev/null)"
    printf 'ARX_HTTP=%s\n' "$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8787/ 2>/dev/null)"
    printf 'KALI_CHROOT=%s\n' "$($SUDO chroot /opt/kali-rootfs /bin/true 2>/dev/null && echo KALI_OK || echo FAIL)"
    printf 'DISK_STAT_MATCH=%s\n' "$([ "$(stat -c '%d:%i:%s:%Y:%Z' /home/win11-vm/win11.qcow2 2>/dev/null)" = "$($SUDO cat "$WORK/baseline/disk.stat" 2>/dev/null | tr -d '\n')" ] && echo 1 || echo 0)"
    printf 'RUN_SH_SHA=%s\n' "$($SUDO sha256sum "$WORK/run.sh" 2>/dev/null | awk '{print $1}')"
    for kv in "KVM_NOHV_REWIND_ADAPTIVE:/sys/module/kvm/parameters/nohv_rewind_adaptive" \
              "KVM_NOHV_HPET_FASTPATH:/sys/module/kvm/parameters/nohv_hpet_fastpath" \
              "KVM_NOHV_TF_DBFIX:/sys/module/kvm_intel/parameters/nohv_tf_dbfix" \
              "KVM_NESTED:/sys/module/kvm_intel/parameters/nested"; do
      k="${kv%%:*}"; p="${kv#*:}"
      printf '%s=%s\n' "$k" "$(cat "$p" 2>/dev/null)"
    done
    printf 'QEMU_PID=%s\n' "$PID"
    printf 'QEMU_EXE=%s\n' "$(readlink -f /proc/$PID/exe 2>/dev/null)"
    printf 'QEMU_EXE_SHA256=%s\n' "$($SUDO sha256sum "$(readlink -f /proc/$PID/exe 2>/dev/null)" 2>/dev/null | awk '{print $1}')"
  } > "$EV/host_invariants.txt"

  # 3) guest CPU identity / State A gate (single guest ps1, split into contract files)
  run_guest_ps1 "$GUEST_PS1" "$EV/guest_cpu_raw.out" 240 120 180 cpu
  split_guest_sections "$EV/guest_cpu_raw.out"

  # 4) 5 tool runs (i630 scripts read-only; timeout tuned for al-khaser ~120s+)
  run_guest_ps1 "$I630_TOOLS/i630_tool_nohv.ps1" "$EV/five_tool/StateA_nohv33.out" 120 60 90 nohv
  stamp "$EV/five_tool/StateA_nohv33.out"
  run_guest_ps1 "$I630_TOOLS/i630_tool_pafish.ps1" "$EV/five_tool/StateA_pafish64.out" 120 60 90 pafish
  stamp "$EV/five_tool/StateA_pafish64.out"
  run_guest_ps1 "$I630_TOOLS/i630_tool_hvdet.ps1" "$EV/five_tool/StateA_hvdet64.out" 120 60 90 hvdet
  stamp "$EV/five_tool/StateA_hvdet64.out"
  run_guest_ps1 "$I630_TOOLS/i630_tool_vmp.ps1" "$EV/five_tool/StateA_vmpcheck.out" 120 60 90 vmp
  stamp "$EV/five_tool/StateA_vmpcheck.out"
  run_guest_ps1 "$I630_TOOLS/i630_tool_alk.ps1" "$EV/five_tool/StateA_alkhaser.out" 300 240 300 alk
  stamp "$EV/five_tool/StateA_alkhaser.out"
  if [ -f "$PROBE_ANOMALY" ]; then
    run_guest_ps1 "$PROBE_ANOMALY" "$EV/five_tool/StateA_anomaly.txt" 180 90 120 anomaly || true
    stamp "$EV/five_tool/StateA_anomaly.txt"
  fi

  # 5) GPU regression (workcopy guest-check; status/cuda/drivers)
  ("$WORK/guest-check" status 2>&1 | tee "$EV/gpu/status_first.txt" >/dev/null); rc=$?
  printf 'HK_EXIT=%s\n' "$rc" >> "$EV/gpu/status_first.txt"; stamp "$EV/gpu/status_first.txt"
  ("$WORK/guest-check" cuda 2>&1 | tee "$EV/gpu/cuda_first.txt" >/dev/null); rc=$?
  printf 'HK_EXIT=%s\n' "$rc" >> "$EV/gpu/cuda_first.txt"; stamp "$EV/gpu/cuda_first.txt"
  ("$WORK/guest-check" drivers 2>&1 | tee "$EV/gpu/drivers_first.txt" >/dev/null); rc=$?
  printf 'HK_EXIT=%s\n' "$rc" >> "$EV/gpu/drivers_first.txt"; stamp "$EV/gpu/drivers_first.txt"

  echo "WINDOW_COLLECT_DONE ev=$EV"
  echo "NEXT: python3 $HERE/eval_stateA_541n.py --ev $EV --write --json-out $EV/eval_result.json --tier $TIER --expected-sig $EXPECTED_SIG"
  exit 0
fi

# -------------------------------------------------------------- phase post
if [ "$PHASE" = "post" ]; then
  {
    printf 'RESIDUAL_TS=%s\n' "$TS"
    printf 'PROC_QEMU_COUNT=%s\n' "$(pgrep -c -x qemu-system-x86 2>/dev/null || true)"
    printf 'PROC_SWTPM_COUNT=%s\n' "$(pgrep -c -x swtpm 2>/dev/null || true)"
    if fuser "$T10/i585-ab/window.lock" >/dev/null 2>&1; then printf 'LOCK_WINDOW=HELD\n'; else printf 'LOCK_WINDOW=FREE\n'; fi
    if fuser "$T10/i585-ab/measure.lock" >/dev/null 2>&1; then printf 'LOCK_MEASURE=HELD\n'; else printf 'LOCK_MEASURE=FREE\n'; fi
    for port in 5901 33389 45987 3389 5985; do
      if ss -lntH 2>/dev/null | grep -qE ":$port\\b"; then printf 'PORT_%s=held\n' "$port"; else printf 'PORT_%s=free\n' "$port"; fi
    done
    vfio_ok=1
    for f in 0 1 2 3; do
      p="/sys/bus/pci/devices/0000:03:00.$f"
      drv="$(basename "$(readlink -f "$p/driver" 2>/dev/null)" 2>/dev/null)"
      grp="$(basename "$(readlink -f "$p/iommu_group" 2>/dev/null)" 2>/dev/null)"
      [ "$drv" = "vfio-pci" ] && [ "$grp" = "46" ] || vfio_ok=0
    done
    printf 'VFIO_4X_OK=%s\n' "$vfio_ok"
    printf 'GROUP46_COUNT=%s\n' "$(ls -1 /sys/kernel/iommu_groups/46/devices/ 2>/dev/null | wc -l)"
    printf 'DEV_VFIO46=%s\n' "$([ -c /dev/vfio/46 ] && echo 1 || echo 0)"
    printf 'DEV_KVM=%s\n' "$([ -c /dev/kvm ] && echo 1 || echo 0)"
    printf 'ARX_ACTIVE=%s\n' "$(systemctl is-active rayai 2>/dev/null)"
    printf 'ARX_HTTP=%s\n' "$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8787/ 2>/dev/null)"
    printf 'KALI_CHROOT=%s\n' "$($SUDO chroot /opt/kali-rootfs /bin/true 2>/dev/null && echo KALI_OK || echo FAIL)"
    printf 'DISK_STAT_MATCH=%s\n' "$([ "$(stat -c '%d:%i:%s:%Y:%Z' /home/win11-vm/win11.qcow2 2>/dev/null)" = "$($SUDO cat "$WORK/baseline/disk.stat" 2>/dev/null | tr -d '\n')" ] && echo 1 || echo 0)"
    printf 'RUN_SH_SHA=%s\n' "$($SUDO sha256sum "$WORK/run.sh" 2>/dev/null | awk '{print $1}')"
    if $SUDO test -e "$WORK/GUARD_WINDOW_OPEN"; then printf 'GUARD_MARKER=present\n'; else printf 'GUARD_MARKER=absent\n'; fi
  } > "$EV/preflight/residual_check.txt"
  python3 "$PREFLIGHT_SEL" 2>&1 | tee "$EV/preflight/preflight_541n_post.txt" >/dev/null
  rc=${PIPESTATUS[0]}
  printf 'PREFLIGHT_RC=%s\n' "$rc" >> "$EV/preflight/preflight_541n_post.txt"
  host_snapshot "$EV/preflight/host_state_post.txt"
  echo "RESIDUAL_CHECK_DONE -> $EV/preflight/residual_check.txt"
  exit 0
fi
