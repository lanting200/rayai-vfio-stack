#!/usr/bin/env bash
# i3068 · 01_build_private_qemu_ebx8.sh
# ---------------------------------------------------------------------------
# NON-APPLIED build script for the EBX=8 private QEMU 10.2.1
#   (CPUID.1:EBX[23:16] clamped to <=8 via nohv_cpuid1_ebx_lp8.diff).
#
# 明文注记（执行前置条件，脚本内部同样 fail-closed 校验）：
#   ★ 仅允许在无 VM 窗时执行（GUARD_WINDOW_OPEN 不在位 / 无 qemu / 无 swtpm /
#     无 stale qmp.sock swtpm.sock qemu.pid / 无并发 ninja|cc1）。
#   ★ 本脚本从不启动窗口、不写 /root/vfio541-work-1815、不改 run.sh、不改 kvm
#     模块、不改 baseline、不覆盖 1007a416 锚点二进制。
#   ★ 必须以 rayai（非 root）运行：build 树属 rayai，root 运行会产生 root 属主
#     的对象文件。sudo -n 只用于只读探测 /root/vfio541-work-1815 的 GUARD。
#
# 流程：
#   0) 磁盘余量 >= 4 GiB、源树 cpu.c == db07b2cc…（未打补丁）、diff == 5813b025…、
#      锚点 private/qemu-system-x86_64 == 1007a416…（85055640B）、private_ebx8 不存在
#   1) 备份 $SRC/target/i386/cpu.c -> cpu.c.bak_pre_ebx8_<TS>（390745B）
#   2) patch -p1 应用 01_nohv_cpuid1_ebx_lp8.diff -> cpu.c sha == e1044384…
#   3) ninja -C build -j16 qemu-system-x86_64（日志落 $D/logs/build_ebx8_<TS>.log）
#   4) 安装 build/qemu-system-x86_64 ->
#        /var/lib/rayai/data/tasks/10/i1814/private_ebx8/qemu-system-x86_64
#      （新目录、保 basename qemu-system-x86_64；锚点 1007a416 不被覆盖，末尾复核）
#   5) 记录 sha256/字节数/--version 到 $D/BUILD_RECORD.txt（03 起窗脚本读取）
#      + 存档副本 $D/records/BUILD_RECORD_<TS>.txt
#
# 用法： bash 01_build_private_qemu_ebx8.sh        # 以 rayai 运行
#   env: JOBS=16（默认）  FORCE=1（允许覆盖已存在的 private_ebx8 二进制）
# ---------------------------------------------------------------------------
set -uo pipefail

D="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC=/var/lib/rayai/data/tasks/10/i1814/work/src/qemu-10.2.1
CPU_C="$SRC/target/i386/cpu.c"
BUILD="$SRC/build"
ANCHOR=/var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64
ANCHOR_DIR=/var/lib/rayai/data/tasks/10/i1814/private
NEW_DIR=/var/lib/rayai/data/tasks/10/i1814/private_ebx8
NEW_BIN="$NEW_DIR/qemu-system-x86_64"
DIFF="$D/01_nohv_cpuid1_ebx_lp8.diff"
W=/root/vfio541-work-1815
JOBS="${JOBS:-16}"

CPU_C_ORIG=db07b2cc4bcb4128b718d5edcd82f421d3da748c584dffef6cc6e38da8423ed8
CPU_C_PATCHED=e1044384724ec9573284fd6b78b957dd20112eb1d65de635540c6e729a378e14
DIFF_SHA=5813b025747c51f59291255a6670eaad6f6eabbf526c2846d0e8f25ba104e999
ANCHOR_SHA=1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3
ANCHOR_SIZE=85055640
MIN_FREE_BYTES=$((4 * 1024 * 1024 * 1024))

die() { echo "REFUSE/FAIL: $*" >&2; exit 20; }
log() { echo "[$(date -Is)] $*"; }
sha() { sha256sum "$1" 2>/dev/null | awk '{print $1}'; }

echo "=================================================================="
echo " i3068 · 01_build_private_qemu_ebx8.sh  @ $(date -Is)"
echo " user=$(id -un) uid=$(id -u) host=$(hostname)"
echo " SRC=$SRC"
echo " NEW_BIN=$NEW_BIN"
echo "=================================================================="

# ---------------------------------------------------------------- run-as guard
if [ "$(id -u)" = "0" ]; then
  die "must run as rayai (not root): build tree is rayai-owned; root would create root-owned objects"
fi

# ---------------------------------------------------------------- static checks
[ -d "$SRC" ] || die "source tree missing: $SRC"
[ -f "$CPU_C" ] || die "cpu.c missing: $CPU_C"
[ -f "$BUILD/build.ninja" ] || die "build.ninja missing: $BUILD/build.ninja"
command -v ninja >/dev/null 2>&1 || die "ninja not found in PATH"
command -v patch >/dev/null 2>&1 || die "patch not found in PATH"
[ -f "$DIFF" ] || die "diff missing: $DIFF"
[ "$(sha "$DIFF")" = "$DIFF_SHA" ] || die "diff sha mismatch: $(sha "$DIFF") != $DIFF_SHA"

# ------------------------------------------------- zero-window guard (fail-closed)
if ! sudo -n test -d "$W" 2>/dev/null; then
  die "cannot probe $W via sudo -n (window guard unverifiable) — fail-closed; do not build while window state is unknown"
fi
if sudo -n test -e "$W/GUARD_WINDOW_OPEN" 2>/dev/null; then
  die "GUARD_WINDOW_OPEN present in $W — a VM window is open. Build ONLY with no window (close it first)"
fi
if pgrep -x qemu-system-x86 >/dev/null 2>&1; then die "qemu-system-x86 process is running — window active"; fi
if pgrep -x swtpm >/dev/null 2>&1; then die "swtpm process is running — window active"; fi
for f in qmp.sock swtpm.sock qemu.pid; do
  if sudo -n test -e "$W/$f" 2>/dev/null; then die "stale/live $W/$f present — inspect/close window first"; fi
done
if pgrep -x ninja >/dev/null 2>&1; then die "another ninja is running — no concurrent builds"; fi
if pgrep -x cc1 >/dev/null 2>&1; then die "another cc1 is running — no concurrent builds"; fi
if pgrep -x cc1plus >/dev/null 2>&1; then die "another cc1plus is running — no concurrent builds"; fi

# ------------------------------------------------------------------- disk check
free_b="$(df --output=avail -B1 "$SRC" 2>/dev/null | tail -1 | tr -d ' ')"
[ -n "$free_b" ] || die "cannot read df avail for $SRC"
log "disk_avail_bytes=$free_b (min required $MIN_FREE_BYTES)"
[ "$free_b" -ge "$MIN_FREE_BYTES" ] || die "free disk ${free_b}B < 4GiB — refusing to build (host is at 96%)"

# ------------------------------------------------------------ source state check
cur="$(sha "$CPU_C")"
log "cpu.c current sha=$cur"
if [ "$cur" = "$CPU_C_PATCHED" ]; then
  die "cpu.c is already patched ($cur) — run 02_revert_build_ebx8.sh first (or inspect manually)"
fi
[ "$cur" = "$CPU_C_ORIG" ] || die "cpu.c sha unexpected: $cur (expected pristine $CPU_C_ORIG)"

# -------------------------------------------------------------- anchor integrity
[ -f "$ANCHOR" ] || die "anchor binary missing: $ANCHOR"
[ "$(sha "$ANCHOR")" = "$ANCHOR_SHA" ] || die "anchor sha mismatch: $(sha "$ANCHOR") != $ANCHOR_SHA"
[ "$(stat -c '%s' "$ANCHOR")" = "$ANCHOR_SIZE" ] || die "anchor size mismatch: $(stat -c '%s' "$ANCHOR")"
[ "$NEW_DIR" != "$ANCHOR_DIR" ] || die "NEW_DIR == anchor dir — refusing (must be a NEW directory)"
log "anchor OK sha=$ANCHOR_SHA size=$ANCHOR_SIZE"

if [ -e "$NEW_BIN" ] && [ "${FORCE:-0}" != "1" ]; then
  die "$NEW_BIN already exists (set FORCE=1 to overwrite; otherwise inspect/revert first)"
fi

# ------------------------------------------------------------------ 1) backup
TS="$(date +%Y%m%d_%H%M%S)"
BK="$SRC/target/i386/cpu.c.bak_pre_ebx8_$TS"
cp -a "$CPU_C" "$BK" || die "backup failed: $BK"
[ "$(sha "$BK")" = "$CPU_C_ORIG" ] || die "backup sha mismatch: $(sha "$BK")"
log "backup: $BK (sha=$CPU_C_ORIG)"

# ------------------------------------------------------------------- 2) apply
log "apply $DIFF with patch -p1 (cwd=$SRC)"
if ! ( cd "$SRC" && patch -p1 --no-backup-if-mismatch < "$DIFF" ); then
  log "patch failed — restoring backup"
  cp -a "$BK" "$CPU_C"
  die "patch failed (cpu.c restored from backup)"
fi
new_cpu="$(sha "$CPU_C")"
if [ "$new_cpu" != "$CPU_C_PATCHED" ]; then
  log "post-patch cpu.c sha mismatch: $new_cpu (want $CPU_C_PATCHED) — restoring backup"
  cp -a "$BK" "$CPU_C"
  die "post-patch sha mismatch (cpu.c restored)"
fi
log "cpu.c patched sha=$new_cpu"
grep -n 'num = MIN(num, 8);' "$CPU_C" | head -3

# ------------------------------------------------------------------- 3) build
mkdir -p "$D/logs" "$D/records"
BLOG="$D/logs/build_ebx8_$TS.log"
log "ninja -C $BUILD -j$JOBS qemu-system-x86_64  (log: $BLOG)"
ninja -C "$BUILD" -j"$JOBS" qemu-system-x86_64 > "$BLOG" 2>&1
rc=$?
log "ninja rc=$rc"
tail -5 "$BLOG" | sed 's/^/  | /'
if [ "$rc" != "0" ]; then
  die "ninja failed (rc=$rc) — see $BLOG ; cpu.c remains patched; run 02_revert_build_ebx8.sh to revert"
fi

BUILT="$BUILD/qemu-system-x86_64"
[ -x "$BUILT" ] || die "built binary missing/not executable: $BUILT"
bsha="$(sha "$BUILT")"; bsize="$(stat -c '%s' "$BUILT")"
log "built binary: sha=$bsha size=$bsize"
if [ "$bsha" = "$ANCHOR_SHA" ]; then
  die "built binary sha equals anchor ($ANCHOR_SHA) — patch did not change the output; refusing to publish"
fi

# -------------------------------------------------------- 4) install to NEW_DIR
mkdir -p "$NEW_DIR" || die "mkdir $NEW_DIR failed"
chmod 700 "$NEW_DIR"
tmp="$NEW_BIN.tmp.$$"
install -m 0700 "$BUILT" "$tmp" || die "install to $tmp failed"
mv -f "$tmp" "$NEW_BIN" || die "mv to $NEW_BIN failed"
[ "$(sha "$NEW_BIN")" = "$bsha" ] || die "installed binary sha mismatch: $(sha "$NEW_BIN") != $bsha"
[ "$(stat -c '%s' "$NEW_BIN")" = "$bsize" ] || die "installed binary size mismatch"

# ----------------------------------------- anchor must be UNTOUCHED after build
an_after="$(sha "$ANCHOR")"
[ "$an_after" = "$ANCHOR_SHA" ] || die "ANCHOR CHANGED during build! sha=$an_after (expected $ANCHOR_SHA)"
log "anchor untouched after build (sha=$an_after)"

# --------------------------------------------------------------- version sanity
VER="$("$NEW_BIN" --version 2>&1 | head -1 || true)"
log "new binary --version: $VER"
case "$VER" in
  *10.2.1*) : ;;
  *) log "WARN: --version line does not contain 10.2.1 (got: $VER)" ;;
esac

# ----------------------------------------------------------------- 5) record
REC="$D/BUILD_RECORD.txt"
{
  echo "# i3068 BUILD_RECORD (written by 01_build_private_qemu_ebx8.sh @ $TS) — read by 03_open_window_ebx8_root.sh"
  echo "TS=$TS"
  echo "NEW_QEMU_BIN=$NEW_BIN"
  echo "NEW_QEMU_SHA256=$bsha"
  echo "NEW_QEMU_BYTES=$bsize"
  echo "NEW_QEMU_VERSION_LINE=$VER"
  echo "ANCHOR_PATH=$ANCHOR"
  echo "ANCHOR_SHA256=$ANCHOR_SHA"
  echo "ANCHOR_SIZE=$ANCHOR_SIZE"
  echo "ANCHOR_SHA256_AFTER=$an_after"
  echo "CPU_C=$CPU_C"
  echo "CPU_C_SHA_BEFORE=$CPU_C_ORIG"
  echo "CPU_C_SHA_AFTER=$new_cpu"
  echo "CPU_C_BACKUP=$BK"
  echo "DIFF=$DIFF"
  echo "DIFF_SHA=$DIFF_SHA"
  echo "BUILD_CMD=ninja -C $BUILD -j$JOBS qemu-system-x86_64"
  echo "BUILD_LOG=$BLOG"
  echo "BUILD_RC=$rc"
  echo "BUILT_BIN=$BUILT"
  echo "BUILT_BIN_SHA256=$bsha"
} > "$REC" || die "write $REC failed"
cp -f "$REC" "$D/records/BUILD_RECORD_$TS.txt" || die "archive record failed"

echo "------------------------------------------------------------------"
cat "$REC"
echo "------------------------------------------------------------------"
echo "BUILD_OK new=$NEW_BIN sha=$bsha size=$bsize"
echo "NEXT: bash 04_verify_state.sh   (read-only)  |  root window: sudo -n bash 03_open_window_ebx8_root.sh"
exit 0
