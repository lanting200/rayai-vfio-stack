#!/usr/bin/env bash
# stage_guest_check_i2648.sh — stage the i2648-fixed workcopy guest-check (mv-not-rm backup).
# 6th window23 robustness patch helper (NON-APPLIED; never run by the i2648 worker).
# Refuses real workcopy/native/bak paths unless --owner-approved is given (owner/root
# runs it before window23 AFTER the owner ruling; default fail-closed, zero side effect).
# usage:
#   stage_guest_check_i2648.sh --target <dir> --owner-approved   # backup old + install new + sha verify
#   stage_guest_check_i2648.sh --target <dir> --rollback <backup-dir>
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$HERE/guest-check_i2648"
WANT_SHA="dc5f442b4a78cac36e776b0d4d8c6361561de9d8602f9a016fd6ef0493663d5f"
MODE=""; TARGET=""; BACKUP=""; APPROVED=0
while [ $# -gt 0 ]; do
  case "$1" in
    --target) TARGET="${2:-}"; shift 2 ;;
    --owner-approved) APPROVED=1; shift ;;
    --rollback) MODE=rollback; BACKUP="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) echo "ERR unknown arg $1" >&2; exit 2 ;;
  esac
done
[ -n "$TARGET" ] || { echo "ERR: --target <dir> required" >&2; exit 2; }
case "$TARGET" in
  /root/vfio541-native|/root/vfio541-native/*|/root/vfio541-native.bak*|/root/vfio541-work-*|/home/win11-vm*)
    if [ "$APPROVED" != "1" ]; then echo "FAIL_CLOSED: refusing $TARGET without --owner-approved" >&2; exit 20; fi ;;
esac
sha_of(){ sha256sum "$1" 2>/dev/null | awk '{print $1}'; }
if [ "$MODE" = "rollback" ]; then
  [ -n "$BACKUP" ] && [ -f "$BACKUP/guest-check" ] || { echo "FAIL_CLOSED: backup missing $BACKUP/guest-check" >&2; exit 20; }
  cp -f "$BACKUP/guest-check" "$TARGET/guest-check" && chmod 755 "$TARGET/guest-check"
  echo "RESTORED $TARGET/guest-check sha=$(sha_of "$TARGET/guest-check")"; exit 0
fi
[ -f "$SRC" ] || { echo "FAIL_CLOSED: missing $SRC" >&2; exit 20; }
[ "$(sha_of "$SRC")" = "$WANT_SHA" ] || { echo "FAIL_CLOSED: source sha mismatch" >&2; exit 20; }
if [ -f "$TARGET/guest-check" ]; then
  BK="$TARGET/.guest_check_backup_$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$BK" && cp -p "$TARGET/guest-check" "$BK/guest-check" || { echo "FAIL_CLOSED: backup failed" >&2; exit 20; }
  echo "BACKUP=$BK/guest-check sha=$(sha_of "$BK/guest-check")"
fi
cp "$SRC" "$TARGET/guest-check" && chmod 755 "$TARGET/guest-check"
got="$(sha_of "$TARGET/guest-check")"
if [ "$got" = "$WANT_SHA" ]; then echo "STAGE_GUEST_CHECK=PASS sha=$got path=$TARGET/guest-check"; exit 0; fi
echo "STAGE_GUEST_CHECK=FAIL got=$got want=$WANT_SHA" >&2; exit 20
