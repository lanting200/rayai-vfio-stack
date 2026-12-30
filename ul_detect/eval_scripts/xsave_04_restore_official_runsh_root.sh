#!/usr/bin/env bash
# i3024 — ROLLBACK the official A+ run.sh to sha 62a7c46f (ROOT ONLY).
#   usage: sudo -n bash /var/lib/rayai/data/tasks/11/i3024/04_restore_official_runsh_root.sh [backup_path]
# If backup_path is omitted, the newest /root/vfio541-work-1815/run.sh.bak_xsave_i3024_* is used.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIVE="/root/vfio541-work-1815/run.sh"
ORIG_SHA="62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d"

[ "$(id -u)" = "0" ] || { echo "FAIL: must run as root"; exit 2; }

if [ -e /root/vfio541-work-1815/GUARD_WINDOW_OPEN ] || pgrep -x qemu-system-x86_64 >/dev/null 2>&1; then
  echo "WARN: window/VM still active — close it first (window close chain) before restoring. Refusing."
  exit 4
fi

bak="${1:-}"
if [ -z "$bak" ]; then
  bak="$(ls -1t /root/vfio541-work-1815/run.sh.bak_xsave_i3024_* 2>/dev/null | head -1 || true)"
fi
if [ -n "$bak" ] && [ -f "$bak" ]; then
  bsha="$(sha256sum "$bak" | awk '{print $1}')"
  echo "BACKUP_SHA=$bsha ($bak)"
  if [ "$bsha" != "$ORIG_SHA" ]; then
    echo "FAIL: backup sha != official $ORIG_SHA ; refusing to restore from it."
    exit 5
  fi
  cp -a "$bak" "$LIVE"
else
  echo "No backup found — reversing the diff in place (patch -R)."
  ( cd /root/vfio541-work-1815 && patch -p1 -R --no-backup-if-mismatch < "$HERE/01_runsh_xsave_level13.diff" )
fi

fin="$(sha256sum "$LIVE" | awk '{print $1}')"
echo "LIVE_SHA_AFTER=$fin"
[ "$fin" = "$ORIG_SHA" ] && echo "RESTORED_OK (official 62a7c46f)" || { echo "FAIL: sha is $fin"; exit 6; }
