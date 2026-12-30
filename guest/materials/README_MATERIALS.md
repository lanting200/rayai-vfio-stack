# i540-materials — 目标 540 B 档 WSL2 验收离线物料包（已预取并本地校验）

> 意图 id: 573（parent fact 572）
> 产出时间: 2026-12-26（宿主 UTC 03:33–03:45）
> 边界: **只读宿主侧**。本目录只有下载/校验/文档/脚本草稿；**未写 guest、未改任何 QEMU/宿主配置、未执行任何投递或安装脚本**。
> 用途: 供 B 档（Win11 26H2 启用 Hyper-V/WSL2）在维护窗口内**不依赖外网**复现 WSL2 验收（`wsl --version` / 发行版导入 / 发行版内执行命令 / Coreinfo+CPU-Z VMX 取证）。

---

## 1. 物料清单（逐一下载、落盘、本地校验；确切 URL + 大小 + SHA256）

全部文件位于本目录，`SHA256SUMS` 与 `verify_local_materials.sh` 可一键复核（`ALL_5_MATERIALS_VERIFIED`）。

| 文件 | 用途 | 确切 URL | 字节数 | SHA256 | 独立交叉校验 |
|---|---|---:|---|---|---|
| `wsl.3.0.5.0.x64.msi` | **推荐主路线**：新版 WSL 3.0.5 完整安装包（离线；内嵌 MSIX + WSL2 kernel，不依赖 Store/网络） | `https://github.com/microsoft/WSL/releases/download/3.0.5/wsl.3.0.5.0.x64.msi` | 367,788,032 | `2313efc5873e3f8552f42e77f950fabd913c0289078fa89d2100f3421a525eaa` | GitHub Release API（tag `3.0.5`, 2026-11-03）asset `digest` 完全一致 |
| `ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz` | Ubuntu 24.04 LTS (Noble) WSL 发行版 rootfs（`wsl --import` / `--install --from-file` 输入） | `https://cloud-images.ubuntu.com/wsl/releases/noble/current/ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz` | 356,739,129 | `8251e27ffff381a4af5f41dcb94d867de3e0d9774a9241908ab34555d99315ea` | `cloud-images.ubuntu.com/.../noble/current/SHA256SUMS` 一致；gzip tar、49,038 个条目；`usr/lib/os-release` = Ubuntu 24.04 LTS |
| `cpu-z_2.12-en.zip` | CPU-Z 2.12 免安装版（zip 内 `cpuz_x64.exe` 4,987,608B / `cpuz_x32.exe` / `cpuz.ini` / `cpuz_readme.txt`） | `https://download.cpuid.com/cpu-z/cpu-z_2.12-en.zip` | 3,683,525 | `d90f51777a346b70e128e2d7e2e749589df312b0f13f1ca6da98e0209106b9dc` | 官方 HTTPS（Content-Length 一致、ETag `3834c5-...`）；`unzip -tq` OK |
| `Coreinfo.zip` | Sysinternals Coreinfo（含 `Coreinfo64.exe` 517,408B 等 6 个 exe + `Eula.txt`） | `https://download.sysinternals.com/files/Coreinfo.zip` | 3,182,276 | `da7d48956d66cfc2ac3766c30e7f46209cdc5824eb25b1bbd4cb10f124b2d7a4` | Azure 响应头 `Content-MD5: fUMbJQPLHFxRYIxXIU1bLw==` = md5 `7d431b2503cb1c5c51608c57214d5b2f` 一致；`unzip -tq` OK |
| `wsl_update_x64.msi` | **兜底/旧式**：inbox WSL 的 WSL2 内核更新 MSI 5.10.16（复制自 i551，原样校验） | `https://wslstorestorage.blob.core.windows.net/wslblob/wsl_update_x64.msi`（`https://aka.ms/wsl2kernel` → learn.microsoft.com 的 step-4 下载链接） | 17,104,896 | `4d09c776c8d45f70a202281d18e19be1118f53159b0c217a5274a31ce18525fe` | Azure 响应头 `Content-MD5: ZV6RfxGC1lrkKnDq2u2LiA==` = md5 `655e917f1182d65ae42a70eadaed8b88` 一致；与 fact 572 一致 |

说明：
- 4 个新下载文件与 `wsl_update_x64.msi` 均已落在本目录，`SHA256SUMS` 只覆盖这 5 个物料文件。
- `wsl_update_x64.msi` 的原始副本仍在 `../i551/wsl_update_x64.msi`（字节一致）。
- 两个 MSI 均含 MSI 数字签名流（`DigitalSignature`、`MsiDigitalSignatureEx`），见 `evidence/msi305_streams.txt` / `evidence/msi_legacy_streams.txt`（未做 osslsigncode 链验证）。
- 所有下载在宿主完成（宿主可直连官方源）；**未把任何文件送进 guest**。

---

## 2. 在 Win11 26H2 上的离线安装方式核对

前置（fact 572，guest 实测）：Win11 Pro **10.0.26300 / 26H2 (UBR 10251)**；4 个可选功能（Microsoft-Hyper-V-All / HypervisorPlatform / VirtualMachinePlatform / Microsoft-Windows-Subsystem-Linux）当前均为 **Disabled（payload 存在，不是 DisabledWithPayloadRemoved）**；`bcdedit` 无 `hypervisorlaunchtype` 项（NOT_SET=默认 Auto）；inbox `wsl.exe` 存在但报「WSL 未安装」；guest C: 剩 71.22GB。

### 2.1 可选功能（离线启用，无需外网）
- WSL2 必需：**`VirtualMachinePlatform`**。
  - 源码依据（WSL 3.0.5，`src/windows/common/WslInstall.cpp` `CheckForMissingOptionalComponents`）：Win11 上 lifted WSL **不要求** `Microsoft-Windows-Subsystem-Linux`（该组件只在 Win10 或 `--enable-wsl1` 时才要求）；必须项是 `VirtualMachinePlatform`。
  - Win11 22H2+（26300 属 Nickel 及以上）还要求系统存在 **`vfpext`** 服务才判定 VirtualMachinePlatform 已装（`src/windows/common/wslutil.cpp` `IsVirtualMachinePlatformInstalled`：HNS + vmcompute + vfpext）。
- B 档「Hyper-V 可创建并启动嵌套 VM」另需：**`Microsoft-Hyper-V-All`**（含 Hyper-V 平台 + 管理工具/PowerShell 模块）。`HypervisorPlatform`（Windows Hypervisor Platform）是给第三方 hypervisor 用的，WSL2 不要求，按需。
- 命令（`DISM /Online /Enable-Feature /FeatureName:<name> /All /NoRestart`；返回 0 或 3010=需要重新引导），随后**必须重新引导 guest 一次**（启 Windows hypervisor；`hypervisorlaunchtype` 默认 Auto，可显式 `bcdedit /set hypervisorlaunchtype Auto`；回 A 档时 `bcdedit /set hypervisorlaunchtype Off`）。
- 重新引导后检查：`Get-Service WSLService, vfpext, HNS, vmcompute`。

### 2.2 `wsl.3.0.5.0.x64.msi` 静默安装（离线，无 Store 依赖）
- 静默命令（管理员；`/norestart` 不触发重新引导）：
  ```
  msiexec.exe /i C:\i540\materials\wsl.3.0.5.0.x64.msi /qn /norestart /l*v C:\i540\logs\wsl305_msi.log
  ```
- MSI 表实测（msitools `msiinfo`，见 `evidence/msi305_*.txt`）：
  - `ProductName=Windows Subsystem for Linux`，`ProductVersion=3.0.5.0`，`ProductCode={8ACC61B3-7BB9-4E69-9382-B0F4AA8F2677}`，`UpgradeCode={6D5B792B-1EDC-4DE9-8EAD-201B820F8E82}`，`ALLUSERS=1`，`ARPSYSTEMCOMPONENT=yes`（不出现在「已安装应用」列表），`REINSTALLMODE=AMUS`。
  - 唯一前置校验 `ValidateInstall`（自定义动作 `wslinstall.dll!WslValidateInstallation`）只检查 **Windows BuildNumber ≥ 19041 (Vibranium)**；guest 26300 满足。**没有 LaunchCondition 表**，不要求先启用可选功能才能装 MSI。
  - 安装动作：`InstallMsix`（排程 4306）从 MSI 内的 `Binary.msixpackage` 流（4,720,701B 的 zip/MSIX）用 `PackageManager.StagePackageByUriAsync` + `ProvisionPackageForAllUsersAsync` 安装（**离线、不需要 Store**）；`InstallMsixAsUser` 为用户会话注册；`ServiceInstall` 创建 **`WSLService`（LocalSystem, StartType=2 自动）**；`Environment` 把 `[INSTALLDIR]` 追加到 PATH。
  - 可覆盖属性（排障用，非必需）：`SKIPVALIDATION=1`（跳过 build 校验）、`SKIPMSIX=1`（跳过 MSIX 安装）、`SKIPLSP=1`（跳过 LSP 注册）。
  - 安装文件落 `C:\Program Files\WSL\`：`wsl.exe` 5,401,928B (3.0.5.0)、`wslservice.exe` 7,578,952B、`tools\kernel` **15,795,200B**（WSL2 内核，MSI 自带，**因此不再需要 wsl_update_x64.msi**）、`tools\init` 3,491,856B、`tools\initrd.img` 3,492,096B、`tools\bsdtar` 1,233,912B（bsdtar 3.7.7 / libarchive 3.7.7）、`system.vhd` 758,039,040B、`artifacts.vhd` 102,121,984B 等。
- 静默卸载：`msiexec.exe /x {8ACC61B3-7BB9-4E69-9382-B0F4AA8F2677} /qn /norestart`。
- 期望退出码：0（成功）/ 3010（需重新引导成功）/ 1641（已重新引导成功）。

### 2.3 rootfs 格式与 `wsl --import` 是否需要转换 → **是 tar.gz，直接可用，无需转换**
- 实测：`file` = "gzip compressed data, from Unix, original size 1136885760"；`tar tzf` / 解包 = 49,038 条目，`etc/os-release` 是符号链接到 `usr/lib/os-release`（`PRETTY_NAME="Ubuntu 24.04 LTS"`, `VERSION_ID="24.04"`, `VERSION_CODENAME=noble`）；根下有 `bin, usr, etc, var, ...` 与 `usr/lib/systemd/systemd`、`etc/wsl.conf`、`wsl-pro.service` 等 —— 是**完整 rootfs 的 GNU tar（gzip 压缩）**，**不是 raw ext4 / 不是 VHD**。
- 源码依据（WSL 3.0.5）：
  - `wsl --import`（`LxssUserSession.cpp`）：WSL2 路径把文件句柄经 hvsocket 送进轻量 utility VM，由 `src/linux/init/main.cpp` `ImportFromSocket` 调用自带 `bsdtar -C /rootfs -x -p --xattrs --numeric-owner -f -`（libarchive 自动识别 gzip/xz 压缩）；WSL1 路径同样用 `tools/bsdtar -C ... -x -p --xattrs --no-acls -f -`。**bsdtar 自动解 gzip，无需先解压成 .tar**；`--vhd` 才要求 `.vhd/.vhdx`；`--import-in-place` 才要求 ext4 的 vhdx。
  - 宿主侧用 MSI 内同款 `tools/bsdtar`（bsdtar 3.7.7 / libarchive 3.7.7 zlib 1.3.1）直接读该 rootfs.tar.gz：`-tf` rc=0、49,038 条目（见 `evidence/offline_method_excerpts.txt`）。
  - `wsl --install --from-file <Path>`（`WslClient.cpp` `Install()`）与 `--import` 走同一注册/展开路径（`SvcComm::RegisterDistribution`），支持 `--name / --location / --version / --no-launch`；`--from-file` 路径**不调用** `InstallPrerequisites`，所以**必须先完成可选功能启用 + 重新引导**再导入。
  - 建议显式 `--version 2`（`LXSS_WSL_VERSION_DEFAULT=0` 表示默认版本，避免歧义）。
  - 命令（二选一）：
    ```
    & "$env:ProgramFiles\WSL\wsl.exe" --install --from-file C:\i540\materials\ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz --name Ubuntu-24.04 --location C:\WSL\Ubuntu-24.04 --version 2 --no-launch
    # 或
    & "$env:ProgramFiles\WSL\wsl.exe" --import Ubuntu-24.04 C:\WSL\Ubuntu-24.04 C:\i540\materials\ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz --version 2
    ```
  - 若 `--from-file` 失败，回退 `--import`；若极老 WSL 不吃 gzip，可先 `tar -xzf` 成 `.tar`（本包已验证不需要）。

### 2.4 兜底路线：inbox WSL + `wsl_update_x64.msi`
- 仅当不用 WSL 3.0.5 MSI 时：启 `Microsoft-Windows-Subsystem-Linux` + `VirtualMachinePlatform` → 重新引导 → `msiexec /i wsl_update_x64.msi /qn /norestart` → `wsl --set-default-version 2` → `wsl --import`。
- MSI 属性（`evidence/msi_legacy_Property.txt`）：`ProductName=Windows Subsystem for Linux Update`，`ProductVersion=5.10.16`，`ProductCode={36EF257E-21D5-44F7-8451-07923A8C465E}`，`ALLUSERS=1`，另有 `ReallySuppress` 自动引导抑制属性。
- 该路线不带 WSL 3.0.5 CLI 的 `--from-file`/`--no-launch` 等特性；**不推荐用于 B 档**，仅作兜底。

### 2.5 CPU-Z 2.12 免安装运行与输出抓取
- 免安装：解压 zip 即可运行（`cpuz_x64.exe` 为 PE32+ GUI 程序）；同目录必须有 `cpuz.ini`。
- 离线注意：`cpuz.ini` 里 `CheckUpdates=1` 会做升级检查；投递脚本已改为 `CheckUpdates=0`（UTF-16LE 写入）。
- 命令行（`cpuz_readme.txt` 实测）：
  - `cpuz_x64.exe -txt=cpuz_report.txt` → **ghost 模式（无界面）** 生成寄存器转储 `.txt`，**文件生成在 exe 所在目录**。
  - `cpuz_x64.exe -html=report.html` → 同上的 HTML 报告。
  - `cpuz_x64.exe -bench` → 无界面跑 CPU-Z 基准，并保存以机器名命名的 TXT 到 exe 目录（目标 539 可用）。
  - `-core=id` 显示指定核心频率。
- 抓取字段（VMX 验收）：`Specification`（brand string）、`Instructions`（含 VT-x/AMD-V 标记）、`Core Speed`/`Bus Speed`、Mainboard/BIOS 的 DMI 信息（可与 SMBIOS 伪装交叉核对）。
- 注意：需管理员权限才能读取完整 MSR/传感器信息；`-txt` 不弹窗但程序可能需要若干秒退出（脚本用 `Start-Process -Wait`）。CPU-Z 显示的是 CPUID/CPUID-adjacent 信息，**不显示 hypervisor 位**；OS 内 Hyper-V 运行后 CPU-Z 的 VT-x 行可能不再可靠（见 2.7 顺序）。

### 2.6 Coreinfo 免安装运行与输出抓取
- 免安装：`Coreinfo.zip` 解压即用；`Coreinfo64.exe` 为控制台 PE32+。
- 用法（程序内 Usage 字符串实测）：
  - `-c` cores / `-f` features / `-l` caches / `-n` NUMA / `-s` sockets / `-g` groups / `-m` NUMA cost / **`-v` 仅输出虚拟化相关（Intel 上需管理员权限）** / `-d` CPU 距离 / `-nobanner`。
  - 默认除 `-v` 和 `-d` 外全选；**用 `-v` 单独跑一遍**才能拿虚拟化段（`-v` 只输出虚拟化项）。
  - EULA：`-accepteula`（或 `/accepteula`）。
  - 输出重定向：`Coreinfo64.exe -accepteula -nobanner -v > coreinfo_vmx.txt`。
- 抓取字段：`Supports Intel hardware-assisted virtualization`（VMX）、`Supports Intel extended page tables (SLAT)`、`Supports Intel unrestricted guest`、`Hypervisor is present`、`Logical Processor to ...`（拓扑/缓存/NUMA）、`Processor signature` / `Microcode signature`。
- **重要内建提示**（二进制字符串）：`Note: Coreinfo must be executed on a system without a hypervisor running for accurate results.`

### 2.7 验收顺序注意（交规划者）
- **VMX 取证（CPU-Z / Coreinfo -v / systeminfo「虚拟机监视器模式扩展: 是」/ Win32_Processor VMMonitorModeExtensions）必须在启用 Hyper-V/VirtualMachinePlatform 之前做**：一旦 L1 启 Windows hypervisor，L1 root partition 不再看到 VMX，且 CPUID hypervisor 位=1；systeminfo 会显示「已检测到虚拟机监控程序」。启用后再验证的是 WSL2/Hyper-V（嵌套：WSL2 utility VM 本身就是 Hyper-V 子分区；Hyper-V `New-VM/Start-VM` 为直接证据）。
- 启用 Hyper-V 与 A 档反检测（`-hypervisor/kvm=off` + nohv 补丁）不可同态（fact 556/574）：B 档取证完成后回 A 档需 `bcdedit /set hypervisorlaunchtype Off` + 关闭功能（或回滚快照）。
- guest `testsigning=Yes / nointegritychecks=Yes` 现状（fact 572）：启用 Hyper-V 后 nohv33 等依赖驱动的基线可能失效，属 B 档预期。

---

## 3. 把物料送进 guest 的通道（离线）

### 3.1 推荐：宿主 127.0.0.1 HTTP → guest 经 QEMU SLIRP `10.0.2.2` 拉取
- 现状核对（只读）：`/proc/6605/cmdline` 含 `-netdev user,id=net0,hostfwd=tcp:127.0.0.1:33389-:3389`、`-device e1000e,netdev=net0,...` → guest 使用 **QEMU user-mode (SLIRP)** 网络；guest 实测 IP 10.0.2.15 / GW 10.0.2.2 / DNS 10.0.2.3（fact 572）。
- QEMU SLIRP 把 `10.0.2.2` 映射为**宿主 loopback**：宿主 `python3 -m http.server 8123 --bind 127.0.0.1`（`00_host_serve_materials.sh`）→ guest `curl.exe http://10.0.2.2:8123/<file>` 即可。**只绑 127.0.0.1，不暴露公网**；不改 QEMU 参数、不用外网。
- 可靠性说明：本意图未在 guest 内实测该通道（要求不写 guest/不执行）；该行为是 QEMU SLIRP 标准语义，维护窗口执行 `01_guest_fetch_materials.ps1` 时会先下后校 SHA256，失败可回退 3.2。
- 传输后宿主脚本 Ctrl+C 关闭 `python3 -m http.server`，`ss -ltnp | grep 8123` 确认无残留。

### 3.2 备选
- **WinRM**：`winrm_run_draft.sh`（沿 i551 使用的 evil-winrm/127.0.0.1:5985）。注意 fact 582：5985 的 hostfwd 不在 run-win11.sh argv 中，是运行时经 QEMU monitor `hostfwd_add` 添加的，**guest 重新引导后需重加**；大文件（>100MB）不适合走 WinRM base64，仅建议用来执行小脚本。
- **QMP 附加只读 ISO/第二块盘**（需临时 `blockdev-add` + `device_add`，或维护窗口启动参数加 `-drive`）；仅作备选，不在本意图执行。

---

## 4. 脚本草稿（均**未执行**）

| 文件 | 侧 | 说明 |
|---|---|---|
| `00_host_serve_materials.sh` | 宿主 | 127.0.0.1:8123 提供本目录 HTTP；维护窗口用完即停 |
| `01_guest_fetch_materials.ps1` | guest | 经 10.0.2.2 下载 5 物料 + 逐字节 `Get-FileHash` 校验（curl.exe 优先，.NET WebClient 回退） |
| `02_guest_install_wsl_offline.ps1` | guest | `-Phase prep`：记录功能/BCD → DISM 启 VirtualMachinePlatform（可选 `-WithHyperV` → Microsoft-Hyper-V-All、`-WithWHP` → HypervisorPlatform）→ 静默装 wsl 3.0.5 MSI；操作员重新引导 guest → `-Phase post`：查功能/服务 → `wsl --version/--status` → `--install --from-file`（回退 `--import`）→ 发行版内 `uname`/`nproc`/`vmx` 探测 |
| `03_guest_verify_vmx_tools.ps1` | guest | 解压 CPU-Z / Coreinfo；CPU-Z `-txt` 抓报告（`-CpuZBench` 可选 `-bench`）；Coreinfo `-accepteula -nobanner -v` + 全量；systeminfo / Win32_Processor / BIOS / BaseBoard；输出到 `C:\i540\logs\vmx_evidence_<ts>\`（须在启用 Hyper-V 之前跑） |
| `04_guest_verify_hyperv_nested.ps1` | guest | 可选：`Get-VMHost` + 新建/启动/移除 128MB Gen2 冒烟 VM 证明 Hyper-V 可创建并启动嵌套 VM（WSL2 本身为第一证据） |
| `winrm_run_draft.sh` | 宿主 | 沿 i551 的 evil-winrm 执行包装（注明 5985 hostfwd 需重加） |
| `verify_local_materials.sh` | 宿主 | 校验本目录 5 物料的字节数+SHA256 |

建议维护窗口顺序（**B 档**，与 fact 574/590/591 衔接）：
1. 宿主 `./00_host_serve_materials.sh 8123`
2. guest：`01_guest_fetch_materials.ps1`
3. guest：`03_guest_verify_vmx_tools.ps1`（**启用 Hyper-V 之前** 取 VMX 证据）
4. guest：`02_guest_install_wsl_offline.ps1 -Phase prep -WithHyperV`
5. 操作员重新引导 guest
6. guest：`02_guest_install_wsl_offline.ps1 -Phase post`
7. guest：`04_guest_verify_hyperv_nested.ps1`（可选）
8. 宿主关闭 HTTP server

---

## 5. 容量与前置检查
- 需要 guest 侧空间：MSI 368MB + rootfs 357MB + CPU-Z/Coreinfo ~8MB + 解压工具 ~10MB + 发行版 VHDX（导入后约 1.2–2GB）= **约 2.5–3GB**；guest C: 当前空闲 **71.22GB**（fact 572）→ 充足。
- 宿主要求：磁盘 210GB 空闲；`i573` 工作目录另有提取/分析中间产物（msitools 解包、MSIX 解包 1.2GB 等，**不属于交付物**，可随时删）。

---

## 6. 证据文件（`evidence/`）
- `verify_output.txt` — 5 物料 size+sha256 校验输出（ALL_5_MATERIALS_VERIFIED）
- `offline_method_excerpts.txt` — wsl 3.0.5 / legacy MSI suminfo、关键文件表（kernel/wsl.exe/bsdtar/system.vhd 等）、**wsl.exe 3.0.5 help 片段**（`--from-file` / `--import` / `--import-in-place` 的官方帮助文字）、**MSI 内同款 bsdtar 3.7.7 直接读 rootfs.tar.gz** 的宿主测试、rootfs `os-release`、cloud-images SHA256SUMS、各 URL HTTP 头（Content-Length / Content-MD5 / Last-Modified）
- `msi305_Property.txt` `msi305_Feature.txt` `msi305_CustomAction.txt` `msi305_InstallExecuteSequence.txt` `msi305_ServiceInstall.txt` `msi305_Binary.txt` `msi305_Media.txt` `msi305_Upgrade.txt` `msi305_streams.txt`
- `msi_legacy_Property.txt` `msi_legacy_streams.txt`
- `../i573/`（工作目录，非交付）：msitools 0.106 解包、WSL 3.0.5 源码浅拷贝（`WSL-3.0.5/`，用于 `WslClient.cpp`/`WslInstall.cpp`/`LxssUserSession.cpp`/`src/linux/init/main.cpp` 的行为核对）、`tab305/` 全表导出等。

## 7. 交规划者的线索 / 未决项
- QEMU SLIRP `10.0.2.2 → 宿主 loopback` 通道**未在 guest 内实测**（遵守"不写 guest"）；维护窗口第一步用 `01_guest_fetch` 验证；若被 guest 防火墙拦（当前 guest 无第三方防火墙迹象，fact 572 无代理），可在 guest 侧 `New-NetFirewallRule` 或改走 3.2。
- `wsl --install --from-file` 在 26300 上的实际行为（是否弹出 OOBE、是否要求 `--name` 合法字符等）未实测；脚本已含 `--name Ubuntu-24.04 --location C:\WSL\Ubuntu-24.04 --version 2 --no-launch`，失败自动回退 `--import`。
- 首次 `wsl -d Ubuntu-24.04 -- ...` 以 root 运行（`--import` 无默认用户）；如需普通用户可通过 `/etc/wsl.conf` 或 `ubuntu config --default-user`（属 B 档验收可选步骤）。
- 启用 `Microsoft-Hyper-V-All` 会放出 Hyper-V 管理工具；若只想最小改动（WSL2 有 VMP 即可），B 档仍必须 `-WithHyperV` 以满足「Hyper-V 可创建并启动嵌套 VM」的验收。
- 与目标 541（GPU 直通）联动：B 档启 Hyper-V 后 NVIDIA 驱动/GPU 可用性冲突面归 589。
