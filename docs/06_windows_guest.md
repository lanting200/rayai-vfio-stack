# 06 · Windows 11 客机与驱动

## 1. 客机镜像

- Windows 11（x64），UEFI 启动（OVMF 4M，SMM 开启），`vars.fd` 为 NVRAM。
- 系统盘：`system.qcow2`（参考机 10.2 GB，基础镜像 `/home/win11-vm/win11.qcow2` 80.7 GB）。
  `baseline/disk.stat` 记录基础盘 `dev:inode:size:mtime:ctime`，`run.sh` 启动前校验其未变。
- 无人值守应答：`guest/answer/autounattend.xml`
  - 计算机名 `DESKTOP-7K2M4Q`，本地管理员 `rayai` / 口令 `Rayai2026`（**实验默认口令，请改**）
  - 自动登录 10 次；OOBE 跳过联网。

## 2. 客机工具与驱动放置

| 内容 | 参考路径 | 说明 |
|---|---|---|
| NVIDIA 驱动 621.47 | ISO/安装包 `nvdrv-621.47.iso`（621.47-desktop-win10-win11-64bit-international-dch-whql.exe） | 装完 `nvidia-smi` 显示 621.47 / 6144 MiB |
| CUDA 检测 | `guest/` 侧脚本或 `cuda.ps1`（参考机 workcopy） | 输出 `CUDA_OK checked=8388608 mismatches=0` |
| 五工具 | `C:\Users\rayai\hv\` | 文件名见 `eval/w1_a/collect/tools/*.ps1`：`pafish64.exe`、`hvdetect64.exe`、`al-khaser_x64.exe`、`nohv33.exe`、`vmpcheck_p1.exe` |
| CPU-Z / Coreinfo | `C:\Users\rayai\hv\cpuz_x64.exe`、`Coreinfo64.exe` | 供 CPU 身份与 VMX 检查 |
| WSL 离线包 | `wsl.3.0.5.0.x64.msi`（367,788,032 B, sha256 `2313efc5…`） | B 档 |
| Ubuntu noble rootfs | `ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz`（356,739,129 B, sha256 `8251e27f…`） | B 档 |
| Alpine 串口 ISO | `alpine-virt-3.25.1-x86_64-serial.iso`（71,630,848 B, sha256 `44de5526…`） | B 档 Hyper-V 嵌套 VM |

以上三个 B 档大文件 + NVIDIA ISO 因体积原因未入 git；`guest/materials/MATERIALS_MANIFEST.json`
与 `SHA256SUMS` 记录了原始 sha256/大小，可自行下载后核对。

## 3. 客机内的访问与自动化

- VNC：宿主 `127.0.0.1:5901`（qemu `-vnc 127.0.0.1:1`，无密码）→ `ssh -L 127.0.0.1:5901:127.0.0.1:5901` 后用 VNC 客户端连。
- WinRM：客机 5985 → 宿主 `127.0.0.1:45987`（slirp hostfwd）。
- RDP：客机 3389 → 宿主 `127.0.0.1:33389`。
- 宿主用 WinRM（Ruby `WinRM::Connection` 或 `pywinrm`，用户 rayai）执行 `eval/w1_a/collect/*.sh` / `guest/*.ps1`。

## 4. 客机内的清理与设置（每次 overlay 重建后）

| 操作 | 脚本 | 说明 |
|---|---|---|
| 删枚举残留 | `guest/cleanup/enum_cleanup_guest.ps1`、`run_enum_cleanup.sh` | `Enum\SCSI\Disk&Ven_QEMU&Prod_HARDDISK` 与 `Enum\PCI\VEN_1B36…` 注册表键（KEY 下有 `Properties` 子键 ACL 只允许 SYSTEM，须用 SYSTEM 计划任务 `reg delete /f`）。脚本先 `reg export` 备份再删，幂等（`CLEANUP_VERDICT=ALREADY_CLEAN`） |
| 关 Hyper-V 启动 | `bcdedit /set hypervisorlaunchtype off` | A 档：让 CPUID hypervisor 位=0、systeminfo 显示非 hypervisor |
| 开 Hyper-V 启动 | `bcdedit /set hypervisorlaunchtype auto` | B 档：配合 DISM 启用 Hyper-V/WSL 功能后需重启一次 |
| 工具/材料投递 | `guest/materials/00_host_serve_materials.sh` → `01_guest_fetch_materials.ps1` | 宿主机 HTTP 服务 18080，客机通过 `hostfwd`（或 QMP `hostfwd_add net0 tcp:127.0.0.1:18080-:18080`）拉取 |
| WSL 离线安装 | `guest/materials/02_guest_install_wsl_offline.ps1` | B 档 |
| VMX 工具验证 | `guest/materials/03_guest_verify_vmx_tools.ps1` | B 档 |
| Hyper-V 嵌套验证 | `guest/materials/04_guest_verify_hyperv_nested.ps1` | B 档 |

## 5. 备注

- 每次 overlay 重建会把客机注册表改动回退（A 档的 Enum 清理、bcdedit 设置需重做）；建议把
  清理写成“开窗后幂等前置步骤”（参考 `eval/w1_a/chain/` 与 `eval/w3/w3_b_window_exec.sh` 的做法）。
- 客机镜像内的 Windows 更新可能自动重启，打断静窗测量。参考 1409 的 `w3_b_window_exec.sh`
  中对重启的探测逻辑（`BOOTUTC` 变化即丢弃样本）。
