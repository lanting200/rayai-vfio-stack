#!/bin/bash
# Bind the GTX 1660 (4 PCI functions, IOMMU group 46 on the reference host) to vfio-pci.
# Reference host PCI ids:
#   0000:03:00.0 10de:2184 (VGA)   0000:03:00.1 10de:1aeb (HDMI audio)
#   0000:03:00.2 10de:1aec (USB)   0000:03:00.3 10de:1aed (UCSI)
#
# Usage: bash scripts/bind_vfio.sh [ids]
#   default ids = 10de:2184,10de:1aeb,10de:1aec,10de:1aed
set -Eeuo pipefail

IDS=${1:-10de:2184,10de:1aeb,10de:1aec,10de:1aed}

echo "== write /etc/modprobe.d/vfio-win11-gpu.conf"
cat > /etc/modprobe.d/vfio-win11-gpu.conf <<EOF
# GTX 1660 (iommu group 46) -> vfio-pci at boot
options vfio-pci ids=$IDS
softdep nvidia pre: vfio-pci
softdep nvidia_modeset pre: vfio-pci
softdep nvidia_drm pre: vfio-pci
softdep nouveau pre: vfio-pci
EOF

cat > /etc/modules-load.d/vfio-win11.conf <<EOF
vfio-pci
EOF

cat > /etc/modprobe.d/99-no-nouveau.conf <<EOF
blacklist nouveau
options nouveau modeset=0
EOF

echo "== rebuild initramfs so vfio-pci loads before nvidia/nouveau at boot"
update-initramfs -u -k all

echo "== current binding"
for d in /sys/bus/pci/devices/0000:03:00.*; do
  echo "$(basename "$d") vendor=$(cat "$d/vendor") device=$(cat "$d/device") driver=$(basename "$(readlink -f "$d/driver" 2>/dev/null)" 2>/dev/null || echo none) group=$(basename "$(readlink -f "$d/iommu_group")")"
done

echo "== verify IOMMU group devices (expect 4) and vfio nodes"
ls -1 /sys/kernel/iommu_groups/46/devices/ 2>/dev/null
ls -l /dev/vfio/46 /dev/kvm 2>/dev/null || true
echo "(reboot required if the driver column does not show vfio-pci)"
