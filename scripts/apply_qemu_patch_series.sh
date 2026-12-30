#!/bin/bash
# Apply the RAYAI QEMU 10.2.1 patch series to a clean qemu-10.2.1 source tree.
# Usage: QEMU_SRC=/path/to/qemu-10.2.1 bash scripts/apply_qemu_patch_series.sh
set -Eeuo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/.." && pwd)
D=$REPO/patches/qemu/10.2.1
SRC=${QEMU_SRC:?set QEMU_SRC to the extracted qemu-10.2.1 source tree}

cd "$SRC"
echo "== applying RAYAI QEMU 10.2.1 patch series to $SRC"

# Optional Debian "+ds" source adaptation patches (only needed when building
# from the blobs-stripped qemu_10.2.1+ds.orig.tar.xz tarball):
#   patches/qemu/10.2.1/D1_skip_unpack_edk2_blobs.patch
#   patches/qemu/10.2.1/D2_skip_install_dtb.patch
if [ "${APPLY_DEBIAN_DS_PATCHES:-0}" = "1" ]; then
  patch -p1 --fuzz=0 < "$D/D1_skip_unpack_edk2_blobs.patch"
  patch -p1 --fuzz=0 < "$D/D2_skip_install_dtb.patch"
fi

apply() {
  local p="$1"
  echo "--- patch $p"
  patch -p1 --fuzz=0 < "$D/$p"
}

apply P0_spcr_ubuntu.patch
apply P1_thermalzone.diff
apply P2_waet_fadt_pnp_wsmt.diff
apply P3_smbios_C1_D3_merged.diff
apply P4_pci_vendor.diff
apply P5_cpu6_ecx1.diff

# Optional (Broadwell-C / CPU-Z identity tuning; NOT used by the final A-tier Westmere config):
#   P6_msr_platform_id_0x17.diff
#   P7_broadwell_c_cache_info.diff
if [ "${APPLY_OPTIONAL_P6_P7:-0}" = "1" ]; then
  apply optional/P6_msr_platform_id_0x17.diff
  apply optional/P7_broadwell_c_cache_info.diff
fi

echo "== patch series applied OK"
