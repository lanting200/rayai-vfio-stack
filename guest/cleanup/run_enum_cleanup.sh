#!/usr/bin/env bash
# run_enum_cleanup.sh - i1865 O-W1-D 收尾实施 (owner approved, hint 1864 #1) host runner
#
# Preconditions (fail-closed):
#   - WinRM 127.0.0.1:45987 must be listening (guest up); otherwise exit 30 (no action).
#   - no vmpcheck CB-bisect phase running (pgrep w1r2_cb_bisect); otherwise exit 31 (no action).
# Flow:
#   1) guest read-only recheck (enum_recheck_guest.ps1) -> 01_pre_recheck.out
#   2) guest cleanup: pre-snapshot -> reg export backup (sha256) -> reg delete ONLY
#      VM-word-matched top-level subkeys -> post query  -> 02_cleanup.out
#   3) guest read-only recheck again (independent path)   -> 03_post_recheck.out
#   4) fetch reg-export backup (base64 chunks) -> 04_fetch_backup.out, 05_enum_scsi_backup.reg
#      + sha256 verify host-side                          -> 05_fetch_verify.txt
#   5) verdict: enum_cleanup_verdict.py                    -> 06_verdict.txt
# exit: 0 CLEANED/ALREADY_CLEAN; 20 FAIL; 30 GUEST_UNAVAILABLE; 31 BISECT_PHASE
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATUS_MD="/var/lib/rayai/data/sessions/conv-7/vm/STATUS.md"
OUT_ROOT="$HERE/../evidence"
TAG=""
CHECK_ONLY=0
TMO=240

usage() { sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
while [ $# -gt 0 ]; do
  case "$1" in
    --out) OUT_ROOT="${2:?}"; shift 2 ;;
    --tag) TAG="${2:?}"; shift 2 ;;
    --check-only) CHECK_ONLY=1; shift ;;
    --tmo) TMO="${2:?}"; shift 2 ;;
    -h|--help) usage ;;
    *) echo "ERR: unknown arg $1" >&2; exit 2 ;;
  esac
done

PS_PRE="$HERE/enum_recheck_guest.ps1"
PS_CLEAN="$HERE/enum_cleanup_guest.ps1"
PS_FETCH="$HERE/enum_fetch_backup_guest.ps1"
VERDICT="$HERE/enum_cleanup_verdict.py"
for f in "$PS_PRE" "$PS_CLEAN" "$PS_FETCH" "$VERDICT" "$STATUS_MD"; do
  [ -f "$f" ] || { echo "FAIL_CLOSED: missing $f" >&2; exit 20; }
done

guess_guest_up() { timeout 2 bash -c 'exec 3<>/dev/tcp/127.0.0.1/45987' 2>/dev/null; }
bisect_running() { pgrep -f 'w1r2_cb_bisect' >/dev/null 2>&1; }

if ! guess_guest_up; then
  echo "GUEST_UNAVAILABLE=1 (127.0.0.1:45987 not listening)"
  exit 30
fi
if bisect_running; then
  echo "BISECT_PHASE=1 (w1r2_cb_bisect currently running; skip to avoid churn)"
  exit 31
fi

TS="$(date +%Y%m%d-%H%M%S)"
RUN_DIR="$OUT_ROOT/run-${TS}${TAG:+-$TAG}"
mkdir -p "$RUN_DIR" || exit 20
echo "RUN_DIR=$RUN_DIR"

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

run_guest_ps1() {  # run_guest_ps1 <ps1> <out> <tmo>
  local ps1="$1" out="$2" tmo="${3:-$TMO}"
  python3 - "$ps1" 110 160 <<'PY' | sudo -n timeout "$tmo" chroot /opt/kali-rootfs /usr/bin/ruby -rwinrm -rjson -e "$RUBY_WINRM" > "$out" 2>&1
import json, pathlib, re, sys
ps1 = sys.argv[1]; op = int(sys.argv[2]); recv = int(sys.argv[3])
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

echo "== 1) pre recheck (read-only)"
run_guest_ps1 "$PS_PRE" "$RUN_DIR/01_pre_recheck.out" "$TMO"
echo "   rc=$? lines=$(wc -l < "$RUN_DIR/01_pre_recheck.out")"
if ! grep -q '^RECHECK_DONE=1' "$RUN_DIR/01_pre_recheck.out"; then
  echo "FAIL_CLOSED: pre recheck did not complete (guest WinRM/run error?)"
  tail -5 "$RUN_DIR/01_pre_recheck.out"
  exit 20
fi
if [ "$CHECK_ONLY" -eq 1 ]; then
  echo "CHECK_ONLY=1 done"
  exit 0
fi

echo "== 2) cleanup (export backup -> delete matched -> post query)"
run_guest_ps1 "$PS_CLEAN" "$RUN_DIR/02_cleanup.out" "$TMO"
echo "   rc=$?"
if grep -q '^ALREADY_CLEAN=1' "$RUN_DIR/02_cleanup.out"; then
  echo "   ALREADY_CLEAN=1 (no delete performed)"
else
  if ! grep -q '^CLEANUP_RC=0' "$RUN_DIR/02_cleanup.out"; then
    echo "FAIL_CLOSED: cleanup ps1 did not report CLEANUP_RC=0"
    tail -10 "$RUN_DIR/02_cleanup.out"
  fi
fi

echo "== 3) post recheck (independent read-only path)"
run_guest_ps1 "$PS_PRE" "$RUN_DIR/03_post_recheck.out" "$TMO"
echo "   rc=$?"

if grep -q '^BACKUP_SHA256=' "$RUN_DIR/02_cleanup.out"; then
  echo "== 4) fetch backup (base64 chunks) + host sha verify"
  run_guest_ps1 "$PS_FETCH" "$RUN_DIR/04_fetch_backup.out" "$TMO"
  echo "   rc=$?"
else
  echo "== 4) no backup exported in this run (ALREADY_CLEAN) -> skip fetch"
fi

echo "== 5) verdict"
python3 "$VERDICT" "$RUN_DIR" > "$RUN_DIR/06_verdict.txt" 2>&1
vrc=$?
cat "$RUN_DIR/06_verdict.txt"
# copy mode-stable summary
cp -f "$RUN_DIR/06_verdict.txt" "$OUT_ROOT/latest_verdict.txt" 2>/dev/null || true
echo "$RUN_DIR" > "$OUT_ROOT/latest_run_dir.txt" 2>/dev/null || true
exit "$vrc"
