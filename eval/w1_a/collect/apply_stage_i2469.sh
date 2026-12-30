#!/usr/bin/env bash
# i2469 apply_stage_i2469.sh — stage/rollback the DRAFT collector-side patch set.
#   DRAFT ONLY.  Never touches /root/vfio541-native*, /root/vfio541-work-*, win11.qcow2,
#   locks, sysfs, or running VMs.  Staging is done into a caller-provided directory
#   (e.g. a new workcopy/executor staging area) and is fully reversible (mv-not-rm).
#
# usage:
#   apply_stage_i2469.sh --stage <target-dir>
#   apply_stage_i2469.sh --rollback <target-dir> --backup <backup-dir>
#   apply_stage_i2469.sh                      # dry-run plan only
#
# Deployed layout (relative to <target-dir>):
#   collect/collect_stateA_541n.sh              (r4: f753c796 -> 7128b37c)
#   collect/guest_collect_stateA_541n.ps1       (i2648 1746cd50: bounded CPU-Z)
#   tools_eof/i630_tool_pafish.ps1              (e8266609; raw89 PAFRAW)
#   tools_eof/i630_tool_alk.ps1                 (a3dd2b06, unchanged)
#   tools_eof/i630_tool_hvdet.ps1               (466494e2, unchanged)
#   tools_eof/i630_tool_vmp.ps1                 (527cb335, unchanged)
#   tools_eof/i630_tool_nohv.ps1                (bb554de5, unchanged)
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAGE_SRC_COLLECT="$HERE/collect_stateA_541n_r4_i2469.sh"
STAGE_SRC_GUEST="$HERE/guest_collect_stateA_541n.ps1"
STAGE_SRC_PAFISH="$HERE/tools_eof/i630_tool_pafish.ps1"
ORIG_TOOLS="/var/lib/rayai/data/tasks/10/i1952/tools_eof"

MODE=""; TARGET=""; BACKUP=""
while [ $# -gt 0 ]; do
  case "$1" in
    --stage) MODE="stage"; TARGET="${2:-}"; shift 2 ;;
    --rollback) MODE="rollback"; TARGET="${2:-}"; shift 2 ;;
    --backup) BACKUP="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) echo "ERR: unknown arg $1" >&2; exit 2 ;;
  esac
done

is_forbidden() {  # refuse real workcopy/native/bak paths (fail-closed)
  case "$1" in
    /root/vfio541-native|/root/vfio541-native/*|/root/vfio541-native.bak*|/root/vfio541-work-*|/home/win11-vm*)
      return 0 ;;
  esac
  return 1
}

if [ -z "$MODE" ]; then
  echo "DRY_RUN=1 plan:"
  echo "  stage:   collect/collect_stateA_541n.sh (from $(basename "$STAGE_SRC_COLLECT"))"
  echo "           collect/guest_collect_stateA_541n.ps1 (unchanged)"
  echo "           tools_eof/i630_tool_pafish.ps1 (patched raw89) + 4 unchanged tool ps1"
  echo "  rollback: restores pre-staging files from <backup> manifest (mv-not-rm)"
  echo "  new pins: collector adaeec225129993f14cfc02b838df9a1f815b9e2c3f44a094b3fb8e50d9a66b3"
  echo "            pafish ps1 e826660909be4411971fa92b888b15fbb04a7fee150e53a8a9e7b3bae1df23cc"
  exit 0
fi
[ -n "$TARGET" ] || { echo "ERR: --stage/--rollback requires <target-dir>" >&2; exit 2; }
if is_forbidden "$TARGET"; then
  echo "ERR: refusing forbidden path '$TARGET' (real workcopy/native/bak are read-only for this draft)" >&2
  exit 20
fi

sha_of() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }
for f in "$STAGE_SRC_COLLECT" "$STAGE_SRC_GUEST" "$STAGE_SRC_PAFISH"; do
  [ -f "$f" ] || { echo "ERR: missing source $f" >&2; exit 20; }
done
for t in i630_tool_alk.ps1 i630_tool_hvdet.ps1 i630_tool_vmp.ps1 i630_tool_nohv.ps1; do
  [ -f "$ORIG_TOOLS/$t" ] || { echo "ERR: missing orig tool $ORIG_TOOLS/$t" >&2; exit 20; }
done

FILES=(
  "collect/collect_stateA_541n.sh|$STAGE_SRC_COLLECT|adaeec225129993f14cfc02b838df9a1f815b9e2c3f44a094b3fb8e50d9a66b3"
  "collect/guest_collect_stateA_541n.ps1|$STAGE_SRC_GUEST|1746cd50a32fea8bf2b8c34a864dbd41071e58d20fb09bb74cf40c002a885868"
  "tools_eof/i630_tool_pafish.ps1|$STAGE_SRC_PAFISH|e826660909be4411971fa92b888b15fbb04a7fee150e53a8a9e7b3bae1df23cc"
  "tools_eof/i630_tool_alk.ps1|$ORIG_TOOLS/i630_tool_alk.ps1|a3dd2b06dd332e35f9b2edd638da1148d7f894d4eabce1e1014485e5887c41bc"
  "tools_eof/i630_tool_hvdet.ps1|$ORIG_TOOLS/i630_tool_hvdet.ps1|466494e2ef688837102806e24c120c0ec73daa66b4259eeca6b1e316b5bd893d"
  "tools_eof/i630_tool_vmp.ps1|$ORIG_TOOLS/i630_tool_vmp.ps1|527cb3351c27235e363707e65b55ad464b451ae330adcc4793a3f94058a50ed7"
  "tools_eof/i630_tool_nohv.ps1|$ORIG_TOOLS/i630_tool_nohv.ps1|bb554de506c2e46844d5fdccaae1caae5ce21c4323be02d376bc062355adafa8"
)

if [ "$MODE" = "stage" ]; then
  mkdir -p "$TARGET" || exit 20
  BACKUP="${BACKUP:-$TARGET/.i2469_backup_$(date +%Y%m%d-%H%M%S)}"
  if [ -d "$BACKUP" ]; then BACKUP="${BACKUP}_$$"; fi
  mkdir -p "$BACKUP" || exit 20
  MAN="$BACKUP/MANIFEST.tsv"; : > "$MAN"
  bad=0
  for spec in "${FILES[@]}"; do
    IFS='|' read -r rel src want <<< "$spec"
    dst="$TARGET/$rel"; mkdir -p "$(dirname "$dst")"
    if [ -f "$dst" ]; then
      bk="$BACKUP/$rel"
      mkdir -p "$(dirname "$bk")"
      mv "$dst" "$bk" || { echo "ERR: backup mv failed $dst" >&2; exit 20; }
      printf '%s\t%s\t%s\n' "$rel" "$bk" "BACKED_UP" >> "$MAN"
    else
      printf '%s\t%s\t%s\n' "$rel" "" "NEW" >> "$MAN"
    fi
    cp "$src" "$dst" || { echo "ERR: copy failed $src -> $dst" >&2; exit 20; }
    got="$(sha_of "$dst")"
    if [ "$got" = "$want" ]; then echo "STAGED $rel sha=$got"
    else echo "STAGE_SHA_MISMATCH $rel got=$got want=$want" >&2; bad=1; fi
  done
  echo "STAGE_BACKUP_DIR=$BACKUP"
  echo "STAGE_MANIFEST=$MAN"
  [ "$bad" = "0" ] && echo "STAGE_RESULT=PASS" || { echo "STAGE_RESULT=FAIL"; exit 20; }
  exit 0
fi

# ---- rollback ----
[ -n "$BACKUP" ] || { echo "ERR: --rollback requires --backup <backup-dir>" >&2; exit 2; }
MAN="$BACKUP/MANIFEST.tsv"
[ -f "$MAN" ] || { echo "ERR: manifest missing $MAN" >&2; exit 20; }
while IFS=$'\t' read -r rel bk state; do
  [ -n "$rel" ] || continue
  dst="$TARGET/$rel"
  if [ "$state" = "BACKED_UP" ] && [ -f "$bk" ]; then
    mv -f "$bk" "$dst" || { echo "ERR: restore mv failed $bk -> $dst" >&2; exit 20; }
    echo "RESTORED $rel"
  else
    if [ -f "$dst" ]; then
      mkdir -p "$BACKUP/rolledback/$(dirname "$rel")"
      mv "$dst" "$BACKUP/rolledback/$rel" || exit 20
      echo "REMOVED_NEW $rel (moved to $BACKUP/rolledback/$rel)"
    else
      echo "ALREADY_ABSENT $rel"
    fi
  fi
done < "$MAN"
echo "ROLLBACK_RESULT=PASS"
exit 0
