#!/bin/bash
# Install patched kvm.ko / kvm-intel.ko on the running host (must be run as root,
# with no VM running and /dev/kvm not in use).
#
# Usage:
#   KVM_KO=/path/to/kvm.ko KVM_INTEL_KO=/path/to/kvm-intel.ko bash scripts/install_kvm_modules.sh
#
# Saves backups under /root/vfio541/kvm-mod-backup-<timestamp>/ and writes
# rollback_kvm_modules.sh next to them.
set -Eeuo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/.." && pwd)
KERNEL=$(uname -r)
KMODDIR=/lib/modules/$KERNEL/kernel/arch/x86/kvm
KVM_KO=${KVM_KO:?set KVM_KO to the built kvm.ko}
KVM_INTEL_KO=${KVM_INTEL_KO:?set KVM_INTEL_KO to the built kvm-intel.ko}

TS=$(date +%Y%m%d-%H%M%S)
BK=/root/vfio541/kvm-mod-backup-$TS
mkdir -p "$BK"
echo "== backup -> $BK"
[ -f "$KMODDIR/kvm.ko.zst" ] && cp -a "$KMODDIR/kvm.ko.zst" "$BK/" && cp -a "$KMODDIR/kvm.ko.zst" "$BK/kvm.ko.zst.bak"
[ -f "$KMODDIR/kvm-intel.ko.zst" ] && cp -a "$KMODDIR/kvm-intel.ko.zst" "$BK/"
for m in kvm kvm_intel; do
  [ -r /sys/module/$m/srcversion ] && echo "$m $(cat /sys/module/$m/srcversion)" >> "$BK/srcversion_before.txt" || true
done
cat > "$BK/rollback.sh" <<EOF
#!/bin/bash
set -Eeuo pipefail
modprobe -r kvm_intel 2>/dev/null || rmmod kvm_intel 2>/dev/null || true
modprobe -r kvm 2>/dev/null || rmmod kvm 2>/dev/null || true
[ -f "$BK/kvm.ko.zst" ] && cp -a "$BK/kvm.ko.zst" "$KMODDIR/kvm.ko.zst"
[ -f "$BK/kvm-intel.ko.zst" ] && cp -a "$BK/kvm-intel.ko.zst" "$KMODDIR/kvm-intel.ko.zst"
depmod -a $KERNEL
modprobe kvm
modprobe kvm_intel
echo "rollback done: kvm=\$(cat /sys/module/kvm/srcversion 2>/dev/null) kvm_intel=\$(cat /sys/module/kvm_intel/srcversion 2>/dev/null)"
EOF
chmod +x "$BK/rollback.sh"

echo "== install modules"
zstd -q -f "$KVM_KO" -o "$KMODDIR/kvm.ko.zst"
zstd -q -f "$KVM_INTEL_KO" -o "$KMODDIR/kvm-intel.ko.zst"
depmod -a "$KERNEL"

# persist Locky tuning (rule4 cap 200 is compiled in; these are the runtime params)
install -D -m 0644 "$REPO/configs/modprobe.d/99-kvm-nohv-locky.conf" /etc/modprobe.d/99-kvm-nohv-locky.conf

# reload
if pgrep -x qemu-system-x86 >/dev/null || pgrep -x swtpm >/dev/null; then
  echo "ERROR: VM is running; stop it first" >&2; exit 1
fi
modprobe -r kvm_intel || true
modprobe -r kvm || true
modprobe kvm
modprobe kvm_intel

echo "== post-install check"
echo "kvm      srcversion: $(cat /sys/module/kvm/srcversion 2>/dev/null)"
echo "kvm_intel srcversion: $(cat /sys/module/kvm_intel/srcversion 2>/dev/null)"
for p in nohv_locky_B nohv_locky_SLOPE nohv_locky_MIN nohv_locky_FLOOR nohv_tf_dbfix nohv_rewind_adaptive; do
  v=$(cat /sys/module/kvm_intel/parameters/$p 2>/dev/null || true)
  [ -n "$v" ] && echo "$p=$v"
done
dmesg | tail -5
echo "rollback script: $BK/rollback.sh"
