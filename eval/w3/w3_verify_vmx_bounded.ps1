# =============================================================================
# w3_verify_vmx_bounded.ps1 — i2875 staging copy of i540 03_guest_verify_vmx_tools
# -----------------------------------------------------------------------------
# Written to the guest as C:\i540\03_guest_verify_vmx_tools.ps1 by the W3 window
# executor (w3_guest_materials_stage) because the current workcopy guest image
# has NO C:\i540 tree (attempt3 evidence: VMXTOOLS=MISSING C:\i540\...).
#
# Contract is the same as i540-materials/03_guest_verify_vmx_tools.ps1:
#   * params -Materials / -ToolsDir accepted (guest_probe -Mode pre calls both);
#   * creates <OutRoot>\vmx_evidence_<stamp>\ with
#       systeminfo.txt, win32_processor.txt, coreinfo_vmx.txt, cpuz_report.txt, SUMMARY.txt
#   * prints COREINFO_VMX=YES|NO_OR_NOT_VISIBLE and CPUZ_VTX=YES|NO_OR_NOT_VISIBLE
#     (guest_probe -Mode pre verdict reads both, with or without VMXTOOLS= prefix).
# Differences vs the i540 03 script (staging only; no threshold moved):
#   * no Expand-Archive (the zip materials are not present in the guest); the
#     portable tools are copied from C:\Users\rayai\hv to C:\i540\tools by
#     w3_guest_materials_stage (sha-pinned);
#   * CPU-Z run is BOUNDED by -CpuZTimeoutSec (default 90): timeout -> kill,
#     CPUZ_TIMEOUT=1 CPUZ_PARTIAL=1 and continue (walls i2648 / window22 hang);
#   * CPU-Z runs inside C:\i540\tools\cpuz so its -txt= report lands there.
# =============================================================================
param(
    [string]$Materials = 'C:\i540\materials',
    [string]$ToolsDir  = 'C:\i540\tools',
    [string]$OutRoot   = 'C:\i540\logs',
    [int]$CpuZTimeoutSec = 90
)

$ErrorActionPreference = 'Continue'
if ($CpuZTimeoutSec -lt 10 -or $CpuZTimeoutSec -gt 180) { $CpuZTimeoutSec = 90 }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$out = Join-Path $OutRoot ('vmx_evidence_' + $stamp)
New-Item -ItemType Directory -Force -Path $out | Out-Null
$sum = Join-Path $out 'SUMMARY.txt'

function L($k, $v) {
    $line = ('{0}={1}' -f $k, ($v -join ' | '))
    Write-Output $line
    try { Add-Content -Path $sum -Value $line -Encoding UTF8 } catch { }
}

function Read-TextAuto([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return '' }
    $b = [System.IO.File]::ReadAllBytes($path)
    if ($b.Length -eq 0) { return '' }
    if ($b.Length -ge 2 -and $b[0] -eq 0xFF -and $b[1] -eq 0xFE) {
        return [System.Text.Encoding]::Unicode.GetString($b, 2, $b.Length - 2)
    }
    if ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) {
        return [System.Text.Encoding]::UTF8.GetString($b, 3, $b.Length - 3)
    }
    $n = [Math]::Min($b.Length, 1024); $zeros = 0
    for ($i = 1; $i -lt $n; $i += 2) { if ($b[$i] -eq 0) { $zeros++ } }
    if ($n -ge 4 -and $zeros -gt ($n / 8)) { return [System.Text.Encoding]::Unicode.GetString($b) }
    return [System.Text.Encoding]::UTF8.GetString($b)
}

function Find-Tool([string[]]$cands) {
    foreach ($c in $cands) { if ($c -and (Test-Path -LiteralPath $c)) { return $c } }
    return $null
}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
L 'ADMIN' $isAdmin
L 'OUT_DIR' $out
L 'CPUZ_TIMEOUT_SEC' $CpuZTimeoutSec

# 1) systeminfo.txt
try { & systeminfo.exe > (Join-Path $out 'systeminfo.txt') 2>&1 } catch { L 'SYSTEMINFO_ERROR' $_.Exception.Message }

# 2) win32_processor.txt (same "Key : Value" layout the gates parse)
try {
    $p = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
    $lines = @()
    foreach ($k in @('Name','Manufacturer','ProcessorId','Family','MaxClockSpeed','CurrentClockSpeed',
                     'NumberOfCores','NumberOfLogicalProcessors','VMMonitorModeExtensions',
                     'VirtualizationFirmwareEnabled','SecondLevelAddressTranslationExtensions')) {
        $lines += ("$k : " + $p.$k)
    }
    $lines | Out-File -FilePath (Join-Path $out 'win32_processor.txt') -Encoding utf8
} catch { L 'WIN32_PROCESSOR_ERROR' $_.Exception.Message }

# 3) Coreinfo -v
$ci = Find-Tool @((Join-Path $ToolsDir 'coreinfo\Coreinfo64.exe'), (Join-Path $ToolsDir 'Coreinfo64.exe'), 'C:\Users\rayai\hv\Coreinfo64.exe')
$vmxOut = Join-Path $out 'coreinfo_vmx.txt'
if ($ci) {
    try {
        $pr = Start-Process -FilePath $ci -ArgumentList @('-accepteula','-nobanner','-v') -Wait -PassThru `
              -RedirectStandardOutput $vmxOut -RedirectStandardError ($vmxOut + '.err')
        L 'COREINFO_PATH' $ci
        L 'COREINFO_VMX_RC' $pr.ExitCode
    } catch { L 'COREINFO_ERROR' $_.Exception.Message }
} else { L 'COREINFO_MISSING' '1' }
$vmxText = Read-TextAuto $vmxOut
if ($vmxText -match '(?m)^VMX\s+\*\s+Supports Intel hardware-assisted virtualization') { L 'COREINFO_VMX' 'YES' } else { L 'COREINFO_VMX' 'NO_OR_NOT_VISIBLE' }
if ($vmxText -match '(?m)^HYPERVISOR\s+\*\s+Hypervisor is present') { L 'COREINFO_HYPERVISOR' 'PRESENT' }
elseif ($vmxText -match '(?m)^HYPERVISOR\s+-\s+Hypervisor is present') { L 'COREINFO_HYPERVISOR' 'ABSENT' }
else { L 'COREINFO_HYPERVISOR' 'UNKNOWN' }
if ($vmxText -match '(?m)^EPT\s+\*\s+') { L 'COREINFO_EPT_SLAT' 'YES' } else { L 'COREINFO_EPT_SLAT' 'NO_OR_NOT_VISIBLE' }
if ($vmxText -match '(?m)^URG\s+\*\s+') { L 'COREINFO_URG' 'YES' } else { L 'COREINFO_URG' 'NO_OR_NOT_VISIBLE' }

# 4) CPU-Z (bounded)
$cpuz = Find-Tool @((Join-Path $ToolsDir 'cpuz\cpuz_x64.exe'), (Join-Path $ToolsDir 'cpuz_x64.exe'), 'C:\Users\rayai\hv\cpuz_x64.exe')
$cpuzReport = Join-Path $out 'cpuz_report.txt'
if ($cpuz) {
    $czDir = Split-Path -Parent $cpuz
    Push-Location $czDir
    try {
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $pr = Start-Process -FilePath $cpuz -ArgumentList '-txt=cpuz_report.txt' -PassThru
        $deadline = (Get-Date).AddSeconds($CpuZTimeoutSec)
        while ((-not $pr.HasExited) -and ((Get-Date) -lt $deadline)) { Start-Sleep -Milliseconds 500 }
        if (-not $pr.HasExited) {
            try { $pr.Kill() } catch { }
            try { Wait-Process -Id $pr.Id -Timeout 5 -ErrorAction SilentlyContinue } catch { }
            L 'CPUZ_TIMEOUT' '1'
            L 'CPUZ_PARTIAL' '1'
        } else {
            L 'CPUZ_TXT_RC' $pr.ExitCode
        }
        L 'CPUZ_ELAPSED_SEC' ([Math]::Round($sw.Elapsed.TotalSeconds,1))
        L 'CPUZ_PATH' $cpuz
        $rep = Get-ChildItem -Filter '*.txt' -ErrorAction SilentlyContinue |
               Where-Object { $_.Name -match '^cpuz_report' } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($rep) { Copy-Item -LiteralPath $rep.FullName -Destination $cpuzReport -Force; L 'CPUZ_REPORT_SRC' $rep.FullName }
    } catch {
        L 'CPUZ_ERROR' $_.Exception.Message
        L 'CPUZ_PARTIAL' '1'
    } finally { Pop-Location }
} else { L 'CPUZ_MISSING' '1' }

$cpuzText = Read-TextAuto $cpuzReport
if ($cpuzText) {
    $instr = (($cpuzText -split "`r?`n" | Where-Object { $_ -match '^\s*Instructions' } | Select-Object -First 1) -replace '\s+',' ')
    $spec  = (($cpuzText -split "`r?`n" | Where-Object { $_ -match '^\s*Specification' } | Select-Object -First 1) -replace '\s+',' ')
    if ($instr -match 'VT-x') { L 'CPUZ_VTX' 'YES' } else { L 'CPUZ_VTX' 'NO_OR_NOT_VISIBLE' }
    L 'CPUZ_SPEC' $spec
} else { L 'CPUZ_VTX' 'NO_OR_NOT_VISIBLE' }

L 'FILES' ((Get-ChildItem $out -File | ForEach-Object { $_.Name + ':' + $_.Length }) -join ' ; ')
L 'DONE' (Get-Date -Format 'o')
exit 0
