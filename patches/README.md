# patches

## kvm/
- `linux-7.0.0-48-nohv-dvfio.patch` — 相对 pristine Ubuntu linux 7.0.0 源码的单一补丁（872 行 / 8 文件）：
  `arch/x86/kvm/{vmx/vmx.c,vmx/vmx.h,cpuid.c,pmu.c,x86.c,Makefile}`、`arch/x86/include/asm/kvm_host.h`，
  新增 `arch/x86/kvm/nohv_hpet.c`。`patch -p1 --dry-run` 已对 pristine 源码验证通过。
- `kvm70-build-adapt.diff` — 单模块 out-of-tree 构建适配（`Makefile` 的 `KBUILD_BUILTIN=`、`scripts/Makefile.modpost` 的 `-i vmlinux-only.symvers`）。
- `i2614_cand_F_x86.c.diff` — x86.c CPUID rewind 候选 F 的增量 diff（已包含在主补丁里，供 review）。

## qemu/10.2.1/
- `P0_spcr_ubuntu.patch`、`P1_thermalzone.diff`、`P2_waet_fadt_pnp_wsmt.diff`、
  `P3_smbios_C1_D3_merged.diff`、`P4_pci_vendor.diff`、`P5_cpu6_ecx1.diff` — 主补丁序列（6 个）。
- `D1_skip_unpack_edk2_blobs.patch`、`D2_skip_install_dtb.patch` — Debian `+ds` 剥blob源包的跳过补丁（从完整 qemu.org tar 构建时不需要）。
- `optional/P6_msr_platform_id_0x17.diff`、`optional/P7_broadwell_c_cache_info.diff` — CPU-Z 身份调优（B 档 / Broadwell 可选，最终 A 档未用）。
- `verify/` — 构建清单（configure 参数、二进制 sha、blob sha 等）与验证输出。
用 `scripts/apply_qemu_patch_series.sh` 或 `scripts/build_qemu_10.2.1.sh` 依次应用。

- 去虚拟化二期最终版 KVM 补丁见 `ul_detect/kvm/FINAL_kvm-7.0.0-48-nohv-dvfio_head.patch`（980 行，取代本目录 v1 872 行）；QEMU CPUID.1 EBX=8 补丁见 `ul_detect/qemu/nohv_cpuid1_ebx_lp8.diff`。
- 去虚拟化二期 v2 new pair 增量：`ul_detect/kvm/NEXT_REBUILD_02_combined_next_kvm_rebuild.diff`（132 行；需与 FINAL 主补丁叠加，产生 kvm `9687B612…`/kvm-intel `00EC020E…`）。
