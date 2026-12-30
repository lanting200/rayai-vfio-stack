#!/bin/bash
# Build patched KVM modules (kvm.ko + kvm-intel.ko) for Ubuntu 26.04 kernel 7.0.0-48-generic.
#
# Inputs:
#   KSRC  = full linux 7.0.0 source tree matching the running kernel (7.0.0-48-generic)
#           e.g. extracted /usr/src/linux-source-7.0.0/linux-source-7.0.0 + .config
#   REPO  = this repository root
#
# The patch series is against pristine Ubuntu 7.0.0 KVM sources:
#   patches/kvm/linux-7.0.0-48-nohv-dvfio.patch   (nohv anti-detection + Locky rule/params + CPUID rewind + hpet)
#   patches/kvm/kvm70-build-adapt.diff            (out-of-tree modules build for single-module targets)
#
# Result: $KSRC/arch/x86/kvm/kvm.ko + kvm-intel.ko
# Verified srcversions (this build config):
#   kvm.ko       95F9EB6F1AC8658C1FB9B0D
#   kvm-intel.ko A8848F68381F10857E4A510
set -Eeuo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/.." && pwd)
KSRC=${KSRC:?set KSRC to the linux-7.0.0 source tree}

cd "$KSRC"

# 1) kernel config: use the Ubuntu kernel config matching 7.0.0-48-generic
if [ ! -f .config ]; then
  if [ -f /boot/config-"$(uname -r)" ]; then
    cp /boot/config-"$(uname -r)" .config
  else
    cp "$REPO/configs/kernel-7.0.0-48.config" .config
  fi
  make olddefconfig
fi

# 2) apply RAYAI patches (idempotent guard: skip if already applied)
if ! grep -q "nohv" arch/x86/kvm/vmx/vmx.c 2>/dev/null; then
  patch -p1 --fuzz=0 < "$REPO/patches/kvm/linux-7.0.0-48-nohv-dvfio.patch"
fi
if ! grep -q "KBUILD_BUILTIN= *$" Makefile || ! grep -q "make-modpost\|vmlinux-only.symvers" scripts/Makefile.modpost 2>/dev/null; then
  patch -p1 --fuzz=0 < "$REPO/patches/kvm/kvm70-build-adapt.diff" || true
fi

# 3) build just the KVM modules (x86)
make -j "$(nproc)" M=arch/x86/kvm modules

ls -la arch/x86/kvm/kvm.ko arch/x86/kvm/kvm-intel.ko
modinfo arch/x86/kvm/kvm.ko | grep -E "^(filename|srcversion|version):" || true
modinfo arch/x86/kvm/kvm-intel.ko | grep -E "^(filename|srcversion|version):" || true
