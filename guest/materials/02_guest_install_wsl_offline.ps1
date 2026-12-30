# =============================================================================
# i540-materials / 02_guest_install_wsl_offline.ps1   (DRAFT — NOT executed by i573)
# -----------------------------------------------------------------------------
# Offline WSL2 install/verify inside Win11 26H2 (build 26300), using only the
# materials fetched by 01_guest_fetch_materials.ps1. No internet needed.
#
# Two phases (enabling the optional feature + starting the Windows hypervisor
# needs one guest OS re-launch, which the maintenance-window operator performs
# manually — this script never triggers it):
#
#   Phase prep  (before the OS re-launch):
#     - enable VirtualMachinePlatform (required by WSL2)
#     - optional: Microsoft-Hyper-V-All (Hyper-V Manager / New-VM, goal 540 B档)
#     - optional: HypervisorPlatform (Windows Hypervisor Platform, only if needed)
#     - install wsl.3.0.5.0.x64.msi silently (/qn /norestart)
#   >>> operator re-launches the guest OS now <<<
#   Phase post  (after the OS re-launch):
#     - verify features / services (WSLService, vfpext, HNS, vmcompute)
#     - wsl --version / --status
#     - import Ubuntu noble rootfs:  wsl --install --from-file ... (fallback: wsl --import)
#     - run commands inside the distro (uname / nproc / vmx in /proc/cpuinfo / WSL2_OK)
#
# Usage (elevated PowerShell):
#   powershell -NoProfile -ExecutionPolicy Bypass -File C:\i540\02_guest_install_wsl_offline.ps1 -Phase prep -WithHyperV
#   (* operator re-launches the guest *)
#   powershell -NoProfile -ExecutionPolicy Bypass -File C:\i540\02_guest_install_wsl_offline.ps1 -Phase post
# =============================================================================
param(
    [ValidateSet('prep', 'post')]
    [string]$Phase = 'prep',
    [switch]$WithHyperV,
    [switch]$WithWHP,
    [string]$Materials = 'C:\i540\materials',
    [string]$DistroName = 'Ubuntu-24.04',
    [string]$DistroLocation = 'C:\WSL\Ubuntu-24.04',
    [string]$LogDir = 'C:\i540\logs'
)

$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$log = Join-Path $LogDir ("wsl_offline_{0}_{1}.txt" -f $Phase, $stamp)
function L($k, $v) {
    $line = ('{0}={1}' -f $k, ($v -join ' | '))
    Write-Output $line
    Add-Content -Path $log -Value $line -Encoding UTF8
}
function Section($t) { L ('---- ' + $t) '----' }

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
L 'ADMIN' $isAdmin
if (-not $isAdmin) { throw 'This script must run elevated (Administrator).' }

L 'PHASE' $Phase
L 'OS' ((Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber) | ForEach-Object { "$($_.Caption) $($_.Version) build=$($_.BuildNumber)" })
L 'START' (Get-Date -Format o)

$wsl = Join-Path $env:ProgramFiles 'WSL\wsl.exe'
$wslSys32 = Join-Path $env:WINDIR 'System32\wsl.exe'
if (-not (Test-Path $wsl)) { $wsl = $wslSys32 }
L 'WSL_EXE' $wsl

if ($Phase -eq 'prep') {
    Section 'FEATURES_BEFORE'
    $featNames = @('VirtualMachinePlatform', 'Microsoft-Hyper-V-All', 'HypervisorPlatform', 'Microsoft-Windows-Subsystem-Linux')
    foreach ($f in $featNames) {
        $st = (Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue)
        if ($st) { L ('FEATURE_' + $f) ("State=" + $st.State) } else { L ('FEATURE_' + $f) 'NOT_FOUND' }
    }

    Section 'BCDEDIT_BEFORE'
    L 'BCDEDIT' ((& bcdedit.exe /enum '{current}' 2>&1) -join ' | ')

    Section 'ENABLE_FEATURES'
    $toEnable = @('VirtualMachinePlatform')
    if ($WithHyperV) { $toEnable += 'Microsoft-Hyper-V-All' }
    if ($WithWHP) { $toEnable += 'HypervisorPlatform' }
    foreach ($f in $toEnable) {
        $r = & dism.exe /Online /Enable-Feature /FeatureName:$f /All /NoRestart 2>&1
        L ('DISM_' + $f + '_RC') $LASTEXITCODE
        $r | Select-Object -Last 8 | ForEach-Object { L ('DISM_' + $f) $_.ToString() }
        if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne 3010) { L ('DISM_' + $f + '_ERROR') 'non-zero; check DISM log' }
    }
    # NOTE: bcdedit hypervisorlaunchtype was NOT_SET (= default Auto) per fact 572.
    # Enable explicitly only if desired:
    #   & bcdedit.exe /set hypervisorlaunchtype Auto
    # (to go back to A-plan anti-detection state: & bcdedit.exe /set hypervisorlaunchtype Off)

    Section 'INSTALL_WSL_MSI'
    $msi = Join-Path $Materials 'wsl.3.0.5.0.x64.msi'
    if (-not (Test-Path $msi)) { throw ("missing MSI: " + $msi) }
    $msiLog = Join-Path $LogDir ("wsl305_msi_{0}.log" -f $stamp)
    # Silent per-machine install. MSI table facts (i573): ProductVersion 3.0.5.0,
    # ProductCode {8ACC61B3-7BB9-4E69-9382-B0F4AA8F2677}, ALLUSERS=1,
    # embedded MSIX (Binary.msixpackage) + WSLService, ValidateInstall only checks
    # build >= 19041 (26300 OK). No internet / Store needed.
    $p = Start-Process -FilePath 'msiexec.exe' -Wait -PassThru -ArgumentList @(
        '/i', $msi, '/qn', '/norestart', '/l*v', $msiLog
    )
    L 'MSI_EXITCODE' $p.ExitCode
    L 'MSI_LOG' $msiLog
    if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010 -and $p.ExitCode -ne 1641) {
        L 'MSI_RESULT' 'FAILED - inspect MSI log before continuing'
    } else {
        L 'MSI_RESULT' 'OK'
    }

    # Service / files sanity (service is auto-start; can be running already)
    $svc = Get-Service -Name WSLService -ErrorAction SilentlyContinue
    if ($svc) { L 'WSLSERVICE' ("Status=" + $svc.Status + " StartType=" + $svc.StartType) } else { L 'WSLSERVICE' 'NOT_FOUND' }
    L 'WSL_DIR_EXISTS' (Test-Path (Join-Path $env:ProgramFiles 'WSL'))
    L 'NEXT_STEP' 'Operator re-launches the guest OS (maintenance window), then runs -Phase post'
    L 'DONE' (Get-Date -Format o)
    return
}

# ------------------------------- post phase ---------------------------------
Section 'FEATURES_AFTER'
foreach ($f in @('VirtualMachinePlatform', 'Microsoft-Hyper-V-All', 'HypervisorPlatform', 'Microsoft-Windows-Subsystem-Linux')) {
    $st = Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue
    if ($st) { L ('FEATURE_' + $f) ("State=" + $st.State) }
}
foreach ($svcName in @('WSLService', 'vfpext', 'HNS', 'vmcompute')) {
    $s = Get-Service -Name $svcName -ErrorAction SilentlyContinue
    if ($s) { L ('SVC_' + $svcName) ("Status=" + $s.Status + " StartType=" + $s.StartType) } else { L ('SVC_' + $svcName) 'NOT_FOUND' }
}
# Win11 22H2+: WSL considers VirtualMachinePlatform installed only when vfpext exists
L 'BCDEDIT' ((& bcdedit.exe /enum '{current}' 2>&1) -join ' | ')

Section 'WSL_VERSION_STATUS'
if (-not (Test-Path $wsl)) { throw ('wsl.exe not found: ' + $wsl) }
(& $wsl --version 2>&1) | ForEach-Object { L 'WSL_VERSION' $_.ToString() }
L 'WSL_VERSION_RC' $LASTEXITCODE
(& $wsl --status 2>&1) | ForEach-Object { L 'WSL_STATUS' $_.ToString() }

Section 'IMPORT_DISTRO'
$rootfs = Join-Path $Materials 'ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz'
if (-not (Test-Path $rootfs)) { throw ('missing rootfs: ' + $rootfs) }
L 'ROOTFS_SIZE' (Get-Item $rootfs).Length

$list = (& $wsl -l -q 2>&1) | ForEach-Object { $_.ToString().Trim() }
L 'WSL_LIST_BEFORE' ($list -join ' ; ')
$already = $list -contains $DistroName

if (-not $already) {
    # Ensure location exists (WSL also creates it)
    New-Item -ItemType Directory -Force -Path $DistroLocation | Out-Null
    # Recommended: --install --from-file (same code path as RegisterDistribution;
    # rootfs is gzip tar -> expanded by in-VM bsdtar 3.7.7, no conversion needed)
    L 'IMPORT_CMD' ("wsl --install --from-file <rootfs> --name " + $DistroName + " --location " + $DistroLocation + " --version 2 --no-launch")
    (& $wsl --install --from-file $rootfs --name $DistroName --location $DistroLocation --version 2 --no-launch 2>&1) | ForEach-Object { L 'IMPORT_FROMFILE' $_.ToString() }
    L 'IMPORT_FROMFILE_RC' $LASTEXITCODE
    $list2 = (& $wsl -l -q 2>&1) | ForEach-Object { $_.ToString().Trim() }
    if ($list2 -notcontains $DistroName) {
        # fallback: classic --import
        (& $wsl --import $DistroName $DistroLocation $rootfs --version 2 2>&1) | ForEach-Object { L 'IMPORT_IMPORT' $_.ToString() }
        L 'IMPORT_IMPORT_RC' $LASTEXITCODE
    }
} else {
    L 'IMPORT_SKIP' 'distro already registered'
}
(& $wsl -l -v 2>&1) | ForEach-Object { L 'WSL_LIST_V' $_.ToString() }

Section 'RUN_IN_DISTRO'
(& $wsl -d $DistroName -- uname -a 2>&1) | ForEach-Object { L 'UNAME' $_.ToString() }
L 'UNAME_RC' $LASTEXITCODE
(& $wsl -d $DistroName -- sh -c 'echo WSL2_OK; id -un; cat /etc/os-release | head -2; nproc; grep -m1 -o vmx /proc/cpuinfo || echo vmx_absent' 2>&1) | ForEach-Object { L 'PROBE' $_.ToString() }
L 'PROBE_RC' $LASTEXITCODE
L 'DONE' (Get-Date -Format o)
