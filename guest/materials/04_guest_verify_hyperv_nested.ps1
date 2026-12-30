# =============================================================================
# i540-materials / 04_guest_verify_hyperv_nested.ps1   (DRAFT — NOT executed by i573)
# -----------------------------------------------------------------------------
# OPTIONAL Hyper-V nested-VM smoke test inside the Win11 B-plan guest
# (goal 540: "Hyper-V 可创建并启动嵌套 VM"). Run AFTER phase post of
# 02_guest_install_wsl_offline.ps1 (features enabled, OS re-launched).
#
# It only creates a tiny throw-away Gen2 VM (no disk, 128 MB) to prove the
# Hyper-V platform can create and start a VM, records state, then removes it.
# WSL2 itself (a Hyper-V utility VM) is the primary nested-virtualization proof.
#
# Usage (elevated PowerShell, maintenance window):
#   powershell -NoProfile -ExecutionPolicy Bypass -File C:\i540\04_guest_verify_hyperv_nested.ps1
# =============================================================================
param(
    [string]$VmName = 'i540-nested-smoke',
    [string]$OutRoot = 'C:\i540\logs',
    [switch]$KeepVm
)

$ErrorActionPreference = 'Continue'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$out = Join-Path $OutRoot ("hyperv_nested_" + $stamp)
New-Item -ItemType Directory -Force -Path $out | Out-Null
$log = Join-Path $out 'SUMMARY.txt'
function L($k, $v) {
    $line = ('{0}={1}' -f $k, ($v -join ' | '))
    Write-Output $line
    Add-Content -Path $log -Value $line -Encoding UTF8
}

L 'START' (Get-Date -Format o)
foreach ($svcName in @('vmms', 'vmcompute', 'HvHost')) {
    $s = Get-Service -Name $svcName -ErrorAction SilentlyContinue
    if ($s) { L ('SVC_' + $svcName) ("Status=" + $s.Status) } else { L ('SVC_' + $svcName) 'NOT_FOUND' }
}
try {
    $hostInfo = Get-VMHost
    L 'VMHOST' ("Name=" + $hostInfo.Name + " Version=" + $hostInfo.Version + " LogicalProcessorCount=" + $hostInfo.LogicalProcessorCount)
} catch {
    L 'VMHOST_ERROR' $_.Exception.Message
}

$vmpath = Join-Path $out 'vm'
New-Item -ItemType Directory -Force -Path $vmpath | Out-Null
try {
    if (Get-VM -Name $VmName -ErrorAction SilentlyContinue) { Remove-VM -Name $VmName -Force }
    New-VM -Name $VmName -Generation 2 -MemoryStartupBytes 128MB -Path $vmpath | Out-Null
    Set-VMFirmware -VMName $VmName -EnableSecureBoot Off
    Start-VM -Name $VmName
    Start-Sleep -Seconds 5
    $vm = Get-VM -Name $VmName
    L 'VM_NAME' $vm.Name
    L 'VM_STATE' $vm.State
    L 'VM_GENERATION' $vm.Generation
    Copy-Item (Join-Path $vmpath "$VmName\Virtual Machines\*.vmcx") $out -ErrorAction SilentlyContinue
    if (-not $KeepVm) {
        Stop-VM -Name $VmName -TurnOff -Force -ErrorAction SilentlyContinue
        Remove-VM -Name $VmName -Force -ErrorAction SilentlyContinue
        L 'VM_CLEANUP' 'removed (throw-away smoke VM)'
    }
} catch {
    L 'HYPERV_VM_ERROR' $_.Exception.Message
}
L 'DONE' (Get-Date -Format o)
