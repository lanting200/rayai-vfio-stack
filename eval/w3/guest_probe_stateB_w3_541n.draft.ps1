# =============================================================================
# guest_probe_stateB_w3_541n.draft.ps1   (i1825 DRAFT — NOT executed)
# -----------------------------------------------------------------------------
# W3 / Phase2 B 档（嵌套档）guest 侧只读取证 + 材料调用编排草案（Win11 guest 内、
# 提权 PowerShell 运行；经 WinRM 127.0.0.1:45987 由 collect_stateB_w3_541n.draft.sh 调用）。
#
# 新基线：i1814/private/run.sh.w1_qemubin (508485f5.../154L, A档 -vmx) + i1814
# 私有 QEMU 10.2.1 (1007a416...) + Broadwell-v2 (model=71,stepping=1 = i7-5775C)。
# B 档草案 (drafts/run.sh.w3_b_tier.draft, e8eb5cf5.../168L) 只把 -vmx 换成 +vmx。
#
# 模式：
#   -Mode pre    Hyper-V 启用前（B-pre）：身份 + CPUID + Coreinfo/CPU-Z VMX 可见性（硬门）
#   -Mode on     启用 Hyper-V 并重启后（B-on）：HypervisorPresent / CPUID.1:ECX[31] /
#                leaf 0x40000000 厂商 / 4 功能状态（record-only 证据）
#   -Mode wsl    WSL2 离线安装 + 跑命令（调用 i540-materials 02_guest_install_wsl_offline.ps1 -Phase post）
#   -Mode hyperv Hyper-V Gen2 嵌套 VM 冒烟（调用 i540-b06-nested-fix b06 smoke，COM1 见证）
#   -Mode five   5 工具 record-only 采样（调用 i630 工具 ps1；不设门限）
#   -Mode all    pre + on + wsl + hyperv + five
#   -Mode rollback  B→A 回切（可选：bcdedit off + dism disable 4 功能；需 -ConfirmRollback）
#
# 只读/边界：不写注册表（回切模式除外，且需显式 -ConfirmRollback）；不改门限；
#   record-only 结果永不作 W3 硬门；不重启 guest（由操作员执行）。
# =============================================================================
param(
    [ValidateSet('pre', 'on', 'wsl', 'hyperv', 'five', 'all', 'rollback')]
    [string]$Mode = 'pre',
    [string]$ExpectBrand = 'i7-5775C',
    [string]$CpuidDump = 'C:\Users\rayai\hv\cpuid_dump.exe',
    [string]$GuestCpuid = 'C:\Users\rayai\hv\guest_cpuid_i54.exe',
    [string]$Materials = 'C:\i540\materials',
    [string]$ToolsDir = 'C:\i540\tools',
    [string]$VerifyScript = 'C:\i540\03_guest_verify_vmx_tools.ps1',
    [string]$InstallScript = 'C:\i540\02_guest_install_wsl_offline.ps1',
    [string]$SmokeScript = 'C:\i540\10_hyperv_nested_smoke_b06.ps1',
    [string]$FiveDir = 'C:\i540\five',
    [string]$OutDir = 'C:\i540\w3',
    [string]$DistroName = 'Ubuntu-24.04',
    [switch]$ConfirmRollback
)

$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
$logDir = Join-Path $OutDir ('run_' + $Mode + '_' + $stamp)
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$script:LogFile = Join-Path $logDir 'probe.txt'

function L($k, $v) {
    $line = ('{0}={1}' -f $k, ($v -join ' | '))
    Write-Output $line
    try { Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 } catch { }
}

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)) {
    L 'W3_GUEST_ERROR' 'not elevated (Administrator required)'
    exit 2
}
L 'W3_MODE' $Mode
L 'W3_START' (Get-Date -Format o)

# ---------------------------------------------------------------- pre
function Do-Pre {
    $p   = Get-CimInstance Win32_Processor
    $cs  = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS
    $bb  = Get-CimInstance Win32_BaseBoard
    L 'CPU_NAME' $p.Name
    L 'CPU_CAPTION' $p.Caption
    L 'CPU_CORES' $p.NumberOfCores
    L 'CPU_LP' $p.NumberOfLogicalProcessors
    L 'CPU_VMMON' $p.VMMonitorModeExtensions
    L 'CPU_SLAT' $p.SecondLevelAddressTranslationExtensions
    L 'CPU_VIRTFW' $p.VirtualizationFirmwareEnabled
    L 'CS_MODEL' ($cs.Manufacturer + ' / ' + $cs.Model)
    L 'CS_HYPERVISOR_PRESENT' ([bool]$cs.HypervisorPresent)
    L 'BIOS' ($bios.Manufacturer + ' | ' + $bios.SMBIOSBIOSVersion + ' | ' + $bios.ReleaseDate)
    L 'BOARD' ($bb.Manufacturer + ' | ' + $bb.Product + ' | ' + $bb.Version)
    $bd = (& bcdedit.exe /enum '{current}' 2>&1 | Out-String)
    if ($bd -match 'hypervisorlaunchtype\s+(\S+)') { L 'BCD_HYPERVISORLAUNCHTYPE' $Matches[1] } else { L 'BCD_HYPERVISORLAUNCHTYPE' '(none=default)' }

    # CPUID dump (same helper as i540-brunner/ps1/b_identity_probe.ps1)
    $cpuidText = @()
    if (Test-Path $CpuidDump) {
        Push-Location (Split-Path $CpuidDump -Parent)
        try { $cpuidText = @(& $CpuidDump 2>&1 | ForEach-Object { $_.ToString() }) } finally { Pop-Location }
        foreach ($l in $cpuidText) { L 'CPUID_DUMP' $l.Trim() }
    } else { L 'CPUID_DUMP' 'MISSING' }
    $all = ($cpuidText -join "`n")
    $ecx1 = $null; $hvbit = $null; $vendor = $null
    if ($all -match 'leaf1\.ecx=([0-9A-Fa-f]{8})') { $ecx1 = $Matches[1].ToLower() }
    elseif ($all -match 'leaf1\s+eax=[0-9A-Fa-f]{8}\s+ecx=([0-9A-Fa-f]{8})') { $ecx1 = $Matches[1].ToLower() }
    elseif ($all -match 'CPUID\s+00000001\.00\s+eax=[0-9A-Fa-f]{8}\s+ebx=[0-9A-Fa-f]{8}\s+ecx=([0-9A-Fa-f]{8})') { $ecx1 = $Matches[1].ToLower() }
    if ($all -match 'hvbit=(\d)') { $hvbit = [int]$Matches[1] }
    if (($null -eq $hvbit) -and $ecx1) { $hvbit = [int](([uint64]([Convert]::ToUInt32($ecx1,16)) -shr 31) -band 1) }
    if ($all -match 'leaf40000000:\s*eax=([0-9A-Fa-f]{8})\s+ebx=([0-9A-Fa-f]{8})\s+ecx=([0-9A-Fa-f]{8})\s+edx=([0-9A-Fa-f]{8})') {
        $vendor = 'raw:' + $Matches[2] + $Matches[3] + $Matches[4]
    }
    L 'CPUID_LEAF1_ECX' $ecx1
    L 'CPUID_HVBIT' $hvbit
    L 'CPUID_40000000_VENDOR' $vendor
    if ($ecx1) {
        $e = [uint64]([Convert]::ToUInt32($ecx1, 16))
        L 'W3_PRE_CPUID_VMX'   ([int](($e -shr 5)  -band 1))
        L 'W3_PRE_CPUID_XSAVE' ([int](($e -shr 26) -band 1))
        L 'W3_PRE_CPUID_AVX'   ([int](($e -shr 28) -band 1))
        L 'W3_PRE_CPUID_HYP'   ([int](($e -shr 31) -band 1))
    }
    $fullText = ''
    if (Test-Path $GuestCpuid) {
        Push-Location (Split-Path $GuestCpuid -Parent)
        try { $fullText = (& $GuestCpuid 2>&1 | Out-String) } finally { Pop-Location }
        ($fullText -split "`r?`n") | Where-Object { $_ -match 'leaf 0000000[017d]|leaf 40000000|maxleaf|brand' } |
            Select-Object -First 40 | ForEach-Object { L 'CPUID_FULL' $_.Trim() }
    } else { L 'CPUID_FULL' 'guest_cpuid_i54.exe MISSING' }
    if ($fullText -match 'leaf 00000007 sub 00: eax=[0-9a-fA-F]+ ebx=([0-9a-fA-F]{8})') {
        $ebx7 = [Convert]::ToUInt32($Matches[1], 16)
        L 'W3_PRE_CPUID_AVX2' ([int](($ebx7 -shr 5) -band 1))
        L 'W3_PRE_CPUID_FSGSBASE' ([int]($ebx7 -band 1))
    }
    if ($fullText -match 'leaf 0000000d sub 00: eax=([0-9a-fA-F]{8})') { L 'CPUID_LEAF_D0_EAX' ('0x' + $Matches[1].ToLower()) }

    # Coreinfo / CPU-Z / systeminfo via i540-materials 03 (read-only; writes C:\i540\logs\vmx_evidence_*)
    if (Test-Path $VerifyScript) {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $VerifyScript -Materials $Materials -ToolsDir $ToolsDir 2>&1 |
            ForEach-Object { L 'VMXTOOLS' $_.ToString() }
    } else { L 'VMXTOOLS' ('MISSING ' + $VerifyScript) }

    # verdict: VMX 可见（硬门）
    $text = ''
    if (Test-Path $script:LogFile) { $text = Get-Content -LiteralPath $script:LogFile -Raw -Encoding UTF8 }
    $ok = ($text -match '(?m)^W3_PRE_CPUID_VMX=1\s*$') -and
          ($text -match '(?m)^(?:VMXTOOLS=)?COREINFO_VMX=YES\s*$') -and
          ($text -match '(?m)^(?:VMXTOOLS=)?CPUZ_VTX=YES\s*$')
    L 'W3_PRE_VMX_VISIBLE' $(if ($ok) { 'PASS' } else { 'FAIL' })
    L 'W3_PRE_VERDICT' $(if ($ok) { 'PASS' } else { 'FAIL' })
}

# ---------------------------------------------------------------- on (Hyper-V enabled)
function Do-On {
    $cs = Get-CimInstance Win32_ComputerSystem
    L 'CS_HYPERVISOR_PRESENT' ([bool]$cs.HypervisorPresent)
    foreach ($f in @('Microsoft-Hyper-V-All', 'VirtualMachinePlatform', 'HypervisorPlatform', 'Microsoft-Windows-Subsystem-Linux')) {
        $st = Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue
        L ('FEATURE_' + $f) $(if ($st) { $st.State } else { 'NOT_FOUND' })
    }
    $bd = (& bcdedit.exe /enum '{current}' 2>&1 | Out-String)
    if ($bd -match 'hypervisorlaunchtype\s+(\S+)') { L 'BCD_HYPERVISORLAUNCHTYPE' $Matches[1] } else { L 'BCD_HYPERVISORLAUNCHTYPE' '(none=default)' }
    foreach ($s in @('vmms', 'WSLService', 'HNS', 'vmcompute')) {
        $svc = Get-Service -Name $s -ErrorAction SilentlyContinue
        L ('SVC_' + $s) $(if ($svc) { 'Status=' + $svc.Status + ' StartType=' + $svc.StartType } else { 'NOT_FOUND' })
    }
    # CPUID after Hyper-V: expect ECX[31]=1 and leaf 0x40000000 = "Microsoft Hv" (record-only)
    $cpuidText = @()
    if (Test-Path $CpuidDump) {
        Push-Location (Split-Path $CpuidDump -Parent)
        try { $cpuidText = @(& $CpuidDump 2>&1 | ForEach-Object { $_.ToString() }) } finally { Pop-Location }
        foreach ($l in $cpuidText) { L 'CPUID_DUMP' $l.Trim() }
    } else { L 'CPUID_DUMP' 'MISSING' }
    $all = ($cpuidText -join "`n")
    if ($all -match 'leaf1\.ecx=([0-9A-Fa-f]{8})') { L 'CPUID_LEAF1_ECX' $Matches[1].ToLower() }
    if ($all -match 'hvbit=(\d)') { L 'W3_ON_CPUID_HYPBIT' ([int]$Matches[1]) }
    L 'W3_ON_HYPERV_PRESENT' $(if ([bool]$cs.HypervisorPresent) { 'True' } else { 'False' })
    L 'W3_ON_VERDICT' $(if ([bool]$cs.HypervisorPresent) { 'PASS' } else { 'FAIL' })
}

# ---------------------------------------------------------------- wsl2
function Do-Wsl {
    # i2899: wsl.exe writes UTF-16LE when stdout is a pipe unless WSL_UTF8=1
    $env:WSL_UTF8 = '1'
    if (Test-Path $InstallScript) {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $InstallScript -Phase post -Materials $Materials -DistroName $DistroName 2>&1 |
            ForEach-Object { L 'WSL_INSTALL' $_.ToString() }
    } else { L 'WSL_INSTALL' ('MISSING ' + $InstallScript) }
    $wsl = Join-Path $env:ProgramFiles 'WSL\wsl.exe'
    if (-not (Test-Path $wsl)) { $wsl = Join-Path $env:WINDIR 'System32\wsl.exe' }
    L 'WSL_EXE' $wsl
    if (Test-Path $wsl) {
        (& $wsl --version 2>&1)     | ForEach-Object { L 'WSL_VERSION' $_.ToString() }
        (& $wsl -l -v 2>&1)         | ForEach-Object { L 'WSL_LIST_V' $_.ToString() }
        (& $wsl -d $DistroName -- uname -a 2>&1) | ForEach-Object { L 'WSL_UNAME' $_.ToString() }
        L 'WSL_UNAME_RC' $LASTEXITCODE
        (& $wsl -d $DistroName -- sh -c 'echo W3_WSL2_OK; id -un; nproc; grep -m1 -o vmx /proc/cpuinfo || echo vmx_absent' 2>&1) |
            ForEach-Object { L 'WSL_PROBE' $_.ToString() }
    }
    $txt = ''
    if (Test-Path $script:LogFile) { $txt = Get-Content -LiteralPath $script:LogFile -Raw -Encoding UTF8 }
    $vmxInL2 = ($txt -match '(?m)^WSL_PROBE=vmx\s*$')
    $ok = ($txt -match 'microsoft-standard-WSL2') -and ($txt -match 'W3_WSL2_OK') -and $vmxInL2
    L 'W3_WSL_VMX_IN_L2' $(if ($vmxInL2) { 'True' } else { 'False' })
    L 'W3_WSL_VERDICT' $(if ($ok) { 'PASS' } else { 'FAIL' })
    # i2899: free the WSL2 utility VM before the nested Hyper-V smoke (memory, -m 8G)
    try { & $wsl --terminate $DistroName 2>&1 | Out-Null; L 'WSL_TERMINATE_RC' $LASTEXITCODE } catch { }
}

# ---------------------------------------------------------------- hyperv nested smoke
function Do-HyperV {
    $iso = Join-Path $Materials 'alpine-virt-3.25.1-x86_64-serial.iso'
    if (-not (Test-Path $SmokeScript)) { L 'W3_HYPERV_VERDICT' ('FAIL missing ' + $SmokeScript); return }
    $sha = (Get-FileHash -Algorithm SHA256 -LiteralPath $iso -ErrorAction SilentlyContinue).Hash.ToLower()
    L 'HYPERV_ISO_SHA256' $sha
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $SmokeScript -IsoPath $iso 2>&1 |
        ForEach-Object { L 'HYPERV_SMOKE' $_.ToString() }
    L 'HYPERV_SMOKE_RC' $LASTEXITCODE
    $txt = ''
    if (Test-Path $script:LogFile) { $txt = Get-Content -LiteralPath $script:LogFile -Raw -Encoding UTF8 }
    $banner = ($txt -match 'COM1_EVIDENCE_BANNER=.*Linux version')
    $cmdline = ($txt -match 'console=ttyS0')
    $running = ($txt -match 'SUMMARY result=PASS.*vmStateAtEnd=Running')
    $ok = $banner -and $cmdline -and $running
    L 'W3_HYPERV_HAS_LINUX_VERSION' $banner
    L 'W3_HYPERV_HAS_CONSOLE_TTYS0' $cmdline
    L 'W3_HYPERV_VMSTATE_RUNNING' $running
    L 'W3_HYPERV_VERDICT' $(if ($ok) { 'PASS' } else { 'FAIL' })
}

# ---------------------------------------------------------------- five tools (record-only)
function Do-Five {
    $files = @{
        'nohv33'   = 'i630_tool_nohv.ps1'
        'pafish64' = 'i630_tool_pafish.ps1'
        'hvdet64'  = 'i630_tool_hvdet.ps1'
        'vmpcheck' = 'i630_tool_vmp.ps1'
        'alkhaser' = 'i630_tool_alk.ps1'
    }
    foreach ($k in $files.Keys) {
        $p = Join-Path $FiveDir $files[$k]
        if (Test-Path $p) {
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $p 2>&1 | ForEach-Object { L ('FIVE_' + $k) $_.ToString() }
        } else {
            L ('FIVE_' + $k) ('MISSING ' + $p)
        }
    }
    L 'W3_FIVE_RECORD_ONLY' 'True'
    L 'W3_FIVE_DONE' (Get-Date -Format o)
}

# ---------------------------------------------------------------- rollback (B -> A)
function Do-Rollback {
    if (-not $ConfirmRollback) { L 'W3_ROLLBACK' 'REFUSED (pass -ConfirmRollback)'; return }
    foreach ($f in @('Microsoft-Hyper-V-All', 'VirtualMachinePlatform', 'HypervisorPlatform', 'Microsoft-Windows-Subsystem-Linux')) {
        & dism.exe /Online /Disable-Feature /FeatureName:$f /NoRestart 2>&1 | Select-Object -Last 3 | ForEach-Object { L ('ROLLBACK_DISM') $_.ToString() }
    }
    & bcdedit.exe /set hypervisorlaunchtype off 2>&1 | ForEach-Object { L 'ROLLBACK_BCDEDIT' $_.ToString() }
    L 'W3_ROLLBACK' 'DONE (operator must restart the guest)'
}

switch ($Mode) {
    'pre'      { Do-Pre }
    'on'       { Do-On }
    'wsl'      { Do-Wsl }
    'hyperv'   { Do-HyperV }
    'five'     { Do-Five }
    'rollback' { Do-Rollback }
    'all'      { Do-Pre; Do-On; Do-Wsl; Do-HyperV; Do-Five }
}
L 'W3_END' (Get-Date -Format o)
exit 0
