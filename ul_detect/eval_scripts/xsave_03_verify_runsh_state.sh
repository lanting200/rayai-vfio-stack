#!/usr/bin/env bash
# i3024 — READ-ONLY verification of the official run.sh state (works as rayai only if readable; else run via sudo).
#   usage: sudo -n bash /var/lib/rayai/data/tasks/11/i3024/03_verify_runsh_state.sh
set -uo pipefail
LIVE="/root/vfio541-work-1815/run.sh"
ORIG_SHA="62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d"
CAND_SHA="88a8ab92128779316587af478d4e4b0651b70ead98b6cc2b595b2df73b868e52"

if [ ! -r "$LIVE" ]; then echo "UNREADABLE: $LIVE (need root: sudo -n bash $0)"; exit 2; fi
sha="$(sha256sum "$LIVE" | awk '{print $1}')"
echo "LIVE_SHA=$sha"
case "$sha" in
  "$ORIG_SHA") echo "STATE=OFFICIAL_62a7c46f" ;;
  "$CAND_SHA") echo "STATE=XS_CAND_88a8ab92 (xsave+level=13 applied)" ;;
  *)          echo "STATE=OTHER_UNKNOWN (inspect manually)" ;;
esac
echo "-- evidence lines --"
grep -n -- 'CPU_FEATURES=' "$LIVE" | sed 's/^/  /'
grep -n -- 'level=13' "$LIVE" | sed 's/^/  /' || echo "  (no level=13)"
echo "-- xsave token count (expect exactly 1 '+xsave', 0 ',-xsave,') --"
echo "+xsave count : $(grep -o -- '+xsave' "$LIVE" | wc -l)"
echo "-xsave count : $(grep -o -- ',-xsave,' "$LIVE" | wc -l)"
echo "-- window state (read-only) --"
[ -e /root/vfio541-work-1815/GUARD_WINDOW_OPEN ] && echo "GUARD_WINDOW_OPEN=present" || echo "GUARD_WINDOW_OPEN=absent"
pgrep -a qemu-system-x86_64 2>/dev/null | head -3 || echo "qemu=running-or-unreadable(see above)"
ls -1 /root/vfio541-work-1815/run.sh.bak_xsave_* 2>/dev/null | tail -3 || true
