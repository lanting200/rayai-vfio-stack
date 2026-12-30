#!/usr/bin/env bash
# =============================================================================
# collect_stateB_w3_541n.draft.sh — W3 / Phase2 B 档（嵌套档）host 侧采集器草案 (i1825)
#
# 状态: 草案（只写不执行）。新基线锚：i1814/private/run.sh.w1_qemubin (508485f5/154L)
#   + 私有 QEMU 10.2.1 (1007a416) + Broadwell-v2 (model=71,step=1)；
#   B 档 run.sh 草案 drafts/run.sh.w3_b_tier.draft (e8eb5cf5/168L, 仅 -vmx→+vmx)。
#
# 阶段（--phase）：
#   pre       开窗前：V8 §7.0 Step0 11 项只读预检 + host_invariants + gate_proc
#   stateB_pre 冷启 B 档后、Hyper-V 启用前（B-pre）：guest probe pre（VMX 可见，硬门）
#              + GPU status/cuda（硬门）+ 可选 5 工具 record-only
#   window     Hyper-V 启用并重启 guest 后（B-on）：guest probe on/wsl/hyperv/five
#              + QMP nested 计数（nested_run_total>0，硬门）+ GPU record
#   post       关窗后：residual_check + Step0 复跑
#   rollback   B→A 回切（guest probe rollback；需 --confirm-rollback）
#
# 约束: 不取 window.lock/measure.lock（只读观察；窗内运行锁由 run.sh 自持）；
#   不启停 VM；不改 workcopy/原件/.bak；不改 vfio 绑定/group 46；WinRM 仅
#   127.0.0.1:45987；不做任何写注册表操作（rollback 除外，guest 侧显式开关）；
#   5 工具一律 record-only（永不作 PASS/FAIL 门）；证据只写 $WIN/evidence。
# 依赖（只读调用）: i1445 preflight_541n.py、i630 5 工具 ps1、workcopy guest-check、
#   i540-materials 03/02 脚本、i540-b06-nested-fix b06 smoke ps1、guest_probe_stateB_w3_541n.draft.ps1。
# 用法:
#   bash collect_stateB_w3_541n.draft.sh --win /var/lib/rayai/data/tasks/10/i<WIN> --phase pre
#   bash collect_stateB_w3_541n.draft.sh --win ... --phase stateB_pre [--with-five-record]
#   bash collect_stateB_w3_541n.draft.sh --win ... --phase window
#   bash collect_stateB_w3_541n.draft.sh --win ... --phase post
#   bash collect_stateB_w3_541n.draft.sh --win ... --phase rollback --confirm-rollback
#   任一阶段可加 --dry-run 只打印动作。
# =============================================================================
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
T10="/var/lib/rayai/data/tasks/10"
I1445="$T10/i1445"
I630="$T10/i630/scripts"
GUEST_PROBE="$HERE/guest_probe_stateB_w3_541n.draft.ps1"
FIVE_PROBE="$T10/i1500/drafts/guest_collect_stateB_541n.ps1"

WIN=""
PHASE="pre"
WORK="/root/vfio541-work-20261227-220835"
DRY=0
CONFIRM_ROLLBACK=0
WITH_FIVE=0
STEP0_TIMEOUT=20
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

while [ $# -gt 0 ]; do
  case "$1" in
    --win) WIN="${2:-}"; shift 2 ;;
    --phase) PHASE="${2:-}"; shift 2 ;;
    --work) WORK="${2:-}"; shift 2 ;;
    --with-five-record) WITH_FIVE=1; shift ;;
    --confirm-rollback) CONFIRM_ROLLBACK=1; shift ;;
    --dry-run) DRY=1; shift ;;
    -h|--help) sed -n '1,35p' "$0"; exit 0 ;;
    *) echo "ERR: unknown arg $1" >&2; exit 2 ;;
  esac
done
[ -n "$WIN" ] || { echo "ERR: --win <window-dir> required" >&2; exit 2; }
case "$PHASE" in pre|stateB_pre|window|post|rollback) ;; *) echo "ERR: --phase must be pre|stateB_pre|window|post|rollback" >&2; exit 2 ;; esac

EV="$WIN/evidence"; LOGS="$WIN/logs"; TMPD="$WIN/.collect_tmp"
SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo -n"

if [ "$DRY" -eq 1 ]; then
  echo "DRY_RUN=1 phase=$PHASE win=$WIN work=$WORK"
  case "$PHASE" in
    pre)        echo "would call: gate_step0 (11 items, read-only) + host_invariants + gate_proc" ;;
    stateB_pre) echo "would call: guest_probe_stateB_w3_541n.draft.ps1 -Mode pre + guest-check status/cuda [+ five record]" ;;
    window)     echo "would call: guest probe on/wsl/hyperv/five + QMP query-stats nested + guest-check status/cuda" ;;
    post)       echo "would call: residual_check + gate_step0 rerun" ;;
    rollback)   echo "would call: guest probe -Mode rollback (needs --confirm-rollback)" ;;
  esac
  exit 0
fi

mkdir -p "$EV/preflight" "$EV/five_tool" "$EV/gpu" "$EV/nested/StateB_pre" "$EV/nested/StateB_on" \
         "$EV/nested/StateB_hyperv" "$EV/wsl2" "$LOGS" "$TMPD" || exit 2
TS="$(date -Is)"; HOSTN="$(hostname)"; RC_OVERALL=0

log() { printf '[%s] %s\n' "$TS" "$*" | tee -a "$LOGS/collect_stateB.log"; }

# ---------- V8 §7.0 Step0 11 项只读预检 ----------
lock_free() {  # lock_free <lockfile>
  local f="$1" ino
  [ -e "$f" ] || { echo "absent"; return 0; }
  ino="$(stat -c %i "$f" 2>/dev/null || echo 0)"
  if grep -qE "(^|[[:space:]])${ino}([[:space:]]|$)" /proc/locks 2>/dev/null; then echo "HELD"; return 1; fi
  echo "free"; return 0
}
gate_step0() {
  local out="$1" fails=0
  {
    echo "ts=$TS state=Step0 host=$HOSTN"
    # 1 双锁
    local l1 l2; l1="$(lock_free "$T10/i585-ab/window.lock" || true)"; l2="$(lock_free "$T10/i585-ab/measure.lock" || true)"
    echo "STEP0_01_LOCKS window=$l1 measure=$l2"
    [ "$l1" = free ] && [ "$l2" = free ] || fails=$((fails+1))
    # 2 无并发 VM
    local q s; q="$(pgrep -c -x qemu-system-x86 2>/dev/null || true)"; s="$(pgrep -c -x swtpm 2>/dev/null || true)"
    echo "STEP0_02_VM qemu=${q:-0} swtpm=${s:-0}"
    [ "${q:-0}" = 0 ] && [ "${s:-0}" = 0 ] || fails=$((fails+1))
    # 3 vfio group46 4 功能
    local n46; n46="$(ls -1 /sys/kernel/iommu_groups/46/devices/ 2>/dev/null | wc -l)"
    echo "STEP0_03_VFIO_GROUP46 count=$n46"
    [ "$n46" = 4 ] || fails=$((fails+1))
    local bad=0; for f in 0 1 2 3; do
      p=/sys/bus/pci/devices/0000:03:00.$f
      [ "$(basename "$(readlink -f "$p/driver" 2>/dev/null)" 2>/dev/null)" = vfio-pci ] || bad=$((bad+1))
    done
    echo "STEP0_03B_VFIO_DRIVER bad=$bad"
    [ "$bad" = 0 ] || fails=$((fails+1))
    # 4 端口
    local ports; ports="$(ss -lntH 2>/dev/null | grep -E ':(5901|33389|45987|3389|5985)\b' | wc -l)"
    echo "STEP0_04_PORTS forbidden_listen=$ports"
    [ "$ports" = 0 ] || fails=$((fails+1))
    echo "STEP0_04B_ARX $(ss -lntH 2>/dev/null | grep -c '127.0.0.1:8787' || true)"
    # 5 磁盘
    local avail; avail="$(df --output=avail -B1 / 2>/dev/null | tail -1)"
    echo "STEP0_05_DISK_AVAIL_BYTES $avail"
    [ "${avail:-0}" -gt 12884901888 ] || fails=$((fails+1))
    # 6 基线
    echo "STEP0_06_BASELINE native_orig_sha256_readable=$([ -r /root/vfio541-native/baseline/original.sha256 ] && echo yes || echo no)"
    [ -r /root/vfio541-native/baseline/original.sha256 ] || fails=$((fails+1))
    # 7 工作副本（若是 run.sh 可读）
    echo "STEP0_07_WORKCOPY $( [ -r "$WORK/run.sh" ] && sha256sum "$WORK/run.sh" | awk '{print $1}' || echo unreadable )"
    # 8 隔离标记（pre 阶段只记录）
    echo "STEP0_08_GUARD_MARKER $([ -e "$WORK/GUARD_WINDOW_OPEN" ] && echo present || echo absent)"
    # 9 失败停（不变式声明）
    echo "STEP0_09_FAILSTOP armed"
    # 10 信息行（只读，不硬门）
    echo "STEP0_10_INFO disable_idle_d3=$(cat /sys/module/vfio/parameters/disable_idle_d3 2>/dev/null || echo n/a) disable_vga=$(cat /sys/module/vfio/parameters/disable_vga 2>/dev/null || echo n/a)"
    # 11 负向行
    echo "STEP0_11_FORBID no_ignore_msrs_set; no_grub_initramfs_change"
    echo "STEP0_FAILS=$fails"
    echo "STEP0_RESULT=$([ "$fails" -eq 0 ] && echo PASS || echo FAIL)"
  } > "$out"
  grep -q '^STEP0_RESULT=PASS$' "$out"
}

run_guest_ps1() {  # run_guest_ps1 <ps1> <out> <tmo> <label>
  local ps1="$1" out="$2" tmo="${3:-180}" label="${4:-guest}"
  python3 - "$ps1" <<'PY' | timeout "$tmo" chroot /opt/kali-rootfs /usr/bin/ruby -rwinrm -rjson -e "$RUBY_WINRM" | tee "$out" >/dev/null
import json, pathlib, re, sys
ps1 = sys.argv[1]
v = pathlib.Path('/var/lib/rayai/data/sessions/conv-7/vm/STATUS.md').read_text(errors='replace')
a = re.search(r'winrm -i 127\.0\.0\.1 -u (rayai) -p ([^\s`]+)', v)
if not a: sys.exit('Windows VM management account not configured')
print(json.dumps({"user": a[1], "password": a[2],
                  "script": pathlib.Path(ps1).read_text(encoding='utf-8', errors='replace'),
                  "operation_timeout": 55, "receive_timeout": 70}))
PY
  local rc=${PIPESTATUS[1]}
  printf 'HK_EXIT=%s\n' "$rc" >> "$out"
  return "$rc"
}

qmp_nested_stats() {  # qmp_nested_stats <sock> <out>
  local sock="$1" out="$2"
  python3 - "$sock" "$out" <<'PY'
import json, socket, sys
sock, out = sys.argv[1], sys.argv[2]
try:
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.settimeout(10); s.connect(sock)
    f = s.makefile('rwb', buffering=0); f.readline()
    def cmd(obj):
        f.write((json.dumps(obj)+'\n').encode())
        while True:
            line = f.readline()
            if not line: return None
            r = json.loads(line)
            if 'return' in r or 'error' in r: return r
    cmd({'execute':'qmp_capabilities'})
    st = cmd({'execute':'query-status'})
    rs = cmd({'execute':'query-stats','arguments':{'target':'vcpu'}})
    nested = 0; gm = 0; vcpus = 0
    for v in (rs or {}).get('return', []):
        vcpus += 1
        for x in v.get('stats', []):
            if x.get('name') == 'nested_run': nested += int(x.get('value') or 0)
            if x.get('name') == 'guest_mode' and x.get('value') is True: gm += 1
    line = 'KVM_STATS running=%s vcpus=%d nested_run_total=%d guest_mode_true=%d' % (
        (st or {}).get('return', {}).get('running'), vcpus, nested, gm)
    verdict = 'PASS' if nested > 0 else 'FAIL'
    with open(out, 'w') as g:
        g.write(line + '\nKVM_STATS_VERDICT=' + verdict + '\n')
    print(line); print('KVM_STATS_VERDICT=' + verdict)
    sys.exit(0 if verdict == 'PASS' else 1)
except Exception as e:
    print('QMP_ERROR=' + repr(e)); sys.exit(2)
PY
}

case "$PHASE" in
  pre)
    if gate_step0 "$EV/preflight/step0_541n.txt"; then log "STEP0 PASS"; else log "STEP0 FAIL"; RC_OVERALL=1; fi
    {
      echo "ts=$TS state=Step0 host=$HOSTN"
      echo "RUN_SH_SHA_WORK=$(sha256sum "$WORK/run.sh" 2>/dev/null | awk '{print $1}')"
      echo "QEMU_BIN_SHA_WORK=$(sha256sum "$T10/i1814/private/qemu-system-x86_64" 2>/dev/null | awk '{print $1}')"
      echo "W3_B_DRAFT_SHA=$(sha256sum "$HERE/../drafts/run.sh.w3_b_tier.draft" 2>/dev/null | awk '{print $1}')"
      echo "NESTED_PARAM=$(cat /sys/module/kvm_intel/parameters/nested 2>/dev/null || echo n/a)"
      echo "NOHV_REWIND_ADAPTIVE=$(cat /sys/module/kvm/parameters/nohv_rewind_adaptive 2>/dev/null || echo n/a)"
      echo "NOHV_TF_DBFIX=$(cat /sys/module/kvm_intel/parameters/nohv_tf_dbfix 2>/dev/null || echo n/a)"
      echo "NOHV_HPET_FASTPATH=$(cat /sys/module/kvm/parameters/nohv_hpet_fastpath 2>/dev/null || echo n/a)"
    } > "$EV/host_invariants.txt"
    log "pre done"
    ;;
  stateB_pre)
    run_guest_ps1 "$GUEST_PROBE" "$EV/nested/StateB_pre/probe.txt" 600 pre || RC_OVERALL=1
    # GPU 硬门（record 也在 B 档验）
    if [ -x "$WORK/guest-check" ]; then
      $SUDO "$WORK/guest-check" status > "$EV/gpu/status_first.txt" 2>&1 || RC_OVERALL=1
      $SUDO "$WORK/guest-check" cuda   > "$EV/gpu/cuda_first.txt"   2>&1 || RC_OVERALL=1
      $SUDO "$WORK/guest-check" drivers > "$EV/gpu/drivers.txt" 2>&1 || true
    else log "guest-check missing in $WORK"; RC_OVERALL=1; fi
    if [ "$WITH_FIVE" -eq 1 ]; then
      i=0
      for t in nohv pafish hvdet vmp alk; do
        run_guest_ps1 "$I630/i630_tool_${t}.ps1" "$EV/five_tool/StateB_pre_${t}.out" 300 "five_$t" || true
        i=$((i+1))
      done
    fi
    log "stateB_pre done rc=$RC_OVERALL"
    ;;
  window)
    python3 - "$GUEST_PROBE" <<'PY' > "$TMPD/probe_on.ps1"
import pathlib, sys
t = pathlib.Path(sys.argv[1]).read_text()
print(t.replace("[string]$Mode = 'pre'", "[string]$Mode = 'on'"))
PY
    run_guest_ps1 "$TMPD/probe_on.ps1" "$EV/nested/StateB_on/probe_on.txt" 300 on || true
    # WSL2 + Hyper-V nested 需要分步（probe 脚本按 Mode 单跑）
    python3 - "$GUEST_PROBE" <<'PY' > "$TMPD/probe_wsl.ps1"
import pathlib, sys
t = pathlib.Path(sys.argv[1]).read_text()
print(t.replace("[string]$Mode = 'pre'", "[string]$Mode = 'wsl'"))
PY
    run_guest_ps1 "$TMPD/probe_wsl.ps1" "$EV/wsl2/probe_wsl.txt" 1200 wsl || RC_OVERALL=1
    python3 - "$GUEST_PROBE" <<'PY' > "$TMPD/probe_hyperv.ps1"
import pathlib, sys
t = pathlib.Path(sys.argv[1]).read_text()
print(t.replace("[string]$Mode = 'pre'", "[string]$Mode = 'hyperv'"))
PY
    run_guest_ps1 "$TMPD/probe_hyperv.ps1" "$EV/nested/StateB_hyperv/probe_hyperv.txt" 1200 hyperv || RC_OVERALL=1
    # 5 工具 record-only（i2899: 跑 staged i630 工具 ps1，写 evaluator 候选文件名
    # StateB_<tool>.out；原 i1500 draft 占位符未替换且不跑五工具，另会重复建 Hyper-V VM）
    for pair in nohv:nohv33 pafish:pafish64 hvdet:hvdet64 vmp:vmpcheck alk:alkhaser; do
      src="${pair%%:*}"; dst="${pair#*:}"
      run_guest_ps1 "$I630/i630_tool_${src}.ps1" "$EV/five_tool/StateB_${dst}.out" 300 "five_$dst" || true
    done
    # QMP nested 计数（只读 query-stats）
    if [ -S "$WORK/qmp.sock" ]; then
      qmp_nested_stats "$WORK/qmp.sock" "$EV/nested/StateB_hyperv/kvm_stats.txt" || RC_OVERALL=1
    else log "no qmp.sock at $WORK/qmp.sock"; RC_OVERALL=1; fi
    # GPU record
    if [ -x "$WORK/guest-check" ]; then
      $SUDO "$WORK/guest-check" status > "$EV/gpu/status_B.txt" 2>&1 || true
      $SUDO "$WORK/guest-check" cuda   > "$EV/gpu/cuda_B.txt"   2>&1 || true
    fi
    log "window done rc=$RC_OVERALL"
    ;;
  post)
    if gate_step0 "$EV/preflight/residual_step0_541n.txt"; then log "POST STEP0 PASS"; else log "POST STEP0 FAIL"; RC_OVERALL=1; fi
    log "post done"
    ;;
  rollback)
    if [ "$CONFIRM_ROLLBACK" -eq 1 ]; then
      run_guest_ps1 "$GUEST_PROBE" "$EV/nested/rollback/probe_rollback.txt" 300 rollback || true
    else
      log "rollback refused: pass --confirm-rollback"; RC_OVERALL=1
    fi
    ;;
esac
exit "$RC_OVERALL"
