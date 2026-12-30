# 07 · 编译与安装（KVM 模块 + 私有 QEMU）

## 1. 编译 KVM 模块（kvm.ko / kvm-intel.ko）

前提：已装 `linux-headers-7.0.0-48-generic`，并有与内核匹配的 **linux 7.0.0 全量源码**
（`/usr/src/linux-source-7.0.0/linux-source-7.0.0.tar.bz2`，196 MB）。

```bash
# 1) 解包到工作目录
mkdir -p ~/kbuild && cd ~/kbuild
tar xjf /usr/src/linux-source-7.0.0/linux-source-7.0.0.tar.bz2
mv linux-source-7.0.0 linux-7.0.0

# 2) 用本仓库脚本打补丁并编译
cd /path/to/rayai-vfio-stack
KSRC=~/kbuild/linux-7.0.0 bash scripts/build_kvm_modules.sh
```

脚本做的事：
1. 若 `$KSRC/.config` 不存在，复制 `/boot/config-7.0.0-48-generic`（或 `configs/kernel-7.0.0-48.config`）并 `make olddefconfig`；
2. `patch -p1 --fuzz=0 < patches/kvm/linux-7.0.0-48-nohv-dvfio.patch`（872 行，8 文件 +新增 `nohv_hpet.c`）；
3. `patch -p1 --fuzz=0 < patches/kvm/kvm70-build-adapt.diff`（单模块 out-of-tree 构建适配：`KBUILD_BUILTIN=` 与 `vmlinux-only.symvers`）；
4. `make -j$(nproc) M=arch/x86/kvm modules`。

产物：`$KSRC/arch/x86/kvm/kvm.ko` 与 `kvm-intel.ko`。参考机验证值：

```
kvm.ko        srcversion 95F9EB6F1AC8658C1FB9B0D   sha256 0acf1f5c0c74830dc838e24f8c99b9e60538b78537da4b76267bab753f4ba935
kvm-intel.ko  srcversion A8848F68381F10857E4A510
```
（srcversion 会随编译器/源码内容变化；以你构建后的值为准，并记录。）

> 说明：`patches/kvm/i2614_cand_F_x86.c.diff` 是 x86.c 回卷逻辑的候选 F 增量参考（已被
> `linux-7.0.0-48-nohv-dvfio.patch` 包含）。`scripts/kvm/patch_kvm70.py` 是最初把 3.10 nohv
> 补丁移植到 7.0 的历史工具，仅作参考；正式构建请用合并后的单个 patch。

## 2. 安装/回滚 KVM 模块

```bash
KVM_KO=~/kbuild/linux-7.0.0/arch/x86/kvm/kvm.ko \
KVM_INTEL_KO=~/kbuild/linux-7.0.0/arch/x86/kvm/kvm-intel.ko \
sudo bash scripts/install_kvm_modules.sh
```

脚本：
1. 备份现役 `/lib/modules/$(uname -r)/kernel/arch/x86/kvm/{kvm,kvm-intel}.ko.zst`、
   当前 srcversion 到 `/root/vfio541/kvm-mod-backup-<ts>/`，并生成该目录下的 `rollback.sh`；
2. `zstd` 压缩新 ko 到 `/lib/modules/7.0.0-48-generic/kernel/arch/x86/kvm/{kvm,kvm-intel}.ko.zst`，`depmod -a`；
3. 安装 `/etc/modprobe.d/99-kvm-nohv-locky.conf`（Locky 调参）；
4. 确认无 qemu/swtpm 后 `modprobe -r kvm_intel; modprobe -r kvm; modprobe kvm; modprobe kvm_intel`；
5. 打印 srcversion 与 `nohv_*` 参数自检。

回滚：`/root/vfio541/kvm-mod-backup-<ts>/rollback.sh`。

验证：
```bash
cat /sys/module/kvm/srcversion; echo; cat /sys/module/kvm_intel/srcversion; echo
for p in nohv_locky_B nohv_locky_SLOPE nohv_locky_MIN nohv_locky_FLOOR nohv_tf_dbfix nohv_rewind_adaptive; do
  echo "$p=$(cat /sys/module/kvm_intel/parameters/$p)"; done
dmesg | tail
# nested 必须为 Y（B 档需要）
cat /sys/module/kvm_intel/parameters/nested
```
参考输出：`95F9EB6F1AC8658C1FB9B0D` / `A8848F68381F10857E4A510`；`B=3000 SLOPE=200 MIN=2300 FLOOR=5000`；`tf_dbfix=1`；`rewind_adaptive=Y`。

## 3. 编译私有 QEMU 10.2.1

源：QEMU 10.2.1 源码树（参考机来自 Debian 的 `qemu_10.2.1+ds.orig.tar.xz`，sha256
`4f495c2a523f78f50cc83327cabf01e7e89c6b9a5d3d6cadd9e78de94b25c416`；`+ds` 表示剥离了
`pc-bios` 二进制，需要 `D1/D2` 两个 Debian 补丁跳过 edk2/dtb 解包）。

```bash
tar xf qemu_10.2.1+ds.orig.tar.xz
mv qemu-10.2.1 gemu-10.2.1 2>/dev/null || true
QEMU_SRC=~/qemu-10.2.1 APPLY_DEBIAN_DS_PATCHES=1 bash scripts/build_qemu_10.2.1.sh
```

补丁顺序（与 `patches/qemu/10.2.1/verify/05_build_manifest.txt` 一致）：
`D1 → D2 → P0 → P1 → P2 → P3 → P4 → P5`；可选 `APPLY_OPTIONAL_P6_P7=1` 追加 P6/P7。

configure 参数（记录值）：

```
bash ../configure --target-list=x86_64-softmmu --prefix=<repo>/build/qemu-install \
  --python=/usr/bin/python3 --disable-docs --disable-werror --disable-plugins \
  --disable-xen --disable-gtk --disable-sdl --disable-spice \
  --disable-install-blobs --disable-download \
  --enable-kvm --enable-slirp --enable-tpm --enable-vnc
ninja -C build -j $(nproc) qemu-system-x86_64
```

构建环境参考：gcc 15.2.0、meson 1.10.1、ninja 1.13.2、python 3.14.4、nproc=40。
产物 `build/qemu-system-x86_64`（85,055,640 B；sha256 `1007a416…`——若工具链不同 sha 会变，
请在 `run.sh` 里同步 `QEMU_BIN_SHA256`，或在 `baseline/original.sha256` 里登记新值）。

> **重要**：不要覆盖系统 `/usr/bin/qemu-system-x86_64`（参考机 stock 11.1.3，sha `0d87c85c…`）。
> `run.sh` 用 `QEMU_BIN` 指定私有二进制，并校验其 sha。

## 4. 安装后的检查清单（以下达全过为准）

- [ ] `ls -l /dev/vfio/46 /dev/kvm` 均存在；`/sys/kernel/iommu_groups/46/devices/` 4 个；`enable_unsafe_noiommu_mode=N`
- [ ] `/sys/module/kvm_intel/parameters/nested` = `Y`
- [ ] `kvm`/`kvm_intel` srcversion 与预期一致；`nohv_locky_*` 参数与 `configs/modprobe.d/99-kvm-nohv-locky.conf` 一致
- [ ] `QEMU_BIN --version` 显示 `QEMU emulator version 10.2.1`，sha 匹配 `run.sh` 里的 `QEMU_BIN_SHA256`
- [ ] `smbios_blobs/` 26 个文件、A 档还需要 `smbios_type7/` 4 个文件；`sha256sum -c` 全部 OK
- [ ] `/usr/share/OVMF/OVMF_CODE_4M.fd` 存在，`swtpm` 可用
- [ ] 无残留 `qemu.pid/qmp.sock/swtpm.sock`；无 qemu/swtpm 进程；端口 5901/33389/45987 空闲
