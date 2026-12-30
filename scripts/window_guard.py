#!/usr/bin/env python3
"""i1426 copy-owned window guard for /root/vfio541-work-* (WORK COPY ONLY).

Context
-------
The original /root/vfio541-native/run.sh (and the i1414 work-copy launcher
patch that kept it verbatim) hard-codes:

    if (paused, queued) != (1, 0): raise SystemExit('Task 10 not idle')

Task 10 is now running (paused=0, queued=0) and the owner does not intend to
pause it again.  This copy-owned guard replaces ONLY that check and leaves all
other run.sh guardrails untouched (locks, qemu/swtpm/fuser, disk.stat,
original.sha256, vfio-pci + IOMMU group 46, port loopback, stale sockets).

Fail-closed contract
--------------------
  * queued MUST be 0 (always; refused otherwise)
  * paused == 1  -> original paused-window semantics, window allowed
  * paused == 0  -> allowed ONLY when the owner has explicitly set the guard
                    marker file inside the work copy:
                      <workdir>/GUARD_WINDOW_OPEN
                    which must be:
                      - a regular file (NOT a symlink)
                      - owned by root (uid 0)
                      - mode 0600
                      - whose stripped content equals TOKEN
  * any other paused value, a missing task row, or an unreadable DB -> refuse

Usage (called by the adapted run.sh):
    python3 "$W/window_guard.py" --marker "$W/GUARD_WINDOW_OPEN"

Owner opens a window (run as root):
    install -o root -g root -m 0600 /dev/null "$W/GUARD_WINDOW_OPEN"
    printf 'VFIO541_WORK_WINDOW_OPEN=owner\n' | tee "$W/GUARD_WINDOW_OPEN" >/dev/null
Owner closes the window:
    python3 -c 'import os;os.unlink("'"$W"'/GUARD_WINDOW_OPEN")'   # or rm
"""
import argparse
import pathlib
import sqlite3
import sys

DEFAULT_DB = 'file:/var/lib/rayai/data/artex.sqlite?mode=ro'
TOKEN = 'VFIO541_WORK_WINDOW_OPEN=owner'


def check_marker(raw_path: str):
    """Validate the owner guard marker. Returns (ok, reason)."""
    p = pathlib.Path(raw_path)
    try:
        if p.is_symlink():
            return False, 'guard marker is a symlink (refused)'
        if not p.is_file():
            return False, 'guard marker missing or not a regular file'
        st = p.stat()
        if st.st_uid != 0:
            return False, 'guard marker must be owned by root (uid=0)'
        if (st.st_mode & 0o777) != 0o600:
            return False, 'guard marker mode must be 0600'
        content = p.read_text().strip()
    except OSError as exc:
        return False, f'guard marker unreadable: {exc}'
    if content != TOKEN:
        return False, 'guard marker content mismatch'
    return True, 'ok'


def main() -> int:
    ap = argparse.ArgumentParser(description='Copy-owned window guard (i1426)')
    ap.add_argument('--marker', required=True,
                    help='path of the GUARD_WINDOW_OPEN marker file')
    ap.add_argument('--db', default=DEFAULT_DB,
                    help='sqlite URI/path (default: artex.sqlite read-only)')
    args = ap.parse_args()

    try:
        conn = sqlite3.connect(args.db, uri=args.db.startswith('file:'))
        row = conn.execute(
            'select paused,queued from tasks where id=10').fetchone()
        conn.close()
    except Exception as exc:  # fail-closed on any DB error
        print(f'Task 10 state unreadable: {exc}', file=sys.stderr)
        return 1

    if row is None:
        print('Task 10 row missing: refuse', file=sys.stderr)
        return 1
    try:
        paused, queued = int(row[0]), int(row[1])
    except (TypeError, ValueError):
        print(f'Task 10 state malformed: {row!r}: refuse', file=sys.stderr)
        return 1

    if queued != 0:
        print(f'Task 10 queued={queued} (must be 0): refuse to open window',
              file=sys.stderr)
        return 1
    if paused == 1:
        return 0  # original paused-window semantics preserved
    if paused != 0:
        print(f'Task 10 unexpected paused={paused}: refuse', file=sys.stderr)
        return 1

    ok, why = check_marker(args.marker)
    if not ok:
        print(f'Task 10 paused=0 and window guard rejected: {why}',
              file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
