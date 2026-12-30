# configs 说明

| 文件 | 说明 |
|---|---|
| `run_a_westmere_type7.sh` | A 档（去虚拟化，1408）run.sh 原样，sha256 `0ccc68fe894de6fec00958a1ee32cc469f496c72ae49bbc689a129fbdcd7f32b`，153 行 |
| `run_b_nested.sh` | B 档（嵌套虚拟化，1409）run.sh 原样，sha256 `e8eb5cf5bf7f673c2fc6b9baad89ed107c87db5a27a59b7a9e8ff5e641c88ca4`，168 行（B 档 frozen leave-installed 版本） |
| `run_aplus_westmere_vmx.sh` | A+ 档（去虚拟化 + VT 可见）：A 档基础上 `-vmx`→`+vmx`，且 `restrict=on`→`ipv6=off`（修外网），sha256 `b954ca1dd29fc735644d79a0ec0a6b8f1fd7e71bd2e0f8414f9ca852c9b72dea`（详见 docs/10） |
| `run_aplus_westmere_vmx_36c54g.sh` | A+ 档 + 资源重分配：`-smp 36,sockets=1,cores=18,threads=2 -m 54G`（给 VM ~90% CPU 线程 / ~88% 内存，主机留 4 线程 + ~7.6 GiB），sha256 `62a7c46fcb585dba2db9a7b05fe79deea0c83e69b03bdde6344a693565d9961d`（已去 -vnc） |
| `modprobe.d/99-kvm-nohv-locky.conf` | `options kvm_intel nohv_locky_B=3000 nohv_locky_SLOPE=200 nohv_locky_MIN=2300 nohv_locky_FLOOR=5000` |
| `kernel-7.0.0-48.config` | 构建 KVM 模块用的内核 .config（参考机 `/boot/config-7.0.0-48-generic` 等价） |

## 复现时需要在 run.sh 里替换/确认的路径

`run.sh` 是参考机原样，包含以下参考机具体路径（按你的环境替换）：

| 变量/行 | 参考值 | 说明 |
|---|---|---|
| `W=$PWD` | 运行目录 | 工作副本目录（前面 `cd $(dirname $0)`） |
| `B=/home/win11-vm` | 基础盘目录 | 校验 `$B/win11.qcow2` 的 disk.stat、`fuser` 检查 |
| `L=/var/lib/rayai/data/tasks/10/i585-ab` | 锁目录 | 需要 `window.lock` / `measure.lock` 两个文件存在且可写；`exec 8<… 9<…` + `flock` |
| `[[ $PWD != /root/vfio541-native ]]` | 原目录保护 | 可删或改成你的目录名 |
| `QEMU_BIN="${QEMU_BIN:-/var/lib/rayai/data/tasks/10/i1814/private/qemu-system-x86_64}"` | 私有 QEMU 路径 | 改成你编译的 `qemu-system-x86_64` 绝对路径，或导出环境变量 |
| `QEMU_BIN_SHA256="${QEMU_BIN_SHA256:-1007a416…}"` | 私有 QEMU sha | 改成你的二进制 sha256（`sha256sum`） |
| `baseline/disk.stat` | `stat -c '%d:%i:%s:%Y:%Z' $B/win11.qcow2` | 启动前校验基础盘未变 |
| `baseline/original.sha256` | 关键文件 sha 清单 | 含 run.sh、QEMU_BIN、kvm.ko.zst、kvm-intel.ko.zst、smbios blobs 等；用 `sha256sum` 生成后确保 `sha256sum -c` 通过。**注意**：eval/chain 的窗口链会校验其中 L9/L10 行（kvm/kvm-intel 的 zst sha）与实际模块一致 |
| `vfio-pci host=0000:03:00.x` / `iommu_groups/46` / `device == 0x2184` | 参考机 GPU 拓扑 | 你的 GPU 的不同则改 BDF、group 号、device id |
| `smbios_blobs` / `smbios_type7` | 位于 `$W/` 下 | 从 `assets/smbios/` 复制 |
| `window_guard.py` | 在 `$W/` 下 | 见 `scripts/window_guard.py`；标记内容必须等于 `VFIO541_WORK_WINDOW_OPEN=owner` |

最小替换示例（在最终 workcopy 目录里执行）：

```bash
sed -i 's#/var/lib/rayai/data/tasks/10/i585-ab#/root/vfio541-locks#' run.sh
sed -i "s#QEMU_BIN:-\S*#QEMU_BIN:-/root/qemu-10.2.1/build/qemu-system-x86_64#" run.sh
sed -i 's#QEMU_BIN_SHA256:-\S*#QEMU_BIN_SHA256:-<你的sha>#' run.sh
sed -i 's#B=/home/win11-vm#B=/root/win11-vm#' run.sh
```

> 注：`run.sh` 里包含 `baseline/original.sha256` 的整体校验；每次替换/重建 run.sh 后请重生成该清单，
> 否则 `sha256sum -c` 会失败。
