#!/usr/bin/env bash
# i3085 . 02_host_qmp_screendump.sh -- Way B (FALLBACK): host-side QMP "screendump" of the running
# window's VGA console -> PPM -> PNG, written to tasks/11/<cid>/screenshots/.
#
# READ-ONLY wrt the VM: this script NEVER starts/stops qemu (no VM reset) and sends only
# qmp_capabilities + screendump (then closes the socket). No qemu pid/socket is created or removed.
#
# usage:
#   sudo -n bash 02_host_qmp_screendump.sh --cid i30xx [--name ul_screen] [--head N] [--keep-ppm] [--outdir DIR]
#   sudo -n bash 02_host_qmp_screendump.sh --check-only        # only the pre-flight checks (no QMP POST)
#
# Preconditions enforced (fail-closed, exit codes):
#   20 NO_WINDOW      GUARD_WINDOW_OPEN absent (or not root / no sudo) -> screendump is window-time only
#   21 NO_PIDFILE     qemu.pid missing/empty or process gone
#   22 QEMU_MISMATCH  not exactly one qemu-system-x86, or qemu.pid != that pid
#   23 QMP_PATH       /proc/<pid>/cmdline does not carry -qmp unix:<sock>
#   24 QMP_SOCK       qmp.sock missing / not a socket
#   25 QMP_FAIL       screendump QMP error / no PPM produced
#   26 CONVERT_FAIL   PPM produced but PNG conversion failed
# Converter: python3-PIL if importable, else ImageMagick (convert/magick/gm), else keep PPM and print
# the two upload-ready conversion commands (exit 0 with SCREENDUMP_OK_PPM_ONLY=1).
#
# CAVEAT: the QMP screendump captures the QEMU VGA console (qemu log: "VNC server running on
# 127.0.0.1:5900"). With the GTX1660 passed through the Windows desktop may render on the NVIDIA
# adapter, so the VGA console can show only firmware/boot. Way A (in-guest 01_guest_capture_ul.ps1)
# is the primary path; keep this as a fallback.
set -uo pipefail

ORIG_ARGS=("$@")
CID=""; NAME="ul_screen"; HEAD=""; OUTDIR=""; KEEP_PPM=0; CHECK_ONLY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --cid) CID="${2:-}"; shift 2 ;;
    --name) NAME="${2:-}"; shift 2 ;;
    --head) HEAD="${2:-}"; shift 2 ;;
    --outdir) OUTDIR="${2:-}"; shift 2 ;;
    --keep-ppm) KEEP_PPM=1; shift ;;
    --check-only) CHECK_ONLY=1; shift ;;
    -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 64 ;;
  esac
done

D=/var/lib/rayai/data/tasks/11
W=/root/vfio541-work-1815
QMP="$W/qmp.sock"
GUARD="$W/GUARD_WINDOW_OPEN"
PIDF="$W/qemu.pid"

fail(){ echo "SCREENDUMP_FAIL=$1"; exit "${2:-20}"; }
log(){ echo "[$(date -Is)] $*"; }
sha(){ sha256sum "$1" 2>/dev/null | awk '{print $1}'; }

# root required (qmp.sock/pidfile/guard live in root-700 dir); re-exec via sudo -n if possible
if [ "$(id -u)" != 0 ]; then
  if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
    exec sudo -n bash "$0" "${ORIG_ARGS[@]}"
  fi
  fail "NEED_ROOT (cannot read $W; run: sudo -n bash $0 ...)" 20
fi

if [ -z "$OUTDIR" ]; then
  [ -n "$CID" ] || { echo "usage: sudo -n bash $0 --cid i30xx [--name ul_screen] [--head N] [--keep-ppm]" >&2; exit 64; }
  OUTDIR="$D/$CID/screenshots"
fi

# ---- preconditions ----
[ -d "$W" ] || fail "NO_WORKDIR $W" 20
[ -e "$GUARD" ] || fail "NO_WINDOW: GUARD_WINDOW_OPEN absent ($GUARD) - screendump is a window-time action; not opening a window" 20
GUARD_TOKEN="$(head -1 "$GUARD" 2>/dev/null | tr -d '\r\n')"

[ -s "$PIDF" ] || fail "NO_PIDFILE $PIDF missing/empty" 21
QPID="$(tr -dc '0-9' < "$PIDF")"
[ -n "$QPID" ] && [ -d "/proc/$QPID" ] || fail "NO_PIDFILE qemu.pid=$QPID not running" 21
QCOMM="$(cat "/proc/$QPID/comm" 2>/dev/null || true)"
case "$QCOMM" in qemu-system-x86*) : ;; *) fail "QEMU_MISMATCH /proc/$QPID/comm=$QCOMM" 22 ;; esac
mapfile -t QALL < <(pgrep -x qemu-system-x86 2>/dev/null)
[ "${#QALL[@]}" = "1" ] || fail "QEMU_MISMATCH qemu-system-x86 count=${#QALL[@]} (need exactly 1): ${QALL[*]}" 22
[ "${QALL[0]}" = "$QPID" ] || fail "QEMU_MISMATCH qemu.pid=$QPID but running=${QALL[0]}" 22

CMDLINE="$(tr '\0' ' ' < "/proc/$QPID/cmdline" 2>/dev/null)"
case "$CMDLINE" in *"-qmp unix:$QMP"*) : ;; *) fail "QMP_PATH: /proc/$QPID/cmdline lacks '-qmp unix:$QMP'" 23 ;; esac
[ -S "$QMP" ] || fail "QMP_SOCK $QMP missing or not a socket" 24

QEMU_EXE_SHA="$(sha "/proc/$QPID/exe" 2>/dev/null || true)"
QEMU_SMP="$(printf '%s\n' "$CMDLINE" | grep -o -- '-smp [^-]*' | head -1 | sed 's/ *$//')"
QEMU_LEVEL="$(printf '%s\n' "$CMDLINE" | grep -o -- 'level=[0-9]*' | head -1 || true)"
QEMU_XSAVE="$(printf '%s\n' "$CMDLINE" | grep -o -- '+xsave' | head -1 || true)"
HOSTNAME_V="$(hostname 2>/dev/null || echo unknown)"

PY_PIL="$(python3 -c 'import PIL;print(PIL.__version__)' 2>/dev/null || true)"
IM_BIN="$(command -v convert 2>/dev/null || command -v magick 2>/dev/null || command -v gm 2>/dev/null || true)"
if [ -n "$PY_PIL" ]; then CONVERTER="pil"; elif [ -n "$IM_BIN" ]; then CONVERTER="imagemagick"; else CONVERTER="none"; fi

log "state: qemu_pid=$QPID comm=$QCOMM guard='$GUARD_TOKEN' smp='$QEMU_SMP' level='$QEMU_LEVEL' xsave='$QEMU_XSAVE'"
log "tools: python3-PIL=${PY_PIL:-absent} imagemagick=${IM_BIN:-absent} -> converter=$CONVERTER"

if [ "$CHECK_ONLY" = "1" ]; then
  echo "CHECK_ONLY WINDOW_OK=1 QMP_OK=1 QEMU_PID=$QPID QEMU_EXE_SHA256=$QEMU_EXE_SHA CONVERTER=$CONVERTER OUTDIR=$OUTDIR"
  exit 0
fi

mkdir -p "$OUTDIR" || fail "OUTDIR $OUTDIR" 25
if id rayai >/dev/null 2>&1; then chown rayai:rayai "$OUTDIR" 2>/dev/null || true; fi

TS="$(date +%Y%m%d_%H%M%S)"
PPM="$OUTDIR/${NAME}_${TS}.ppm"
PNG="$OUTDIR/${NAME}_${TS}.png"

log "QMP screendump -> $PPM"
python3 - "$QMP" "$PPM" "$HEAD" <<'PY'
import json, socket, sys
sock, out, head = sys.argv[1], sys.argv[2], sys.argv[3]
s = socket.socket(socket.AF_UNIX)
s.settimeout(15)
s.connect(sock)
f = s.makefile("rwb", buffering=0)

def read():
    while True:
        line = f.readline()
        if not line:
            raise SystemExit("QMP_EOF")
        d = json.loads(line)
        if "event" not in d:
            return d

read()  # greeting

def q(cmd, **kw):
    msg = {"execute": cmd}
    if kw:
        msg["arguments"] = kw
    f.write(json.dumps(msg).encode() + b"\r\n")
    r = read()
    if "error" in r:
        raise SystemExit("QMP_ERROR %r" % (r["error"],))
    return r.get("return")

q("qmp_capabilities")
args = {"filename": out}
if head != "":
    args["head"] = int(head)
print("QMP_SCREENDUMP_RETURN=%r" % (q("screendump", **args),))
s.close()
PY
QRC=$?
[ "$QRC" = "0" ] || fail "QMP_FAIL rc=$QRC" 25
[ -s "$PPM" ] || fail "QMP_FAIL no PPM produced ($PPM)" 25

read -r PPM_W PPM_H PPM_MAX < <(python3 - "$PPM" <<'PY'
import sys
with open(sys.argv[1], 'rb') as fh:
    magic = fh.readline().strip()
    if magic != b'P6':
        print("0 0 0"); raise SystemExit(0)
    line = fh.readline().split()
    while len(line) < 2:
        line += fh.readline().split()
    w, h = int(line[0]), int(line[1])
    mx = fh.readline().strip()
    print(w, h, mx.decode())
PY
)
[ "${PPM_W:-0}" -gt 0 ] 2>/dev/null || fail "QMP_FAIL bad/empty PPM header ($PPM)" 25
PPM_BYTES="$(stat -c%s "$PPM")"
log "ppm ok: ${PPM_W}x${PPM_H} max=${PPM_MAX:-?} bytes=$PPM_BYTES"

PNG_OK=0
if [ "$CONVERTER" = "pil" ]; then
  python3 - "$PPM" "$PNG" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1])
im.load()
im.save(sys.argv[2], format="PNG")
print("PIL_SAVED", im.size)
PY
  [ $? = 0 ] && [ -s "$PNG" ] && PNG_OK=1
elif [ "$CONVERTER" = "imagemagick" ]; then
  "$IM_BIN" "$PPM" "$PNG" && [ -s "$PNG" ] && PNG_OK=1
fi

if [ "$PNG_OK" != "1" ]; then
  echo "SCREENDUMP_FAIL=CONVERT_FAIL converter=$CONVERTER (PPM kept: $PPM)"
  echo "CONVERT_CMD_PIL=python3 -c 'from PIL import Image; Image.open(\"$PPM\").save(\"$PNG\")'"
  echo "CONVERT_CMD_IM=convert \"$PPM\" \"$PNG\""
  echo "SCREENDUMP_OK_PPM_ONLY=1 PPM=$PPM BYTES=$PPM_BYTES DIM=${PPM_W}x${PPM_H}"
  exit 26
fi

PNG_BYTES="$(stat -c%s "$PNG")"
PNG_SHA="$(sha "$PNG")"
META="$OUTDIR/${NAME}_${TS}.meta.txt"
{
  echo "kind=host_qmp_screendump"
  echo "method=WayB_QMP_screendump"
  echo "captured_at=$(date -Is)"
  echo "host=$HOSTNAME_V"
  echo "qemu_pid=$QPID"
  echo "qemu_exe_sha256=$QEMU_EXE_SHA"
  echo "qemu_smp=$QEMU_SMP"
  echo "qemu_level=$QEMU_LEVEL"
  echo "qemu_xsave=$QEMU_XSAVE"
  echo "guard_token=$GUARD_TOKEN"
  echo "qmp_sock=$QMP"
  echo "png=$(basename "$PNG")"
  echo "png_bytes=$PNG_BYTES"
  echo "png_sha256=$PNG_SHA"
  echo "dim=${PPM_W}x${PPM_H}"
  echo "converter=$CONVERTER"
  echo "ppm_kept=$KEEP_PPM"
  echo "caveat=vga_console_may_not_show_windows_desktop; WayA_in_guest_is_primary"
} > "$META"

if [ "$KEEP_PPM" != "1" ]; then
  python3 - "$PPM" <<'PY'
import os, sys
try:
    os.unlink(sys.argv[1])
except FileNotFoundError:
    pass
PY
fi
if id rayai >/dev/null 2>&1; then chown rayai:rayai "$PNG" "$META" 2>/dev/null || true; fi

echo "SCREENDUMP_PNG=$PNG"
echo "SCREENDUMP_META=$META"
echo "SCREENDUMP_DIM=${PPM_W}x${PPM_H} BYTES=$PNG_BYTES SHA256=$PNG_SHA CONVERTER=$CONVERTER"
echo "SCREENDUMP_OK=1"
exit 0
