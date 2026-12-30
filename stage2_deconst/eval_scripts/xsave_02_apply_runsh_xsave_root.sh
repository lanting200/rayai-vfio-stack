#!/usr/bin/env bash
# i3024 / 3024 — APPLY candidate xsave+level=13 to the official A+ run.sh (ROOT ONLY).
# NON-APPLIED by default: this script only runs when the operator (root) invokes it.
#   usage: sudo -n bash /var/lib/rayai/data/tasks/11/i3024/02_apply_runsh_xsave_root.sh
# Does NOT start a window, does NOT touch kvm module / QEMU binary / guest.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIVE="/root/vfio541-work-1815/run.sh"
ORIG_SHA="62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d"
CAND_SHA="88a8ab92128779316587af478d4e4b0651b70ead98b6cc2b595b2df73b868e52"
DIFF="$HERE/01_runsh_xsave_level13.diff"
TS="$(date +%Y%m%d_%H%M%S)"

[ "$(id -u)" = "0" ] || { echo "FAIL: must run as root"; exit 2; }
[ -f "$LIVE" ] || { echo "FAIL: $LIVE missing"; exit 2; }
[ -f "$DIFF" ] || { echo "FAIL: $DIFF missing"; exit 2; }

cur_sha="$(sha256sum "$LIVE" | awk '{print $1}')"
echo "LIVE_SHA_BEFORE=$cur_sha"
if [ "$cur_sha" != "$ORIG_SHA" ]; then
  echo "FAIL: live run.sh sha != official $ORIG_SHA (maybe already patched or another state). Aborting (fail-closed)."
  exit 3
fi

# fail-closed guard: refuse to touch run.sh while a window / VM is running
if [ -e /root/vfio541-work-1815/GUARD_WINDOW_OPEN ] || pgrep -x qemu-system-x86_64 >/dev/null 2>&1; then
  echo "FAIL: window/VM appears active (GUARD_WINDOW_OPEN or qemu-running). Refusing to edit run.sh."
  exit 4
fi

bak="$LIVE.bak_xsave_i3024_$TS"
cp -a "$LIVE" "$bak"
echo "BACKUP=$bak"
sha256sum "$bak" | tee "$HERE/backup_runsh.sha256"

# apply the 2-hunk unified diff in place with patch(1); patch keeps a .orig by default -> use --no-backup-if-mismatch
( cd /root/vfio541-work-1815 && patch -p1 --no-backup-if-mismatch < "$DIFF" )

new_sha="$(sha256sum "$LIVE" | awk '{print $1}')"
echo "LIVE_SHA_AFTER=$new_sha"
if [ "$new_sha" != "$CAND_SHA" ]; then
  echo "FAIL: post-apply sha mismatch (got $new_sha, want $CAND_SHA). Restoring backup."
  cp -a "$bak" "$LIVE"
  exit 5
fi

grep -n -- '+xsave' "$LIVE" | head -3
grep -n -- 'level=13' "$LIVE" | head -3
echo "APPLIED_OK ts=$TS backup=$bak sha=$new_sha"
