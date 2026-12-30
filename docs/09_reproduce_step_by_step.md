# 09 · 端到端复现步骤（从裸机到验收）

> 以下以参考机（Ubuntu 26.04.1 / 7.0.0-48-generic / Xeon E5-2673 v4 / GTX 1660）为例；
> 你的硬件不同（尤其是 GPU 的 BDF/IOMMU group 与 CPU 型号）时，请同步修改
> `run.sh` 中的 PCI 地址、IOMMU group、`baseline/disk.stat` 与 `disk.stat` 对应路径。

## Step 0 — 准备主机

```bash
# Ubuntu 26.04.1 + 7.0.0-48-generic；安装构建/虚拟化依赖
sudo apt-get install -y build-essential gcc-15 zstd ninja-build meson python3 \
  ovmf swtpm qemu-utils linux-headers-$(uname -r) \
  libglib2.0-dev libpixman-1-dev flex bison libslirp-dev libgnutls28-dev \
  libtasn1-6-dev libjpeg-dev libpng-dev libseccomp-dev
# 可选：宿主机 NVIDIA 驱动（若 GPU 不用直通时要用显示）
sudo apt-get install -y nvidia-driver-620-open
# 内核源码（7.0.0）
sudo apt-get source linux   # 或使用 /usr/src/linux-source-7.0.0/linux-source-7.0.0.tar.bz2
```

## Step 1 — GPU 绑 vfio-pci

```bash
sudo bash scripts/bind_vfio.sh 10de:2184,10de:1aeb,10de:1aec,10de:1aed
sudo reboot
# 重启后确认
ls -1 /sys/kernel/iommu_groups/46/devices/ | wc -l    # 4
ls -l /dev/vfio/46 /dev/kvm
cat /sys/module/vfio/parameters/enable_unsafe_noiommu_mode   # N
```

## Step 2 — 编译并安装 KVM 补丁模块

```bash
# 解包内核源码到 ~/kbuild/linux-7.0.0 （见 docs/07）
KSRC=~/kbuild/linux-7.0.0 bash scripts/build_kvm_modules.sh
# 记录得到的两个 ko（路径可由脚本输出）
KVM_KO=~/kbuild/linux-7.0.0/arch/x86/kvm/kvm.ko \
KVM_INTEL_KO=~/kbuild/linux-7.0.0/arch/x86/kvm/kvm-intel.ko \
sudo bash scripts/install_kvm_modules.sh
# 自检
cat /sys/module/kvm_intel/parameters/nested   # Y
```

## Step 3 — 编译私有 QEMU 10.2.1

```bash
# 取得 qemu_10.2.1+ds.orig.tar.xz 并解包到 ~/qemu-10.2.1
QEMU_SRC=~/qemu-10.2.1 APPLY_DEBIAN_DS_PATCHES=1 bash scripts/build_qemu_10.2.1.sh
# 得到 ~/qemu-10.2.1/build/qemu-system-x86_64
sha256sum ~/qemu-10.2.1/build/qemu-system-x86_64   # 参考 1007a416…；若不同则同步到 run.sh
```

## Step 4 — 准备 Windows 11 客机盘

1. 按 `docs/06_windows_guest.md` 用 OVMF + `guest/answer/autounattend.xml` 安装 Windows 11（UEFI，virtio/ide 盘）。
2. 装 NVIDIA 621.47 驱动与 CUDA；确认 `nvidia-smi` 与 CUDA 校验；
3. 放置五工具/CPU-Z/Coreinfo 到 `C:\Users\rayai\hv\`；
4. 确认 WinRM 监听 5985（QEMU 已 hostfwd 到 127.0.0.1:45987），VNC 可直接查看；
5. 基础盘放 `/home/win11-vm/win11.qcow2`（或改 `run.sh` 里的 `B=` 路径）。

## Step 5 — 组装 workcopy

```bash
mkdir -p /root/vfio541-work-1815 && cd /root/vfio541-work-1815
# 从仓库复制
cp -a <repo>/assets/smbios/smbios_blobs .
cp -a <repo>/assets/smbios/smbios_type7 .
# 磁盘：从基础盘做 overlay/拷贝（或直接放 system.qcow2）
qemu-img create -f qcow2 -b /home/win11-vm/win11.qcow2 -F qcow2 system.qcow2 64G   # 示例
cp /home/win11-vm/OVMF_VARS_4M.ms.fd vars.fd
mkdir -p tpm && # 首次启动 swtpm 会生成 tpm2-00.permall；或从已有客机迁移 tpm/ 目录
# 锁文件目录（run.sh 里 L=...）
mkdir -p /var/lib/rayai/data/tasks/10/i585-ab && touch /var/lib/rayai/data/tasks/10/i585-ab/{window.lock,measure.lock}
# run.sh：从 configs/ 复制并按 configs/README.md 替换路径
cp <repo>/configs/run_a_westmere_type7.sh run.sh
# 生成 baseline/disk.stat 与 baseline/original.sha256（见 configs/README.md）
```

`configs/README.md` 列出了 `run.sh` 中需要替换的路径/变量：`W`、`B`（基础盘目录）、`L`（锁目录）、
`QEMU_BIN`（你编译的私有 QEMU 路径）、`QEMU_BIN_SHA256`、`baseline/original.sha256`、`baseline/disk.stat`。

## Step 6 — A 档（去虚拟化）运行与验收

```bash
# 启动（需 90 分钟窗口由看门狗或人工确保无并发）
cd /root/vfio541-work-1815 && echo "VFIO541_WORK_WINDOW_OPEN=owner" > GUARD_WINDOW_OPEN
bash run.sh  &   # 或使用 eval/w1_a/chain/window20_full_run.sh 全套编排

# 等客机 WinRM 就绪后（127.0.0.1:45987）：
# 1) 客机内清理（枚举键 + bcdedit off）
# 2) 采集五工具 + CPU-Z/Coreinfo（eval/w1_a/collect/…）
# 3) 评估
python3 <repo>/eval/w1_a/evaluator_combo_cb4_identity.py \
  --ev <window>/evidence --write --json-out <window>/evidence/eval_result.json \
  --tier XSAVE_EXPOSED --expected-sig 000206c2
# 期望：EVAL_OVERALL=PASS / EVAL_COUNTS PASS=103 WARN=0 FAIL=0 TBD=0
```

（参考：`window23` 的结果文件 `evidence/eval_result.json` 中 `"overall": "PASS"`。）

## Step 7 — B 档（嵌套虚拟化）运行与验收

```bash
# 使用 B 档 run.sh
cd /root/vfio541-work-1815 && cp <repo>/configs/run_b_nested.sh run.sh   # 同样做路径替换
cat /sys/module/kvm_intel/parameters/nested   # 必须 Y
bash run.sh &
# 客机内：DISM 启用 WSL/VirtualMachinePlatform/Hyper-V；bcdedit hypervisorlaunchtype auto；重启
# 然后按 docs/05 完成 WSL2 import + Hyper-V Alpine 嵌套 VM
# 评估：eval/w3/accept_stateB_w3_541n.draft.py + w3_b_gates.py + w3_b_judge.py
# 期望：final_judge CORE_STATUS=PASS，PASS=75 FAIL=0 WARN=0 TBD=0 RECORD=13
```

## Step 8 — 清理/回滚

```bash
# 停止 VM：qmp system_powerdown 或 kill qemu 后清理 qmp.sock/swtpm.sock/qemu.pid
# 回滚 KVM 模块：/root/vfio541/kvm-mod-backup-<ts>/rollback.sh
# 回滚 QEMU：run.sh 的 QEMU_BIN 指回系统 /usr/bin/qemu-system-x86_64（不需要时）
# 回滚 vfio：删除 /etc/modprobe.d/vfio-win11-gpu.conf + /etc/modules-load.d/vfio-win11.conf，update-initramfs -u，重启
```

## 常见问题

- **`nvidia-smi` 在宿主机报错**：GPU 绑给 vfio-pci 后的正常现象（见 docs/02）。
- **窗口中途客机重启**：检查是否有 Windows 自动更新重启；窗口工具会把 `BOOTUTC` 变化视作样本作废（见 `eval/w3/w3_b_window_exec.sh`）。
- **overlay 重建后 Enum 注册表键/BCD 回退**：需要在每次开窗后重跑清理（`guest/cleanup/run_enum_cleanup.sh`）与 `bcdedit /set hypervisorlaunchtype …`。
- **QEMU 二进制 sha 与参考不一致**：不同 gcc/meson 版本会产生不同二进制；在 `run.sh` 里更新 `QEMU_BIN_SHA256` 并登记到 `baseline/original.sha256`。
