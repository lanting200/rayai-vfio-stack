# 03 · GPU 直通（vfio-pci + OVMF + Windows 11）

## 1. 工作副本目录（workcopy）

`run.sh` 假设自己运行在一个“工作副本”目录 `W` 里（默认 `W=$PWD`，参考机原路径 `/root/vfio541-work-1815`）：

```
W/
├── run.sh                 # 启动脚本（A 档 / B 档，本仓库 configs/ 下两份）
├── vars.fd                # OVMF NVRAM（从 OVMF_VARS_4M.fd 复制后由客机更新）
├── system.qcow2           # 客机系统盘（基于 /home/win11-vm/win11.qcow2 的 overlay / 拷贝）
├── tpm/tpm2-00.permall    # swtpm2 状态目录
├── smbios_blobs/          # 26 个 SMBIOS blob（assets/smbios/smbios_blobs）
├── smbios_type7/          # 4 个 type7 cache blob（A 档需要；assets/smbios/smbios_type7）
├── baseline/
│   ├── original.sha256    # 关键文件 sha256 清单（qemu bin sha、kvm ko sha 等）
│   └── disk.stat          # 基础盘 /home/win11-vm/win11.qcow2 的 dev:inode:size:mtime:ctime
├── GUARD_WINDOW_OPEN      # 窗口保护标记（window_guard.py 管理）
├── qmp.sock / swtpm.sock / qemu.pid   # 运行时；启动前必须不存在
└── logs/                  # qemu/swtpm 日志、args 快照
```

`run.sh` 开头会做一系列 fail-closed 守卫（任一不满足即拒绝启动）：
- `flock` 双锁（`window.lock`/`measure.lock`，参考机在 `/var/lib/rayai/data/tasks/10/i585-ab`）
- 检查 `qemu-system-x86`/`swtpm`/`fuser /dev/vfio/46`/`win11.qcow2` 无占用
- 检查基础盘 `disk.stat` 未变、剩余磁盘 >12 GiB、IOMMU group 46 恰好 4 设备、`/dev/vfio/46` 与 `/dev/kvm` 存在
- 检查 4 个 PCI 功能都在 vfio-pci 且 group 46、`03:00.0` device=0x2184
- `sha256sum -c baseline/original.sha256`
- 检查 `QEMU_BIN` 存在且 sha256 等于 `QEMU_BIN_SHA256`（私有 QEMU 1007a416…）

## 2. run.sh 里的 QEMU 关键参数

（摘自 `configs/run_a_westmere_type7.sh`；B 档仅 `-cpu`/SMBIOS 身份不同）

```
-name win11-vfio541
-machine pc-q35-10.2,accel=kvm,smm=on,vmport=off,x-oem-id=ALASKA,x-oem-table-id=A M I   
-cpu Westmere-v2,kvm=off,-hypervisor,model-id=Intel(R) Xeon(R) CPU           L5630  @ 2.13GHz,model=44,stepping=2,+rdtscp,...（共 42 个特性 token）,pmu=on
-smp 8,sockets=1,cores=4,threads=2 -m 8G -nodefaults
-drive if=pflash,unit=0,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd
-drive if=pflash,unit=1,format=raw,file=$W/vars.fd
-smbios …（41 条内联 + 4 条 file= type7 blob，见下节）
-drive if=none,id=hd0,file=$W/system.qcow2,format=qcow2,cache=writeback,discard=unmap
-device ide-hd,drive=hd0,bus=ide.0,bootindex=1,model=Samsung SSD 870 EVO 1TB,serial=S6PNNX0T123456A,ver=SVT02B6Q
-device VGA,bus=pcie.0,addr=0x1
-device pcie-root-port,id=gpuport,bus=pcie.0,addr=0x2,port=0x10,chassis=1,slot=1,hotplug=off,x-speed=8,x-width=16
-device vfio-pci,id=gpu,host=0000:03:00.0,bus=gpuport,addr=0x0.0,multifunction=on
-device vfio-pci,id=gpu_audio,host=0000:03:00.1,bus=gpuport,addr=0x0.1
-device vfio-pci,id=gpu_usb,host=0000:03:00.2,bus=gpuport,addr=0x0.2
-device vfio-pci,id=gpu_ucsi,host=0000:03:00.3,bus=gpuport,addr=0x0.3
-netdev user,id=net0,restrict=on,hostfwd=tcp:127.0.0.1:33389-:3389,hostfwd=tcp:127.0.0.1:45987-:5985
-device e1000e,id=eth0,netdev=net0,bus=pcie.0,addr=0x3,mac=3c:7c:3f:8a:2b:1c
-audiodev driver=none,id=silent -device ich9-intel-hda,id=hda,bus=pcie.0,addr=0x4 -device hda-duplex,bus=hda.0,audiodev=silent
-chardev socket,id=tpmchar,path=$W/swtpm.sock -tpmdev emulator,id=tpm0,chardev=tpmchar -device tpm-crb,tpmdev=tpm0
-rtc base=localtime,clock=host,driftfix=slew -vnc 127.0.0.1:1
-qmp unix:$W/qmp.sock,server=on,wait=off -pidfile $W/qemu.pid
```

要点：
- **vfio-pci 4 功能**全部挂在同一个 `pcie-root-port`（`gpuport`）下，`multifunction=on` + 0x0.0–0.3，与裸机 GTX1660 结构一致（含 HDMI 音频、USB-C）。
- **VNC 仅监听 `127.0.0.1:5901`（display :1）**，经 SSH 隧道观看；RDP 3389 与 WinRM 5985 通过 slirp `hostfwd` 转发到 `127.0.0.1:33389` / `127.0.0.1:45987`。
- **TPM** 用 swtpm2 + `tpm-crb`，`tpm/tpm2-00.permall` 必须存在（Windows 11 要求 TPM 2.0）。
- **cpu**：A 档 `kvm=off,-hypervisor`（CPU 侧隐藏 hypervisor 位）；`pmu=on` 给 nohv 的 PMU 合成使用。
- **无 vIOMMU**（`pc-q35-10.2` 默认）；这是 1408 基线口径。

## 3. SMBIOS（A 档 = 1979 candW_westmere2010 + type7）

`SMBIOS_ARGS` 共 45 条：41 条内联（type 0/1/2/3/4/17/8/9/41×32）加 4 个 type7 blob（`smbios_type7/*.bin`）：

- 2010 年代身份：`American Megatrends Inc. 0702 05/12/2011`、`ASUSTeK Computer Inc. Z8NA-D6 Rev 1.0x`、
  `Intel Xeon L5630 @ 2.13GHz`、`Samsung M393B2G70BH0-YH9 1333MHz`。
- 4 个 type7 blob 为 Westmere-EP L5630 真值缓存描述（L1D 32K 8-way / L1I 32K 4-way /
  L2 256K 8-way / L3 12M 16-way），用于让 WMI `Win32_CacheMemory`/`CIM_Memory` 正常枚举
  （QEMU 10.2.1 没有 type7 的 CLI 构造器，故用 `-smbios file=<blob>`）。
- 其余 26 个 blob（`smbios_blobs/`）由 `-smbios file=` 使用，清单见 `smbios_blobs/MANIFEST.tsv`
  与 `patches/qemu/10.2.1/verify/06_smbios_blobs_26.sha256`。

B 档（`configs/run_b_nested.sh`）保留 26 blob 的 2015 年代 i7-5775C/Z97-A 身份，无 type7。

## 4. 基线 GPU 回归校验（客机内）

五个工具跑完后，evaluator 会核对：
- `nvidia-smi`：`GTX 1660`，驱动 `621.47`，`6144 MiB`
- 四个 PCI 功能 `10de:2184/1aeb/1aec/1aed` 的 `code=0`
- CUDA 小程序：`CUDA_OK kernels=8 checked=8388608 mismatches=0`

（参考：`window23` 中 `GPU_REGRESS_VERDICT.txt` = `GPU_REGRESS=PASS checks_pass=9/0/0`。）
