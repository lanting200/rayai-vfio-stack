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
# i2469 patch (r4, DRAFT — non-applied):
#   B) pre-pafish settle: host quiet gate (QWC d5b40aca + GATE d14978d8) -> guest idle ps1
#      (o_w1_5_guest.ps1 Mode=idle) -> >=60s settle -> quiet re-check -> MAIN pafish FIRST
#      (before guest_cpu_raw / nohv33 / hvdet / vmp / alk).  Threshold INTERVAL >=60 fail-closed.
#   A) full raw 89-line dump presence recorded from patched tools_eof ps1 (PAFRAW= lines,
#      PAFISH_RAW_LINES); observability only — evaluator literal counts (89/52/6/0) untouched.
#   C) NO automatic retry in this collector (default fail-closed); retry/dual-sample rule
#      is a DRAFT only (i2469/RETRY_RULE_DRAFT_i2469.md) and requires explicit owner ruling.
#   Output contract of the evaluator read path (StateA_pafish64.out) is unchanged.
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
# --- i2238 sha-pin closure for collector-executed sidecars (fail-closed exit 20) ---
GUEST_PS1_SHA="1746cd50a32fea8bf2b8c34a864dbd41071e58d20fb09bb74cf40c002a885868"  # i2648: CPU-Z bounded guest ps1
PROBE_ANOMALY_SHA="ec2670aaa5fa25bfd748c09cda5a679c15ab656101da11eba176fa96847e8ed1"
# --- i2469: pre-pafish settle assets (identical to i1983 quiet retest / executor QWC+GATE) ---
QWC="$T10/i1918/scripts/quiet_window_check.py"
QWC_SHA="d5b40acad2f372c47dc656c13a7464ad89e7bf2fa6ccbf1841559793bcd1ab3a"
GATE="$T10/i1983/scripts/gate_check_v2_formal_1815_i1983.py"
GATE_SHA="d14978d8c09e41601d4b2f7edb6cd1b4a66404e61e659fe72f4ca149be8eca6d"
IDLE_PS1="$T10/i1918/scripts/o_w1_5_guest.ps1"
IDLE_SHA="e6f759804d75fa2ef1753a7f8abded0b2a153ecc217b2aafa4e09dcbc3505430"
GUEST_CHECK_SHA="dc5f442b4a78cac36e776b0d4d8c6361561de9d8602f9a016fd6ef0493663d5f"  # i2648: guest-check exe-criterion fix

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
# i2469 candidate B: guest idle + >=60s settle BEFORE the main pafish sample
PAFISH_SETTLE_SEC="${PAFISH_SETTLE_SEC:-60}"
# i2469 candidate A: 0=record-only (observability), 1=fail-closed when PAFISH_RAW_LINES!=89
PAFISH_REQUIRE_RAW89="${PAFISH_REQUIRE_RAW89:-0}"

# i2625 (NON-APPLIED draft): bounded WinRM retry + bounded quiet resample.
#   Baseline behaviour: ONE WinRM attempt per call, rc ignored by callers; a 76B
#   "HK_EXIT=1" stub still satisfied the executor's `-s` evidence check.
#   New: retry transient transport failures (rc=124 or rc!=0 WITHOUT a "PS_EXIT="
#   line) up to WINRM_MAX_ATTEMPTS (1..5, default 3), interval WINRM_RETRY_INTERVAL
#   (0..60s, default 15), bounded by WINRM_RETRY_BUDGET_SEC wall clock per call
#   (0..1800s, default 480).  Required calls exhausted -> "FAIL_CLOSED: WinRM <label>"
#   + exit 20.  All attempts kept as <out>.try<k> + <out>.winrm_attempts.log.
#   pre_pafish quiet gate: bounded resample (same QWC/GATE, criterion unchanged)
#   PAFISH_QUIET_RESAMPLE_ATTEMPTS (1..12, default 6), PAFISH_QUIET_RESAMPLE_INTERVAL
#   (0..60s, default 10).  No threshold/expectation/-vmx value is changed.
WINRM_MAX_ATTEMPTS="${WINRM_MAX_ATTEMPTS:-3}"
WINRM_RETRY_INTERVAL="${WINRM_RETRY_INTERVAL:-15}"
WINRM_RETRY_BUDGET_SEC="${WINRM_RETRY_BUDGET_SEC:-auto}"  # i2648: auto = MAX*TMO+(MAX-1)*INT (was 480)
PAFISH_QUIET_RESAMPLE_ATTEMPTS="${PAFISH_QUIET_RESAMPLE_ATTEMPTS:-6}"
PAFISH_QUIET_RESAMPLE_INTERVAL="${PAFISH_QUIET_RESAMPLE_INTERVAL:-10}"
WINRM_EXHAUSTED=0
# i2648: BOUNDED guest CPU-Z / cpu step (window22: CPU-Z hung inside guest_collect_stateA;
# the 190 s partial call was followed by 6 WinRM timeouts and the whole window was lost).
# A single-step timeout/failure records PARTIAL/缺证 and CONTINUES to the next tool.
# Bounds: CPU_STEP_MAX_ATTEMPTS 1..3 (default 1), CPU_STEP_BUDGET_SEC 0..1200 (default 300).
# No threshold / expectation / -vmx value is changed; evidence gate stays fail-closed.
CPU_STEP_MAX_ATTEMPTS="${CPU_STEP_MAX_ATTEMPTS:-1}"
CPU_STEP_BUDGET_SEC="${CPU_STEP_BUDGET_SEC:-300}"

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
    --pafish-settle-sec) PAFISH_SETTLE_SEC="${2:-}"; shift 2 ;;
    -h|--help) sed -n '1,30p' "$0"; exit 0 ;;
    *) echo "ERR: unknown arg $1" >&2; exit 2 ;;
  esac
done
[ -n "$WIN" ] || { echo "ERR: --win <window-dir> required" >&2; exit 2; }
case "$PAFISH_SETTLE_SEC" in ''|*[!0-9]*) echo "ERR: --pafish-settle-sec must be integer >=60" >&2; exit 2 ;; esac
[ "$PAFISH_SETTLE_SEC" -ge 60 ] || { echo "ERR: --pafish-settle-sec must be >=60 (got $PAFISH_SETTLE_SEC)" >&2; exit 2; }
case "$PHASE" in pre|window|post) ;; *) echo "ERR: --phase must be pre|window|post" >&2; exit 2 ;; esac
case "$TIER" in XSAVE_EXPOSED) ;; *) echo "ERR: --tier must be XSAVE_EXPOSED (canonical A档 gate; A0 28P/2S is deprecated and FAILs under the A档 gate)" >&2; exit 2 ;; esac
case "$EXPECTED_SIG" in 00040671|000306d2|auto|000206c2) ;; *) echo "ERR: --expected-sig must be auto|000306d2|00040671|000206c2" >&2; exit 2 ;; esac
if [ "$EXPECTED_SIG" = "auto" ]; then
  echo "WARN: --expected-sig auto (pre-C-1 trap): auto hitting 0x000306D2 -> WARN/TBD pre-C-1, NOT a C-1 PASS; set --expected-sig 00040671 for the C-1 window" >&2
fi

# i2625: validate bounded retry/resample settings (fail-closed on invalid values)
for _v in "$WINRM_MAX_ATTEMPTS" "$WINRM_RETRY_INTERVAL" \
          "$PAFISH_QUIET_RESAMPLE_ATTEMPTS" "$PAFISH_QUIET_RESAMPLE_INTERVAL"; do
  case "$_v" in ''|*[!0-9]*) echo "FAIL_CLOSED: invalid retry/resample setting ($_v)" >&2; exit 20 ;; esac
done
[ "$WINRM_MAX_ATTEMPTS" -ge 1 ] && [ "$WINRM_MAX_ATTEMPTS" -le 5 ] || { echo "FAIL_CLOSED: WINRM_MAX_ATTEMPTS out of bounds 1..5 ($WINRM_MAX_ATTEMPTS)" >&2; exit 20; }
[ "$WINRM_RETRY_INTERVAL" -le 60 ] || { echo "FAIL_CLOSED: WINRM_RETRY_INTERVAL out of bounds 0..60 ($WINRM_RETRY_INTERVAL)" >&2; exit 20; }
# i2648: WINRM_RETRY_BUDGET_SEC may be 'auto' (per-call: MAX*TMO+(MAX-1)*INT, <=1800);
# an explicit value is validated per call in run_guest_ps1 (numeric, <=1800, >= TMO+INT+TMO).
case "$WINRM_RETRY_BUDGET_SEC" in auto|'') ;; ''|*[!0-9]*) echo "FAIL_CLOSED: invalid WINRM_RETRY_BUDGET_SEC=$WINRM_RETRY_BUDGET_SEC" >&2; exit 20 ;; esac
if [ "$WINRM_RETRY_BUDGET_SEC" != "auto" ] && [ "$WINRM_RETRY_BUDGET_SEC" != "" ]; then
  [ "$WINRM_RETRY_BUDGET_SEC" -le 1800 ] || { echo "FAIL_CLOSED: WINRM_RETRY_BUDGET_SEC out of bounds 0..1800 ($WINRM_RETRY_BUDGET_SEC)" >&2; exit 20; }
fi
[ "$PAFISH_QUIET_RESAMPLE_ATTEMPTS" -ge 1 ] && [ "$PAFISH_QUIET_RESAMPLE_ATTEMPTS" -le 12 ] || { echo "FAIL_CLOSED: PAFISH_QUIET_RESAMPLE_ATTEMPTS out of bounds 1..12 ($PAFISH_QUIET_RESAMPLE_ATTEMPTS)" >&2; exit 20; }
[ "$PAFISH_QUIET_RESAMPLE_INTERVAL" -le 60 ] || { echo "FAIL_CLOSED: PAFISH_QUIET_RESAMPLE_INTERVAL out of bounds 0..60 ($PAFISH_QUIET_RESAMPLE_INTERVAL)" >&2; exit 20; }
case "$CPU_STEP_MAX_ATTEMPTS" in ''|*[!0-9]*) echo "FAIL_CLOSED: invalid CPU_STEP_MAX_ATTEMPTS=$CPU_STEP_MAX_ATTEMPTS" >&2; exit 20 ;; esac
case "$CPU_STEP_BUDGET_SEC" in ''|*[!0-9]*) echo "FAIL_CLOSED: invalid CPU_STEP_BUDGET_SEC=$CPU_STEP_BUDGET_SEC" >&2; exit 20 ;; esac
[ "$CPU_STEP_MAX_ATTEMPTS" -ge 1 ] && [ "$CPU_STEP_MAX_ATTEMPTS" -le 3 ] || { echo "FAIL_CLOSED: CPU_STEP_MAX_ATTEMPTS out of bounds 1..3 ($CPU_STEP_MAX_ATTEMPTS)" >&2; exit 20; }
[ "$CPU_STEP_BUDGET_SEC" -le 1200 ] || { echo "FAIL_CLOSED: CPU_STEP_BUDGET_SEC out of bounds 0..1200 ($CPU_STEP_BUDGET_SEC)" >&2; exit 20; }
if [ "$CPU_STEP_MAX_ATTEMPTS" -ge 2 ] && [ "$CPU_STEP_BUDGET_SEC" -lt 750 ]; then
  echo "FAIL_CLOSED: CPU_STEP_BUDGET_SEC=$CPU_STEP_BUDGET_SEC < 750 (TMO 240 + interval 15 + TMO 240; one retry impossible)" >&2
  exit 20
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

sha_of() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }
assert_own_assets() {
  local bad=0 got
  if [ ! -f "$GUEST_PS1" ]; then echo "ASSET_SHA_FAIL guest_ps1 missing=$GUEST_PS1" >&2; bad=1
  else got="$(sha_of "$GUEST_PS1")"; [ "$got" = "$GUEST_PS1_SHA" ] || { echo "ASSET_SHA_FAIL guest_ps1 sha=$got want=$GUEST_PS1_SHA" >&2; bad=1; }; fi
  if [ -f "$PROBE_ANOMALY" ]; then got="$(sha_of "$PROBE_ANOMALY")"; [ "$got" = "$PROBE_ANOMALY_SHA" ] || { echo "ASSET_SHA_FAIL probe_anomaly sha=$got want=$PROBE_ANOMALY_SHA" >&2; bad=1; }; fi
  if [ -f "$WORK/guest-check" ]; then got="$(sha_of "$WORK/guest-check")"; [ "$got" = "$GUEST_CHECK_SHA" ] || { echo "ASSET_SHA_FAIL guest_check sha=$got want=$GUEST_CHECK_SHA" >&2; bad=1; }; fi
  if [ ! -f "$QWC" ]; then echo "ASSET_SHA_FAIL qwc missing=$QWC" >&2; bad=1
  else got="$(sha_of "$QWC")"; [ "$got" = "$QWC_SHA" ] || { echo "ASSET_SHA_FAIL qwc sha=$got want=$QWC_SHA" >&2; bad=1; }; fi
  if [ ! -f "$GATE" ]; then echo "ASSET_SHA_FAIL gate missing=$GATE" >&2; bad=1
  else got="$(sha_of "$GATE")"; [ "$got" = "$GATE_SHA" ] || { echo "ASSET_SHA_FAIL gate sha=$got want=$GATE_SHA" >&2; bad=1; }; fi
  if [ ! -f "$IDLE_PS1" ]; then echo "ASSET_SHA_FAIL idle_ps1 missing=$IDLE_PS1" >&2; bad=1
  else got="$(sha_of "$IDLE_PS1")"; [ "$got" = "$IDLE_SHA" ] || { echo "ASSET_SHA_FAIL idle_ps1 sha=$got want=$IDLE_SHA" >&2; bad=1; }; fi
  return "$bad"
}
assert_own_assets || exit 20

if [ "$DRY" -eq 1 ]; then
  echo "DRY_RUN=1 phase=$PHASE win=$WIN ev=$EV work=$WORK tier=$TIER expected_sig=$EXPECTED_SIG"
  echo "would NEXT: python3 $HERE/eval_stateA_541n.py --ev $EV --write --json-out $EV/eval_result.json --tier $TIER --expected-sig $EXPECTED_SIG"
  echo "would call: python3 $PREFLIGHT_SEL (phase pre/post)"
  echo "would call: $GUEST_PS1 via WinRM 127.0.0.1:45987 (phase window)"
  echo "would call: $I630_TOOLS/i630_tool_{nohv,pafish,hvdet,vmp,alk}.ps1 via WinRM 127.0.0.1:45987"
  echo "i2469 pre-pafish: quiet_check(QWC) -> guest idle ps1(Mode=idle) -> sleep ${PAFISH_SETTLE_SEC}s -> quiet_check(QWC) -> PAFISH FIRST (before cpu_raw/nohv/hvdet/vmp/alk)"
  echo "i2469 post-pafish: record PAFISH_RAW_LINES (raw89 dump) into five_tool/pafish_raw89_status.txt (PAFISH_REQUIRE_RAW89=${PAFISH_REQUIRE_RAW89})"
  echo "i2469 retry rule: DISABLED by default (no auto-retry; owner ruling required)"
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
  # i2625: bounded retry on transient WinRM transport failures (rc=124 or rc!=0 with
  # no PS_EXIT= line).  Sets WINRM_EXHAUSTED=1 when attempts/budget are exhausted.
  local ps1="$1" out="$2" tmo="${3:-120}" op="${4:-55}" recv="${5:-70}" label="${6:-guest}"
  local attempt=0 rc=0 start_ts elapsed tmp alog="$out.winrm_attempts.log"
  local budget="$WINRM_RETRY_BUDGET_SEC" bmode="explicit" need_next=0
  WINRM_EXHAUSTED=0
  # i2648: budget must COVER the next attempt (retry only if elapsed+INTERVAL+TMO <= budget).
  # default auto = MAX*TMO+(MAX-1)*INTERVAL; explicit < TMO+INT+TMO -> fail-closed.
  if [ "$budget" = "auto" ] || [ -z "$budget" ]; then
    budget=$(( WINRM_MAX_ATTEMPTS * tmo + (WINRM_MAX_ATTEMPTS - 1) * WINRM_RETRY_INTERVAL ))
    [ "$budget" -le 1800 ] || budget=1800
    bmode="auto"
  fi
  case "$budget" in ''|*[!0-9]*) echo "FAIL_CLOSED: invalid WINRM_RETRY_BUDGET_SEC=$budget label=$label" >&2; WINRM_EXHAUSTED=1; return 20 ;; esac
  if [ "$budget" -gt 1800 ]; then echo "FAIL_CLOSED: WINRM_RETRY_BUDGET_SEC out of bounds 0..1800 ($budget) label=$label" >&2; WINRM_EXHAUSTED=1; return 20; fi
  if [ "$WINRM_MAX_ATTEMPTS" -ge 2 ] && [ "$budget" -lt $(( tmo + WINRM_RETRY_INTERVAL + tmo )) ]; then
    echo "FAIL_CLOSED: WINRM_RETRY_BUDGET_SEC=$budget < TMO+interval+TMO=$(( tmo + WINRM_RETRY_INTERVAL + tmo )) label=$label (one retry impossible)" >&2
    WINRM_EXHAUSTED=1; return 20
  fi
  start_ts="$(date +%s)"
  : > "$alog" 2>/dev/null || true
  echo "WINRM_BUDGET label=$label mode=$bmode budget=${budget}s tmo=${tmo}s interval=${WINRM_RETRY_INTERVAL}s max_attempts=$WINRM_MAX_ATTEMPTS" >> "$alog"
  while :; do
    attempt=$((attempt + 1))
    tmp="$out.try$attempt"
    python3 - "$ps1" "$op" "$recv" <<'PY' | timeout "$tmo" chroot /opt/kali-rootfs /usr/bin/ruby -rwinrm -rjson -e "$RUBY_WINRM" > "$tmp"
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
    rc=${PIPESTATUS[1]}
    if [ "$rc" -eq 0 ]; then
      cp -f "$tmp" "$out" 2>/dev/null || true
      printf 'HK_EXIT=0\n' >> "$out"
      echo "WINRM attempt=$attempt/$WINRM_MAX_ATTEMPTS label=$label rc=0 ok" >> "$alog"
      [ "$attempt" -gt 1 ] && echo "WINRM_RETRY_OK label=$label attempts=$attempt" >> "$alog"
      return 0
    fi
    if grep -aq '^PS_EXIT=' "$tmp" 2>/dev/null; then
      cp -f "$tmp" "$out" 2>/dev/null || true
      printf 'HK_EXIT=%s\n' "$rc" >> "$out"
      echo "WINRM attempt=$attempt label=$label rc=$rc PS_EXIT_PRESENT=1 retryable=0" >> "$alog"
      return "$rc"
    fi
    echo "WINRM attempt=$attempt/$WINRM_MAX_ATTEMPTS label=$label rc=$rc retryable=1" >> "$alog"
    if [ "$attempt" -ge "$WINRM_MAX_ATTEMPTS" ]; then
      cp -f "$tmp" "$out" 2>/dev/null || true
      printf 'HK_EXIT=%s\n' "$rc" >> "$out"
      echo "WINRM_EXHAUSTED label=$label attempts=$attempt rc=$rc reason=max_attempts" | tee -a "$alog" >&2
      echo "WINRM_FAIL_CLOSED=1 label=$label attempts=$attempt rc=$rc reason=max_attempts" >> "$alog"
      WINRM_EXHAUSTED=1
      return 20
    fi
    elapsed=$(( $(date +%s) - start_ts ))
    need_next=$(( elapsed + WINRM_RETRY_INTERVAL + tmo ))
    if [ "$need_next" -gt "$budget" ]; then
      cp -f "$tmp" "$out" 2>/dev/null || true
      printf 'HK_EXIT=%s\n' "$rc" >> "$out"
      echo "WINRM_EXHAUSTED label=$label attempts=$attempt rc=$rc reason=budget elapsed=${elapsed}s budget=${budget}s tmo=${tmo}s need_next=${need_next}s" | tee -a "$alog" >&2
      echo "WINRM_FAIL_CLOSED=1 label=$label attempts=$attempt rc=$rc reason=budget" >> "$alog"
      WINRM_EXHAUSTED=1
      return 20
    fi
    echo "WINRM_RETRY label=$label attempt=$attempt rc=$rc wait=${WINRM_RETRY_INTERVAL}s (elapsed=${elapsed}s need_next=${need_next}s budget=${budget}s)" >> "$alog"
    sleep "$WINRM_RETRY_INTERVAL"
  done
}

run_guest_ps1_req() {  # i2625: required call -> FAIL_CLOSED exit 20 when WinRM retries exhausted
  local label="${6:-guest}" rc=0 out
  run_guest_ps1 "$@"; rc=$?
  out="$2"
  if [ "${WINRM_EXHAUSTED:-0}" = "1" ]; then
    { printf 'ts=%s label=%s rc=%s\n' "$(date -Is)" "$label" "$rc"; cat "$out.winrm_attempts.log" 2>/dev/null || true; } >> "$EV/collect_errors.txt" 2>/dev/null || true
    echo "FAIL_CLOSED: WinRM $label exhausted bounded retries (rc=$rc attempts_log=$out.winrm_attempts.log)" | tee -a "$EV/collect_errors.txt" >&2
    WINRM_EXHAUSTED=0
    exit 20
  fi
  return "$rc"
}

run_guest_ps1_bounded() {  # i2648: bounded single step; per-call attempt/budget override (never exits)
  # same positional contract as run_guest_ps1: <ps1> <out> <tmo> <op> <recv> <label>
  local rc=0 out="$2" o_ma="$WINRM_MAX_ATTEMPTS" o_bd="$WINRM_RETRY_BUDGET_SEC" o_ex=0
  o_ex="${WINRM_EXHAUSTED:-0}"
  WINRM_MAX_ATTEMPTS="$CPU_STEP_MAX_ATTEMPTS"
  WINRM_RETRY_BUDGET_SEC="$CPU_STEP_BUDGET_SEC"
  run_guest_ps1 "$@"; rc=$?
  WINRM_MAX_ATTEMPTS="$o_ma"
  WINRM_RETRY_BUDGET_SEC="$o_bd"
  if [ "${WINRM_EXHAUSTED:-0}" = "1" ]; then
    { printf 'ts=%s label=bounded rc=%s WINRM_EXHAUSTED=1 (bounded step; continue)\n' "$(date -Is)" "$rc"; cat "$out.winrm_attempts.log" 2>/dev/null || true; } >> "$EV/collect_errors.txt" 2>/dev/null || true
  fi
  WINRM_EXHAUSTED="$o_ex"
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

# --- i2469 B: pre-pafish quiet gate / guest idle / >=60s settle ---
pre_pafish_quiet() {  # pre_pafish_quiet <label> -> rc 0 quiet, non-zero not quiet/error
  # i2625: bounded resample on transient non-quiet (same QWC/GATE, criterion unchanged)
  local label="$1" attempt=0 qrc=0 adir
  local qdir="$EV/five_tool/pafish_pre_quiet_$label"
  mkdir -p "$qdir"
  while [ "$attempt" -lt "$PAFISH_QUIET_RESAMPLE_ATTEMPTS" ]; do
    attempt=$((attempt + 1))
    adir="$qdir/attempt$attempt"
    mkdir -p "$adir"
    python3 "$QWC" --gate "$GATE" --out "$adir/quiet.json" > "$adir/quiet.txt" 2>&1
    qrc=$?
    echo "QUIET_RC=$qrc" >> "$adir/quiet.txt"
    cp -f "$adir/quiet.json" "$qdir/quiet.json" 2>/dev/null || true
    cp -f "$adir/quiet.txt" "$qdir/quiet.txt" 2>/dev/null || true
    if [ "$qrc" -eq 0 ]; then
      echo "QUIET_RC[$label]=0"
      [ "$attempt" -gt 1 ] && echo "QUIET_RESAMPLE_OK label=$label attempts=$attempt"
      return 0
    fi
    if [ "$qrc" -eq 2 ]; then
      echo "QUIET_RC[$label]=2"
      echo "QUIET_GATE_ERROR label=$label attempt=$attempt rc=2"
      return 2
    fi
    if [ "$attempt" -lt "$PAFISH_QUIET_RESAMPLE_ATTEMPTS" ]; then
      echo "QUIET_RETRY label=$label attempt=$attempt/$PAFISH_QUIET_RESAMPLE_ATTEMPTS wait=${PAFISH_QUIET_RESAMPLE_INTERVAL}s"
      sleep "$PAFISH_QUIET_RESAMPLE_INTERVAL"
    fi
  done
  echo "QUIET_RC[$label]=$qrc"
  echo "QUIET_GATE_EXHAUSTED label=$label attempts=$attempt last_rc=$qrc"
  return "$qrc"
}

pre_pafish_settle() {  # rc 0 ok; 20 fail-closed (gate not quiet / idle failed)
  pre_pafish_quiet pre_idle || { echo "FAIL_CLOSED: pre-pafish quiet gate (pre_idle) not quiet" >&2; return 20; }
  sed "s/\[string\]\$Mode     = 'nohv33'/[string]\$Mode     = 'idle'/" "$IDLE_PS1" > "$TMPD/guest_idle_pre_pafish.ps1"
  run_guest_ps1_req "$TMPD/guest_idle_pre_pafish.ps1" "$EV/five_tool/StateA_idle_pre_pafish.out" 120 60 90 idle
  local irc=$?
  stamp "$EV/five_tool/StateA_idle_pre_pafish.out"
  if ! grep -aq 'OW15_GUEST_DONE=1' "$EV/five_tool/StateA_idle_pre_pafish.out"; then
    echo "FAIL_CLOSED: guest idle ps1 rc=$irc (no OW15_GUEST_DONE=1)" >&2
    return 20
  fi
  local t_idle_end; t_idle_end="$(date +%s)"
  sleep "$PAFISH_SETTLE_SEC"
  local t_after; t_after="$(date +%s)"
  {
    printf 'ts=%s state=StateA host=%s\n' "$(date -Is)" "$HOSTN"
    printf 'IDLE_PS1_RC=%s\n' "$irc"
    printf 'IDLE_END_EPOCH=%s\n' "$t_idle_end"
    printf 'SETTLE_SEC_REQ=%s\n' "$PAFISH_SETTLE_SEC"
    printf 'SETTLE_END_EPOCH=%s\n' "$t_after"
    printf 'SETTLE_ELAPSED=%s\n' "$(( t_after - t_idle_end ))"
  } > "$EV/five_tool/pafish_pre_settle.txt"
  echo "PRE_PAFISH_SETTLE_SEC=$(( t_after - t_idle_end ))"
  pre_pafish_quiet pre_pafish || { echo "FAIL_CLOSED: pre-pafish quiet gate (pre_pafish) not quiet" >&2; return 20; }
  return 0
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

  # 3) [i2469 B] pre-pafish settle (quiet gate -> guest idle -> >=60s -> quiet re-check)
  #    and MAIN pafish sample FIRST (before guest_cpu_raw / nohv33 / hvdet / vmp / alk).
  if ! pre_pafish_settle; then
    echo "FAIL_CLOSED: pre_pafish_settle" | tee "$EV/collect_errors.txt"
    exit 20
  fi
  run_guest_ps1_req "$I630_TOOLS/i630_tool_pafish.ps1" "$EV/five_tool/StateA_pafish64.out" 120 60 90 pafish
  stamp "$EV/five_tool/StateA_pafish64.out"
  # [i2469 A] observability: record full raw 89-line dump presence (count semantics unchanged)
  raw_n="$(grep -aoE '^PAFISH_RAW_LINES=[0-9]+' "$EV/five_tool/StateA_pafish64.out" 2>/dev/null | tail -1 | cut -d= -f2)"
  raw_n="${raw_n:-MISSING}"
  {
    printf 'ts=%s state=StateA host=%s\n' "$(date -Is)" "$HOSTN"
    printf 'PAFISH_RAW_LINES=%s\n' "$raw_n"
    printf 'PAFISH_COUNTS_LINE=%s\n' "$(grep -aoE 'PAFISH_LINES=[0-9]+ OK=[0-9]+ TRACED=[0-9]+ FAIL=[0-9]+' "$EV/five_tool/StateA_pafish64.out" 2>/dev/null | tail -1)"
  } > "$EV/five_tool/pafish_raw89_status.txt"
  echo "PAFISH_RAW_LINES=$raw_n"
  if [ "$PAFISH_REQUIRE_RAW89" = "1" ] && [ "$raw_n" != "89" ]; then
    echo "FAIL_CLOSED: PAFISH_RAW_LINES=$raw_n != 89 (PAFISH_REQUIRE_RAW89=1)" | tee "$EV/collect_errors.txt"
    exit 20
  fi

  # 4) guest CPU identity / State A gate (single guest ps1, split into contract files)
  # i2648: BOUNDED step - timeout/failure records PARTIAL/缺证 and CONTINUES (no exit 20 here).
  run_guest_ps1_bounded "$GUEST_PS1" "$EV/guest_cpu_raw.out" 240 120 180 cpu; cpu_rc=$?
  if [ "$cpu_rc" -ne 0 ] || ! grep -aq 'GUEST_COLLECT_DONE=1' "$EV/guest_cpu_raw.out" 2>/dev/null; then
    { printf 'ts=%s CPU_STEP_PARTIAL=1 rc=%s size=%s (bounded; continue to next tools)\n' "$(date -Is)" "$cpu_rc" "$(stat -c '%s' "$EV/guest_cpu_raw.out" 2>/dev/null || echo 0)"; } >> "$EV/collect_errors.txt" 2>/dev/null || true
    printf 'CPU_STEP_PARTIAL=1 rc=%s\n' "$cpu_rc" > "$EV/guest_cpu_partial.txt" 2>/dev/null || true
    echo "CPU_STEP_PARTIAL=1 rc=$cpu_rc size=$(stat -c '%s' "$EV/guest_cpu_raw.out" 2>/dev/null || echo 0) (bounded; continue)"
  else
    rm -f "$EV/guest_cpu_partial.txt" 2>/dev/null || true
    echo "CPU_STEP_OK rc=0"
  fi
  split_guest_sections "$EV/guest_cpu_raw.out"

  # 5) remaining 4 tool runs (i630 scripts read-only; timeout tuned for al-khaser ~120s+)
  run_guest_ps1_req "$I630_TOOLS/i630_tool_nohv.ps1" "$EV/five_tool/StateA_nohv33.out" 300 150 200 nohv
  stamp "$EV/five_tool/StateA_nohv33.out"
  run_guest_ps1_req "$I630_TOOLS/i630_tool_hvdet.ps1" "$EV/five_tool/StateA_hvdet64.out" 120 60 90 hvdet
  stamp "$EV/five_tool/StateA_hvdet64.out"
  run_guest_ps1_req "$I630_TOOLS/i630_tool_vmp.ps1" "$EV/five_tool/StateA_vmpcheck.out" 120 60 90 vmp
  stamp "$EV/five_tool/StateA_vmpcheck.out"
  run_guest_ps1_req "$I630_TOOLS/i630_tool_alk.ps1" "$EV/five_tool/StateA_alkhaser.out" 300 240 300 alk
  stamp "$EV/five_tool/StateA_alkhaser.out"
  if [ -f "$PROBE_ANOMALY" ]; then
    run_guest_ps1 "$PROBE_ANOMALY" "$EV/five_tool/StateA_anomaly.txt" 180 90 120 anomaly || true
    stamp "$EV/five_tool/StateA_anomaly.txt"
  fi

  # 5) GPU regression (workcopy guest-check; status/cuda/drivers)
  # i2648: pass gate_proc.json exe for strict exe cross-check; capture guest-check's own rc
  # (the old `(cmd | tee file); rc=$?` recorded tee's rc=0 and masked every failure).
  GUEST_CHECK_GATE_PROC="$EV/gate_proc.json" "$WORK/guest-check" status > "$EV/gpu/status_first.txt" 2>&1; rc=$?
  printf 'HK_EXIT=%s\n' "$rc" >> "$EV/gpu/status_first.txt"; stamp "$EV/gpu/status_first.txt"
  GUEST_CHECK_GATE_PROC="$EV/gate_proc.json" "$WORK/guest-check" cuda > "$EV/gpu/cuda_first.txt" 2>&1; rc=$?
  printf 'HK_EXIT=%s\n' "$rc" >> "$EV/gpu/cuda_first.txt"; stamp "$EV/gpu/cuda_first.txt"
  GUEST_CHECK_GATE_PROC="$EV/gate_proc.json" "$WORK/guest-check" drivers > "$EV/gpu/drivers_first.txt" 2>&1; rc=$?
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
