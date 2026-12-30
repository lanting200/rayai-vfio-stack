#!/usr/bin/env bash
# =============================================================================
# w1r2_collect_alk_guard_wrapper.sh — i1964 outer guard wrapper for the W1r2
# A-tier collector.  It enforces the i1954 pre-al-khaser stale-key cleanliness
# assertion (and the idempotent SINGLE-RUN cleanup when DIRTY) BEFORE the
# collector runs its 5 tools (al-khaser is collector line 273).
#
# WHY A WRAPPER (not an in-place collector edit)
#   /root/vfio541-work-1815/w1r2/collect/collect_stateA_541n.sh (sha256 e1ef8dfd…)
#   is pinned by:
#     - w1r2/MANIFEST.sha256  line 33  (w1r2/collect/collect_stateA_541n.sh)
#     - i1828/scripts/w1r2_workcopy_install.sh  CONST COLLECT_FULL (L43) + verify_sources (L134-135)
#     - w1r2/INSTALL_PROVENANCE.txt     collector=e1ef8dfd…
#   and run.sh (508485f5…) is pinned by MANIFEST line 1 + i1828 install +
#   i1917/scripts/rollback_i1917.sh ORIG_SHA (L7).
#   Editing either would break those sha guards.  This wrapper never touches the
#   workcopy; it replaces the collector invocation in the window executor's step
#   (after WinRM ready, before the 5 tools / al-khaser).
#
# INSERTION POINT IN THE REAL W1 A-TIER CALL CHAIN (read-only anchors)
#   run.sh 508485f5 (qemu launch only; no al-khaser)
#     -> WinRM 127.0.0.1:45987 ready (winrm_ping.sh)
#     -> [THIS WRAPPER] i1954 --check-only -> if DIRTY: --execute --owner-approved -> recheck
#     -> collect_stateA_541n.sh --phase window (e1ef8dfd):
#          L261 guest_collect_stateA_541n.ps1  (identity; read-only)
#          L262 split_guest_sections
#          L265..L272 nohv / pafish / hvdet / vmp
#          L273 run_guest_ps1 "$I630_TOOLS/i630_tool_alk.ps1" ... StateA_alkhaser.out
#     -> evaluator.py 0c6264d3 (alkhaser:bad_count_baseline in {2,3})
#
# NON-BLOCKING CONTRACT
#   The guest cleanup is a SYSTEM scheduled task started with `schtasks /run`
#   (no wait); the host runner polls via short WinRM calls (i1954
#   run_stale_cleanup_i1954.sh).  This wrapper adds an outer `timeout` bound per
#   runner invocation and never sleeps itself.
#
# EXIT CODES (fail-closed; the collector is NOT invoked unless the guard passes)
#   0   guard passed and collector returned 0 (or --i1964-precheck-only CLEAN)
#   2   usage error (missing --win for window phase, etc.)
#   40  collector missing or sha mismatch
#   41  i1954 component missing/sha mismatch, or eof-tools guard failure
#   42  precheck DIRTY_IDE_UNSUPPORTED (runner rc 11)
#   43  precheck ACTIVE_1B36_PRESENT_STOP (runner rc 12)
#   44  precheck FAIL / unexpected verdict
#   45  cleanup failed (rc != 0 or verdict not CLEANED/ALREADY_CLEAN)
#   46  still not CLEAN after cleanup (recheck)
#   47  precheck GUEST_UNAVAILABLE (runner rc 30)
#   48  precheck BISECT_PHASE (runner rc 31)
#   49  precheck timeout (outer bound)
#   50  recheck timeout (outer bound)
#   51  cleanup timeout (outer bound)
#   (when the collector runs: wrapper exits with the collector's own rc)
#
# ENV OVERRIDES (production leaves them unset; defaults are the canonical pins)
#   I1964_COLLECTOR, I1964_COLLECTOR_SHA, I1964_I1954_DIR  — dry-run/test seams
#   I1964_PRECHECK_TIMEOUT (180), I1964_EXECUTE_TIMEOUT (1800), I1964_RECHECK_TIMEOUT (180)
#   I1964_LIB_ONLY=1 — source-only (functions exported for the selftest; no main)
# =============================================================================
set -uo pipefail

I1964_DEFAULT_COLLECTOR="/root/vfio541-work-1815/w1r2/collect/collect_stateA_541n.sh"
I1964_COLLECTOR_SHA_PIN="e1ef8dfd8663e7abab0e4bbf83fc74be555bf3213bce681ba173c3859332b9f5"
I1964_I1954_DIR_PIN="/var/lib/rayai/data/tasks/10/i1954"
I1964_EOF_ALK_SHA_PIN="a3dd2b06dd332e35f9b2edd638da1148d7f894d4eabce1e1014485e5887c41bc"
I1964_EOF_HVDET_SHA_PIN="466494e2ef688837102806e24c120c0ec73daa66b4259eeca6b1e316b5bd893d"
I1964_EOF_PAFISH_SHA_PIN="e826660909be4411971fa92b888b15fbb04a7fee150e53a8a9e7b3bae1df23cc"
I1964_EOF_VMP_SHA_PIN="527cb3351c27235e363707e65b55ad464b451ae330adcc4793a3f94058a50ed7"
I1964_EOF_NOHV_SHA_PIN="bb554de506c2e46844d5fdccaae1caae5ce21c4323be02d376bc062355adafa8"

COLLECTOR="${I1964_COLLECTOR:-$I1964_DEFAULT_COLLECTOR}"
COLLECTOR_SHA="${I1964_COLLECTOR_SHA:-$I1964_COLLECTOR_SHA_PIN}"
I1954_DIR="${I1964_I1954_DIR:-$I1964_I1954_DIR_PIN}"

PRECHECK_TIMEOUT="${I1964_PRECHECK_TIMEOUT:-180}"
EXECUTE_TIMEOUT="${I1964_EXECUTE_TIMEOUT:-1800}"
RECHECK_TIMEOUT="${I1964_RECHECK_TIMEOUT:-180}"

declare -A I1964_PINS=(
  ["scripts/guest_readonly_check_i1954.ps1"]="46013b21bbe9f29b38e336b2e3caf4cae8b76ea387a7d4635be2fcde1ce507a5"
  ["scripts/guest_backup_i1954.ps1"]="86911b0dd0c3fed777d7533ae6d28aa8c71e32411289f1b37246f44f45bfe1f0"
  ["scripts/guest_task_payload_i1954.ps1"]="5fa6682fb4c194b334896a3ccf338438e03e7cc7ce23537628762b714668ea79"
  ["scripts/guest_task_install_run_i1954.ps1"]="816493d1a1021e89a528bbad8f46764106ad36a4b6fcb81e655233aeba282a57"
  ["scripts/guest_poll_i1954.ps1"]="f8322d0fb537f954ed3ae30a92b7ac505523484b498fccd260e0054240a64731"
  ["scripts/guest_task_cleanup_i1954.ps1"]="f1ab1875b83bfb6db597c2734fb3cc2f906316d695dcd9a6aad237daa0ab8826"
  ["scripts/cleanup_verdict_i1954.py"]="cd0fe3e2eefbb3118c36b8b5343ae0913a02bc4ce8b01a9e155efe4799ca175d"
  ["scripts/run_stale_cleanup_i1954.sh"]="a3221009115bd251986587c01b11234ea788668365035f7d67ef045cd1378e57"
  ["scripts/winrm_ps1.sh"]="27ab41277feeb7e331d25c5c641012c6f0eedd7f2855e0b3782c62aa34c72a70"
)

sha_of() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }

last_kv() { # last_kv <file> <key>
  grep -aE "^${2}=" "$1" 2>/dev/null | tail -n 1 | tr -d '\r' | cut -d= -f2-
}

map_precheck_rc() { # map_precheck_rc <runner rc>
  case "${1:-}" in
    0)   echo "CLEAN" ;;
    10)  echo "DIRTY_NEED_CLEANUP" ;;
    11)  echo "DIRTY_IDE_UNSUPPORTED" ;;
    12)  echo "ACTIVE_1B36_PRESENT_STOP" ;;
    20)  echo "FAIL" ;;
    30)  echo "GUEST_UNAVAILABLE" ;;
    31)  echo "BISECT_PHASE" ;;
    124) echo "TIMEOUT" ;;
    *)   echo "UNKNOWN" ;;
  esac
}

abort() { # abort <rc> <node_state> <detail>
  echo "I1964_NODE_STATE=$2"
  echo "I1964_VERDICT=FAIL_CLOSED"
  echo "I1964_EXIT_RC=$1"
  echo "I1964_ABORT_DETAIL=$3"
  echo "I1964_WRAPPER_END=$(date -Is) COLLECTOR_INVOKED=0"
  exit "$1"
}

verify_collector() {
  if [ ! -f "$COLLECTOR" ]; then
    echo "I1964_COLLECTOR_MISSING=1 path=$COLLECTOR"
    return 40
  fi
  local got; got="$(sha_of "$COLLECTOR")"
  echo "I1964_COLLECTOR=$COLLECTOR"
  echo "I1964_COLLECTOR_SHA=$got"
  echo "I1964_COLLECTOR_SHA_EXPECT=$COLLECTOR_SHA"
  if [ "$got" != "$COLLECTOR_SHA" ]; then
    echo "I1964_COLLECTOR_SHA_MISMATCH=1"
    return 40
  fi
  echo "I1964_COLLECTOR_SHA_OK=1"
  return 0
}

verify_pins() {
  local rel want got bad=0 n=0
  for rel in "${!I1964_PINS[@]}"; do
    want="${I1964_PINS[$rel]}"
    n=$((n + 1))
    if [ ! -f "$I1954_DIR/$rel" ]; then
      echo "I1964_PIN_MISSING=$rel"
      bad=1
      continue
    fi
    got="$(sha_of "$I1954_DIR/$rel")"
    if [ "$got" = "$want" ]; then
      echo "I1964_PIN_OK=$rel"
    else
      echo "I1964_PIN_MISMATCH=$rel got=$got want=$want"
      bad=1
    fi
  done
  if [ "$bad" -eq 0 ]; then
    echo "I1964_PINS_OK=$n"
    return 0
  fi
  echo "I1964_PINS_FAIL=1"
  return 1
}

check_eof_tools() {
  local d="${I630_TOOLS:-}"
  if [ -z "$d" ]; then
    echo "I1964_EOF_TOOLS=UNSET (collector would fall back to i630 originals; EOF patch not applied)"
    return 0
  fi
  if [ ! -d "$d" ]; then
    echo "I1964_EOF_TOOLS_DIR_MISSING=$d"
    return 1
  fi
  local t missing=0
  for t in i630_tool_alk.ps1 i630_tool_hvdet.ps1 i630_tool_pafish.ps1 i630_tool_vmp.ps1 i630_tool_nohv.ps1; do
    if [ ! -f "$d/$t" ]; then
      echo "I1964_EOF_TOOL_MISSING=$t"
      missing=1
    fi
  done
  if [ "$missing" -ne 0 ]; then
    return 1
  fi
  # i2238: all five eof ps1 tools are pinned fail-closed (was: alk only, 4 informational)
  local got bad=0 spec f want
  for spec in \
    "i630_tool_alk.ps1:$I1964_EOF_ALK_SHA_PIN" \
    "i630_tool_hvdet.ps1:$I1964_EOF_HVDET_SHA_PIN" \
    "i630_tool_pafish.ps1:$I1964_EOF_PAFISH_SHA_PIN" \
    "i630_tool_vmp.ps1:$I1964_EOF_VMP_SHA_PIN" \
    "i630_tool_nohv.ps1:$I1964_EOF_NOHV_SHA_PIN"; do
    f="${spec%%:*}"; want="${spec##*:}"
    got="$(sha_of "$d/$f")"
    echo "I1964_EOF_SHA $f=$got want=$want"
    if [ "$got" != "$want" ]; then
      echo "I1964_EOF_SHA_MISMATCH=$f got=$got want=$want"
      bad=1
    fi
  done
  if [ "$bad" -ne 0 ]; then
    return 1
  fi
  echo "I1964_EOF_ALK_SHA=$(sha_of "$d/i630_tool_alk.ps1")"
  echo "I1964_EOF_ALK_SHA_OK=1"
  echo "I1964_EOF_ALL_SHA_OK=1"
  return 0
}

run_runner() { # run_runner <out_root> <tag> <timeout> <runner args...>
  local out_root="$1" tag="$2" tmo="$3"
  shift 3
  mkdir -p "$out_root" || return 20
  local logf="$out_root/wrapper_runner.log"
  timeout --kill-after=5 "$tmo" \
    bash "$I1954_DIR/scripts/run_stale_cleanup_i1954.sh" "$@" --out "$out_root" --tag "$tag" 2>&1 \
    | tee "$logf"
  local rc=${PIPESTATUS[0]}
  echo "I1964_RUNNER_RC=$rc TAG=$tag LOG=$logf"
  return "$rc"
}

main() {
  local PRE_ONLY=0
  local -a ARGS=()
  local a
  for a in "$@"; do
    if [ "$a" = "--i1964-precheck-only" ]; then
      PRE_ONLY=1
    else
      ARGS+=("$a")
    fi
  done

  local PHASE="window" WIN=""
  local i=0
  while [ "$i" -lt "${#ARGS[@]}" ]; do
    case "${ARGS[$i]}" in
      --phase) PHASE="${ARGS[$((i + 1))]:-}"; i=$((i + 2)) ;;
      --win)   WIN="${ARGS[$((i + 1))]:-}";   i=$((i + 2)) ;;
      -h|--help)
        echo "usage: $0 [--i1964-precheck-only] --win <dir> --phase window|pre|post [collector args...]"
        exit 0 ;;
      *) i=$((i + 1)) ;;
    esac
  done

  echo "I1964_WRAPPER_START=$(date -Is) PHASE=$PHASE WIN=${WIN:-<none>} PRE_ONLY=$PRE_ONLY"

  verify_collector || abort 40 ABORT_COLLECTOR_GUARD "collector missing or sha mismatch"
  verify_pins || abort 41 ABORT_I1954_COMPONENT_GUARD "i1954 component missing or sha mismatch"
  check_eof_tools || abort 41 ABORT_EOF_TOOLS_GUARD "eof tools missing or alk sha mismatch"

  if [ "$PHASE" != "window" ] && [ "$PRE_ONLY" -eq 0 ]; then
    echo "I1964_NODE_STATE=PASSTHROUGH_PHASE_${PHASE}"
    echo "I1964_VERDICT=PASSTHROUGH"
    echo "I1964_EXIT_RC=0"
    echo "I1964_WRAPPER_END=$(date -Is) COLLECTOR_INVOKED=1"
    exec bash "$COLLECTOR" "${ARGS[@]}"
  fi

  if [ -z "$WIN" ]; then
    echo "ERR: --win <window-dir> required for window-phase guard" >&2
    exit 2
  fi
  mkdir -p "$WIN/evidence" || abort 44 ABORT_MKDIR "cannot mkdir $WIN/evidence"

  local NODE=""
  local out1="$WIN/evidence/i1964_precheck"
  local rc1 v1

  echo "I1964_NODE_STATE=PRECHECK_RUNNING"
  run_runner "$out1" "pre-alk" "$PRECHECK_TIMEOUT" --check-only
  rc1=$?
  v1="$(last_kv "$out1/wrapper_runner.log" CHECK_VERDICT)"
  echo "I1964_PRECHECK_RC=$rc1"
  echo "I1964_PRECHECK_VERDICT=${v1:-MISSING}"

  case "$rc1" in
    0)
      if [ "$v1" != "CLEAN" ]; then
        abort 44 ABORT_PRECHECK_UNEXPECTED "rc=0 verdict=${v1:-MISSING}"
      fi
      NODE="PROCEED_CLEAN"
      ;;
    10)
      if [ "$v1" != "DIRTY_NEED_CLEANUP" ]; then
        abort 44 ABORT_PRECHECK_UNEXPECTED "rc=10 verdict=${v1:-MISSING}"
      fi
      echo "I1964_NODE_STATE=CLEANUP_RUNNING"
      local out2="$WIN/evidence/i1954_cleanup"
      local rc2 v2 rc3 v3
      run_runner "$out2" "pre-alk-clean" "$EXECUTE_TIMEOUT" --execute --owner-approved
      rc2=$?
      v2="$(last_kv "$out2/wrapper_runner.log" CLEANUP_VERDICT)"
      echo "I1964_CLEANUP_RC=$rc2"
      echo "I1964_CLEANUP_VERDICT=${v2:-MISSING}"
      if [ "$rc2" -eq 124 ]; then
        abort 51 ABORT_CLEANUP_TIMEOUT "outer timeout ${EXECUTE_TIMEOUT}s"
      fi
      if [ "$rc2" -ne 0 ] || { [ "$v2" != "CLEANED" ] && [ "$v2" != "ALREADY_CLEAN" ]; }; then
        abort 45 ABORT_CLEANUP_FAILED "rc=$rc2 verdict=${v2:-MISSING}"
      fi
      local out3="$WIN/evidence/i1964_precheck_after_cleanup"
      run_runner "$out3" "post-alk-clean" "$RECHECK_TIMEOUT" --check-only
      rc3=$?
      v3="$(last_kv "$out3/wrapper_runner.log" CHECK_VERDICT)"
      echo "I1964_RECHECK_RC=$rc3"
      echo "I1964_RECHECK_VERDICT=${v3:-MISSING}"
      if [ "$rc3" -eq 124 ]; then
        abort 50 ABORT_RECHECK_TIMEOUT "outer timeout ${RECHECK_TIMEOUT}s"
      fi
      if [ "$rc3" -ne 0 ] || [ "$v3" != "CLEAN" ]; then
        abort 46 ABORT_STILL_DIRTY "rc=$rc3 verdict=${v3:-MISSING}"
      fi
      NODE="CLEANED_PROCEED"
      ;;
    11) abort 42 ABORT_DIRTY_IDE_UNSUPPORTED "CHECK_VERDICT=${v1:-MISSING}" ;;
    12) abort 43 ABORT_ACTIVE_1B36_PRESENT_STOP "CHECK_VERDICT=${v1:-MISSING}" ;;
    20) abort 44 ABORT_PRECHECK_FAIL "CHECK_VERDICT=${v1:-MISSING}" ;;
    30) abort 47 ABORT_GUEST_UNAVAILABLE "CHECK_VERDICT=${v1:-MISSING}" ;;
    31) abort 48 ABORT_BISECT_PHASE "CHECK_VERDICT=${v1:-MISSING}" ;;
    124) abort 49 ABORT_PRECHECK_TIMEOUT "outer timeout ${PRECHECK_TIMEOUT}s" ;;
    *) abort 44 ABORT_PRECHECK_UNEXPECTED "rc=$rc1 verdict=${v1:-MISSING}" ;;
  esac

  echo "I1964_NODE_STATE=$NODE"
  echo "I1964_VERDICT=PASS"
  echo "I1964_EXIT_RC=0"
  if [ "$PRE_ONLY" -eq 1 ]; then
    echo "I1964_PRECHECK_ONLY=1 (collector not invoked)"
    echo "I1964_WRAPPER_END=$(date -Is) COLLECTOR_INVOKED=0"
    exit 0
  fi
  echo "I1964_COLLECTOR_INVOKED=1"
  echo "I1964_WRAPPER_END=$(date -Is) COLLECTOR_INVOKED=1"
  exec bash "$COLLECTOR" "${ARGS[@]}"
}

if [ "${I1964_LIB_ONLY:-0}" = "1" ]; then
  return 0 2>/dev/null || exit 0
fi
main "$@"
