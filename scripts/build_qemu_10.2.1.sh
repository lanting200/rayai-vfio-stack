#!/bin/bash
# Build the private QEMU 10.2.1 binary (GPU passthrough / SMBIOS / ACPI patch set).
# Usage:
#   QEMU_SRC=/path/to/qemu-10.2.1 bash scripts/build_qemu_10.2.1.sh
# Output: $QEMU_SRC/build/qemu-system-x86_64
set -Eeuo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/.." && pwd)
SRC=${QEMU_SRC:?set QEMU_SRC to the extracted qemu-10.2.1 source tree}

# 1) apply the RAYAI patch series (P0..P5; set APPLY_OPTIONAL_P6_P7=1 to add P6/P7;
#    set APPLY_DEBIAN_DS_PATCHES=1 if building from qemu_10.2.1+ds.orig.tar.xz)
QEMU_SRC="$SRC" bash "$HERE/apply_qemu_patch_series.sh"

# 2) configure (flags recorded in patches/qemu/10.2.1/verify/05_build_manifest.txt)
mkdir -p "$SRC/build"
cd "$SRC/build"
bash ../configure \
  --target-list=x86_64-softmmu \
  --prefix="$REPO/build/qemu-install" \
  --python=/usr/bin/python3 \
  --disable-docs --disable-werror --disable-plugins --disable-xen \
  --disable-gtk --disable-sdl --disable-spice \
  --disable-install-blobs --disable-download \
  --enable-kvm --enable-slirp --enable-tpm --enable-vnc

# 3) build
ninja -C "$SRC/build" -j "$(nproc)" qemu-system-x86_64

echo "== built: $SRC/build/qemu-system-x86_64"
sha256sum "$SRC/build/qemu-system-x86_64" || true
"$SRC/build/qemu-system-x86_64" --version || true
