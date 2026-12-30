#!/usr/bin/env bash
# i3068 · 02_revert_build_ebx8.sh
# ---------------------------------------------------------------------------
# Revert the EBX=8 patch in the QEMU source tree and rebuild build/qemu-system-x86_64
# back to the pristine state.  NON-APPLIED — operator/root invoked (run as rayai).
#
#   usage: bash 02_revert_build_ebx8.sh [--quarantine-new]
#     --quarantine-new : also rename private_ebx8/ -> private_ebx8.removed_<TS>/
#                        (non-destructive; default: keep the new binary, print its sha)
#
# Does:
#   0) zero-window guard (same as 01_build: GUARD absent / no qemu / no swtpm / no stale sock /
#      no concurrent ninja|cc1) + disk >= 4 GiB
#   1) cpu.c: if sha == patched (e1044384…) -> restore newest cpu.c.bak_pre_ebx8_* whose sha
#      == pristine db07b2cc… ; if no valid backup -> patch -R with 01_nohv_cpuid1_ebx_lp8.diff.
#      if cpu.c == pristine already -> skip.
#   2) ninja -C build -j16 qemu-system-x86_64   (log -> logs/revert_build_ebx8_<TS>.log)
#   3) record build/qemu-system-x86_64 sha vs anchor 1007a416 (MATCH / MISMATCH note)
#   4) NEVER touches the anchor /var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64
#      (sha re-verified at the end).
#   Writes REVERT_RECORD.txt (+ records/REVERT_RECORD_<TS>.txt)
# ---------------------------------------------------------------------------
set -uo pipefail

D="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC=/var/lib/rayai/data/tasks/10/i1814/work/src/qemu-10.2.1
CPU_C="$SRC/target/i386/cpu.c"
BUILD="$SRC/build"
ANCHOR=/var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64
NEW_DIR=/var/lib/rayai/data/tasks/10/i1814/private_ebx8
NEW_BIN="$NEW_DIR/qemu-system-x86_64"
DIFF="$D/01_nohv_cpuid1_ebx_lp8.diff"
W=/root/vfio541-work-1815
JOBS="${JOBS:-16}"
QUARANTINE=0
[ "${1:-}" = "--quarantine-new" ] && QUARANTINE=1

CPU_C_ORIG=db07b2cc4bcb4128b718d5edcd82f421d3da748c584dffef6cc6e38da8423ed8
CPU_C_PATCHED=e1044384724ec9573284fd6b78b957dd20112eb1d65de635540c6e729a378e14
DIFF_SHA=5813b025747c51f59291255a6670eaad6f6eabbf526c2846d0e8f25ba104e999
ANCHOR_SHA=1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3
MIN_FREE_BYTES=$((4 * 1024 * 1024 * 1024))

die() { echo "REFUSE/FAIL: $*" >&2; exit 20; }
log() { echo "[$(date -Is)] $*"; }
sha() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }

echo "=================================================================="
echo " i3068 · 02_revert_build_ebx8.sh  @ $(date -Is)  quarantine_new=$QUARANTINE"
echo "=================================================================="

[ "$(id -u)" = "0" ] && die "must run as rayai (not root)"
[ -d "$SRC" ] || die "source tree missing: $SRC"
[ -f "$CPU_C" ] || die "cpu.c missing: $CPU_C"
[ -f "$BUILD/build.ninja" ] || die "build.ninja missing"
command -v ninja >/dev/null 2>&1 || die "ninja not found"
[ -f "$DIFF" ] || die "diff missing: $DIFF"
[ "$(sha "$DIFF")" = "$DIFF_SHA" ] || die "diff sha mismatch: $(sha "$DIFF")"

# ------------------------------------------------- zero-window guard (fail-closed)
if ! sudo -n test -d "$W" 2>/dev/null; then die "cannot probe $W via sudo -n — fail-closed"; fi
if sudo -n test -e "$W/GUARD_WINDOW_OPEN" 2>/dev/null; then die "GUARD_WINDOW_OPEN present — VM window open; revert only with no window"; fi
if pgrep -x qemu-system-x86 >/dev/null 2>&1; then die "qemu-system-x86 running — window active"; fi
if pgrep -x swtpm >/dev/null 2>&1; then die "swtpm running — window active"; fi
for f in qmp.sock swtpm.sock qemu.pid; do
  if sudo -n test -e "$W/$f" 2>/dev/null; then die "stale/live $W/$f present — inspect/close window first"; fi
done
if pgrep -x ninja >/dev/null 2>&1; then die "another ninja is running"; fi
if pgrep -x cc1 >/dev/null 2>&1; then die "another cc1 is running"; fi
if pgrep -x cc1plus >/dev/null 2>&1; then die "another cc1plus is running"; fi

free_b="$(df --output=avail -B1 "$SRC" 2>/dev/null | tail -1 | tr -d ' ')"
log "disk_avail_bytes=$free_b"
[ "$free_b" -ge "$MIN_FREE_BYTES" ] || die "free disk ${free_b}B < 4GiB"

# ----------------------------------------------------------- 1) restore cpu.c
TS="$(date +%Y%m%d_%H%M%S)"
cur="$(sha "$CPU_C")"
log "cpu.c current sha=$cur"
RESTORE_METHOD="none"
if [ "$cur" = "$CPU_C_PATCHED" ]; then
  # newest valid backup first
  bk=""
  for cand in $(ls -1t "$SRC"/target/i386/cpu.c.bak_pre_ebx8_* 2>/dev/null); do
    if [ "$(sha "$cand")" = "$CPU_C_ORIG" ]; then bk="$cand"; break; fi
  done
  if [ -n "$bk" ]; then
    cp -a "$bk" "$CPU_C" || die "restore from backup failed"
    RESTORE_METHOD="backup:$bk"
  else
    log "no valid backup with pristine sha found — reversing diff with patch -R"
    ( cd "$SRC" && patch -p1 -R --no-backup-if-mismatch < "$DIFF" ) || die "patch -R failed"
    RESTORE_METHOD="patch-R"
  fi
  rsha="$(sha "$CPU_C")"
  [ "$rsha" = "$CPU_C_ORIG" ] || die "post-revert cpu.c sha mismatch: $rsha (want $CPU_C_ORIG)"
  log "cpu.c restored ($RESTORE_METHOD) sha=$rsha"
elif [ "$cur" = "$CPU_C_ORIG" ]; then
  log "cpu.c already pristine ($cur) — nothing to restore"
  RESTORE_METHOD="already-pristine"
else
  die "cpu.c sha unexpected: $cur (neither pristine nor patched) — refusing to touch"
fi

# ------------------------------------------------------------- 2) rebuild build/
mkdir -p "$D/logs" "$D/records"
BLOG="$D/logs/revert_build_ebx8_$TS.log"
log "ninja -C $BUILD -j$JOBS qemu-system-x86_64 (log: $BLOG)"
ninja -C "$BUILD" -j"$JOBS" qemu-system-x86_64 > "$BLOG" 2>&1
rc=$?
log "ninja rc=$rc"
tail -3 "$BLOG" | sed 's/^/  | /'
BUILT="$BUILD/qemu-system-x86_64"
BUILT_SHA="$(sha "$BUILT" 2>/dev/null || true)"
BUILT_SIZE="$(stat -c '%s' "$BUILT" 2>/dev/null || true)"
MATCH="NO"
[ "$BUILT_SHA" = "$ANCHOR_SHA" ] && MATCH="MATCH"
log "build/qemu-system-x86_64 sha=$BUILT_SHA size=$BUILT_SIZE anchor_match=$MATCH"

# ------------------------------------------- 3) anchor untouched + optional quarantine
an_after="$(sha "$ANCHOR")"
[ "$an_after" = "$ANCHOR_SHA" ] || die "ANCHOR CHANGED! sha=$an_after (expected $ANCHOR_SHA)"
log "anchor untouched (sha=$an_after)"

NEW_DIR_STATE="kept"
NEW_SHA=""
if [ -f "$NEW_BIN" ]; then NEW_SHA="$(sha "$NEW_BIN")"; fi
if [ "$QUARANTINE" = "1" ]; then
  if [ -d "$NEW_DIR" ]; then
    QDIR="${NEW_DIR}.removed_${TS}"
    mv "$NEW_DIR" "$QDIR" && NEW_DIR_STATE="renamed_to:$QDIR" || NEW_DIR_STATE="rename_failed"
  else
    NEW_DIR_STATE="absent"
  fi
fi

REC="$D/REVERT_RECORD.txt"
{
  echo "# i3068 REVERT_RECORD (written by 02_revert_build_ebx8.sh @ $TS)"
  echo "TS=$TS"
  echo "RESTORE_METHOD=$RESTORE_METHOD"
  echo "CPU_C=$CPU_C"
  echo "CPU_C_SHA_AFTER=$(sha "$CPU_C")"
  echo "BUILD_RC=$rc"
  echo "BUILD_LOG=$BLOG"
  echo "BUILT_BIN=$BUILT"
  echo "BUILT_BIN_SHA256=$BUILT_SHA"
  echo "BUILT_BIN_SIZE=$BUILT_SIZE"
  echo "ANCHOR_PATH=$ANCHOR"
  echo "ANCHOR_SHA256=$ANCHOR_SHA"
  echo "ANCHOR_SHA256_AFTER=$an_after"
  echo "BUILD_BIN_EQUALS_ANCHOR=$MATCH"
  echo "NEW_DIR=$NEW_DIR"
  echo "NEW_DIR_STATE=$NEW_DIR_STATE"
  echo "NEW_BIN_SHA256_LAST=$NEW_SHA"
} > "$REC"
cp -f "$REC" "$D/records/REVERT_RECORD_$TS.txt"

cat "$REC"
echo "------------------------------------------------------------------"
if [ "$rc" = "0" ]; then
  echo "REVERT_OK cpu.c=$CPU_C_ORIG build_bin_equals_anchor=$MATCH new_dir=$NEW_DIR_STATE"
else
  echo "REVERT_PARTIAL cpu.c reverted but ninja rc=$rc (see $BLOG)"
  exit 21
fi
exit 0
