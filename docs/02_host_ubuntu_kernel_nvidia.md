# 02 · 宿主机：Ubuntu 26.04.1 / 内核 / NVIDIA 驱动

## 1. 操作系统与内核

参考机运行 **Ubuntu 26.04.1 LTS (Resolute Raccoon)**，内核 **7.0.0-48-generic**：

```
$ cat /etc/os-release | head -3
PRETTY_NAME="Ubuntu 26.04.1 LTS"
VERSION_ID="26.04"
VERSION_CODENAME=resolute
$ uname -r
7.0.0-48-generic
```

安装构建依赖（KVM 模块 + QEMU）：

```bash
sudo apt-get update
sudo apt-get install -y build-essential gcc-15 zstd ninja-build meson python3 \
  libglib2.0-dev libpixman-1-dev flex bison libslirp-dev libtasn1-6-dev \
  libgnutls28-dev libjpeg-dev libpng-dev libseccomp-dev \
  ovmf swtpm qemu-utils
```

> 需要与内核完全匹配的源码：`apt-get source linux`（或从 `/usr/src/linux-source-7.0.0` 获得
> `linux-source-7.0.0.tar.bz2`，196 MB）。另装 `linux-headers-7.0.0-48-generic`。

## 2. NVIDIA 驱动

参考机安装 Ubuntu 包（对 GPU 直通非必须，但保留回退与工具链）：

```
nvidia-driver-620-open            620.73.04-0ubuntu0.26.04.1
nvidia-dkms-620-open             620.73.04-0ubuntu0.26.04.1
nvidia-compute-utils-620         620.73.04-0ubuntu0.26.04.1
（/usr/src/nvidia-620.73.04）
```

由于 GTX 1660 开机即绑定 `vfio-pci`，宿主机 `nvidia-smi` 显示“couldn't communicate with the
NVIDIA driver”属**预期状态**（GPU 直通给客机）。如未来要把卡还给宿主机：`rmmod vfio-pci` 并
撤销 `vfio-win11-gpu.conf` 后重启。

客机内的驱动为 NVIDIA **621.47**（DCH WHQL 安装包/ISO），见 `docs/06_windows_guest.md`。

## 3. IOMMU 与 vfio 绑定

参考机 IOMMU group 46 含 4 个 PCI 功能（整组直通）：

| BDF | class | vendor:device | 说明 |
|---|---|---|---|
| `0000:03:00.0` | VGA controller | `10de:2184` | GTX 1660 |
| `0000:03:00.1` | Audio device | `10de:1aeb` | HDMI Audio |
| `0000:03:00.2` | USB controller | `10de:1aec` | USB 3.1 |
| `0000:03:00.3` | Serial bus (UCSI) | `10de:1aed` | USB Type-C UCSI |

绑定的两份配置文件（脚本 `scripts/bind_vfio.sh` 会生成）：

`/etc/modprobe.d/vfio-win11-gpu.conf`
```
options vfio-pci ids=10de:2184,10de:1aeb,10de:1aec,10de:1aed
softdep nvidia pre: vfio-pci
softdep nvidia_modeset pre: vfio-pci
softdep nvidia_drm pre: vfio-pci
softdep nouveau pre: vfio-pci
```

`/etc/modules-load.d/vfio-win11.conf`
```
vfio-pci
```

然后 `update-initramfs -u -k all` 重启，检查：

```bash
for d in /sys/bus/pci/devices/0000:03:00.*; do
  echo "$(basename $d) $(cat $d/vendor):$(cat $d/device) driver=$(basename $(readlink -f $d/driver)) group=$(basename $(readlink -f $d/iommu_group))"
done
ls -1 /sys/kernel/iommu_groups/46/devices/ | wc -l   # 期望 4
ls -l /dev/vfio/46 /dev/kvm
cat /sys/module/vfio/parameters/enable_unsafe_noiommu_mode   # 期望 N
```

如果 `iommu_groups` 为空，在 `/etc/default/grub` 的内核命令行加入 `intel_iommu=on iommu=pt`
并 `update-grub` 重启（参考机内核对这台机器无需显式参数）。

## 4. 其它系统设置（参考值）

- `/etc/modprobe.d/99-kvm-nohv-locky.conf`：`options kvm_intel nohv_locky_B=3000 nohv_locky_SLOPE=200 nohv_locky_MIN=2300 nohv_locky_FLOOR=5000`（见 `docs/04_devirtualization.md`）。
- `/etc/modprobe.d/99-no-nouveau.conf`：`blacklist nouveau`。
- 内核启动参数参考：`BOOT_IMAGE=/boot/vmlinuz-7.0.0-48-generic root=UUID=… ro quiet splash …`。
