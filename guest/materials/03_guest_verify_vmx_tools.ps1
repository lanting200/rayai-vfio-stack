# =============================================================================
# i540-materials / 03_guest_verify_vmx_tools.ps1   (DRAFT — NOT executed by i573)
# -----------------------------------------------------------------------------
# Runs the portable VMX evidence tools inside the Win11 guest:
#   - Coreinfo64.exe (Sysinternals)  -> virtualization + full reports
#   - CPU-Z 2.12 (cpuz_x64.exe)      -> ghost-mode register dump (-txt=) + DMI
#   - systeminfo / Win32_Processor / Win32_BIOS / BaseBoard (for SMBIOS cross-check)
#
# IMPORTANT ordering note for the 540 acceptance:
#   Run this script BEFORE enabling Hyper-V/VirtualMachinePlatform (phase prep).
#   While the Windows hypervisor is NOT running in L1, QEMU-exposed
#   CPUID.1:ECX[5] (VMX) and Coreinfo "-v" / systeminfo "虚拟机监视器模式扩展: 是"
#   reflect the emulated CPU. Once the L1 Windows hypervisor is running, the
#   root partition no longer sees VMX (Hypervisor is present) and Coreinfo warns
#   it wants a system without a hypervisor for accurate results.
#
# Usage (elevated PowerShell; -v/-v* Coreinfo needs admin on Intel):
#   powershell -NoProfile -ExecutionPolicy Bypass -File C:\i540\03_guest_verify_vmx_tools.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File C:\i540\03_guest_verify_vmx_tools.ps1 -CpuZBench
# =============================================================================
param(
    [string]$Materials = 'C:\i540\materials',
    [string]$ToolsDir = 'C:\i540\tools',
    [string]$OutRoot = 'C:\i540\logs',
    [switch]$CpuZBench
)

$ErrorActionPreference = 'Continue'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$out = Join-Path $OutRoot ("vmx_evidence_" + $stamp)
New-Item -ItemType Directory -Force -Path $out | Out-Null
$sum = Join-Path $out 'SUMMARY.txt'
function L($k, $v) {
    $line = ('{0}={1}' -f $k, ($v -join ' | '))
    Write-Output $line
    Add-Content -Path $sum -Value $line -Encoding UTF8
}

# i722 fix: Coreinfo64/CPU-Z redirected output is UTF-16LE (no/few BOM); Windows
# PowerShell Get-Content default decodes as ANSI/UTF-8 -> regex never matches (false
# NO_OR_NOT_VISIBLE). Read raw bytes and auto-detect UTF-16LE / UTF-8.
function Read-TextAuto([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return '' }
    $b = [System.IO.File]::ReadAllBytes($path)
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

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
L 'ADMIN' $isAdmin
L 'OUT_DIR' $out

# 1) Unpack portable tools (zip -> dir; no installer, no registry)
$cpuzDir = Join-Path $ToolsDir 'cpuz'
$ciDir = Join-Path $ToolsDir 'coreinfo'
Expand-Archive -Path (Join-Path $Materials 'cpu-z_2.12-en.zip') -DestinationPath $cpuzDir -Force
Expand-Archive -Path (Join-Path $Materials 'Coreinfo.zip') -DestinationPath $ciDir -Force
L 'CPUZ_FILES' ((Get-ChildItem $cpuzDir -File | ForEach-Object { $_.Name + ':' + $_.Length }) -join ' ; ')
L 'COREINFO_FILES' ((Get-ChildItem $ciDir -File | ForEach-Object { $_.Name + ':' + $_.Length }) -join ' ; ')

# 2) CPU-Z: disable update check so ghost-mode never touches the network
$ini = Join-Path $cpuzDir 'cpuz.ini'
if (Test-Path $ini) {
    $t = Get-Content -Path $ini -Raw -Encoding Unicode
    $t = [regex]::Replace($t, '(?m)^\s*CheckUpdates\s*=.*$', 'CheckUpdates=0')
    Set-Content -Path $ini -Value $t -Encoding Unicode -NoNewline
    L 'CPUZ_INI' 'CheckUpdates=0 written (UTF-16LE kept)'
}

# 3) CPU-Z ghost mode register dump: "-txt=filename" -> written in the exe dir
$cpuz = Join-Path $cpuzDir 'cpuz_x64.exe'
$cpuzBefore = @(Get-ChildItem $cpuzDir -Filter '*.txt' | ForEach-Object { $_.Name })
Push-Location $cpuzDir
try {
    $p = Start-Process -FilePath $cpuz -ArgumentList '-txt=cpuz_report.txt' -Wait -PassThru
    L 'CPUZ_TXT_RC' $p.ExitCode
    # i722 fix: CPU-Z appends .txt to -txt=cpuz_report.txt -> file is cpuz_report.txt.txt
    $found = Get-ChildItem $cpuzDir -Filter '*.txt' | Where-Object { $cpuzBefore -notcontains $_.Name -or $_.Name -match '^cpuz_report' }
    foreach ($f in $found) { L ('CPUZ_TXT_FILE') ($f.FullName + ' size=' + $f.Length) }
    $rep = $found | Where-Object { $_.Name -match '^cpuz_report\.txt' } | Select-Object -First 1
    if ($rep) { Copy-Item $rep.FullName (Join-Path $out 'cpuz_report.txt') -Force; L 'CPUZ_REPORT_SRC' $rep.FullName }
    if ($CpuZBench) {
        # -bench: runs CPU-Z benchmark without UI, saves a TXT named after the machine in the exe dir
        $p2 = Start-Process -FilePath $cpuz -ArgumentList '-bench' -Wait -PassThru
        L 'CPUZ_BENCH_RC' $p2.ExitCode
        $b = Get-ChildItem $cpuzDir -Filter '*.txt' | Where-Object { $cpuzBefore -notcontains $_.Name -and $_.Name -notmatch '^cpuz_report\.txt' } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($b) { Copy-Item $b.FullName (Join-Path $out ('cpuz_bench_' + $b.Name)) -Force; L 'CPUZ_BENCH_FILE' $b.FullName }
    }
} finally { Pop-Location }

# 4) Coreinfo: EULA accepted by switch; -v = virtualization-only (needs admin on Intel)
$ci = Join-Path $ciDir 'Coreinfo64.exe'
$vmxOut = Join-Path $out 'coreinfo_vmx.txt'
$fullOut = Join-Path $out 'coreinfo_full.txt'
$p = Start-Process -FilePath $ci -ArgumentList @('-accepteula', '-nobanner', '-v') -Wait -PassThru -RedirectStandardOutput $vmxOut -RedirectStandardError ($vmxOut + '.err')
L 'COREINFO_VMX_RC' $p.ExitCode
$p = Start-Process -FilePath $ci -ArgumentList @('-accepteula', '-nobanner', '-c', '-f', '-l', '-n', '-s') -Wait -PassThru -RedirectStandardOutput $fullOut -RedirectStandardError ($fullOut + '.err')
L 'COREINFO_FULL_RC' $p.ExitCode

# 5) systeminfo + WMI processor/BIOS/BaseBoard (SMBIOS cross-check)
$sysInfo = Join-Path $out 'systeminfo.txt'
& systeminfo.exe > $sysInfo 2>&1
Get-CimInstance Win32_Processor | Select-Object Name, Manufacturer, NumberOfCores, NumberOfLogicalProcessors,
    MaxClockSpeed, VirtualizationFirmwareEnabled, VMMonitorModeExtensions, SecondLevelAddressTranslationExtensions |
    Format-List | Out-File (Join-Path $out 'win32_processor.txt') -Encoding utf8
Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model, TotalPhysicalMemory | Format-List |
    Out-File (Join-Path $out 'win32_computersystem.txt') -Encoding utf8
Get-CimInstance Win32_BIOS | Select-Object Manufacturer, SMBIOSBIOSVersion, ReleaseDate, SerialNumber | Format-List |
    Out-File (Join-Path $out 'win32_bios.txt') -Encoding utf8
Get-CimInstance Win32_BaseBoard | Select-Object Manufacturer, Product, Version, SerialNumber | Format-List |
    Out-File (Join-Path $out 'win32_baseboard.txt') -Encoding utf8
if (Get-Command wmic.exe -ErrorAction SilentlyContinue) {
    (& wmic.exe cpu get Name,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed,VirtualizationFirmwareEnabled,VMMonitorModeExtensions /format:list 2>&1) |
        Out-File (Join-Path $out 'wmic_cpu.txt') -Encoding utf8
    L 'WMIC' 'ran'
} else { L 'WMIC' 'SKIPPED (wmic.exe absent on this Windows build; use Win32_Processor CIM above)' }

# 6) Key lines summary (English + zh-CN localized strings)
$vmxText = Read-TextAuto $vmxOut
# i722 fix: Coreinfo -v marks present features with '*' and absent with '-' on the same label text.
# Must require the leading '*' (else every absent feature falsely matches its own label).
if ($vmxText -match '(?m)^VMX\s+\*\s+Supports Intel hardware-assisted virtualization') { L 'COREINFO_VMX' 'YES' } else { L 'COREINFO_VMX' 'NO_OR_NOT_VISIBLE' }
if ($vmxText -match '(?m)^HYPERVISOR\s+\*\s+Hypervisor is present') { L 'COREINFO_HYPERVISOR' 'PRESENT' } elseif ($vmxText -match '(?m)^HYPERVISOR\s+-\s+Hypervisor is present') { L 'COREINFO_HYPERVISOR' 'ABSENT' } else { L 'COREINFO_HYPERVISOR' 'UNKNOWN' }
if ($vmxText -match '(?m)^EPT\s+\*\s+Supports Intel extended page tables') { L 'COREINFO_EPT_SLAT' 'YES' } else { L 'COREINFO_EPT_SLAT' 'NO_OR_NOT_VISIBLE' }
if ($vmxText -match '(?m)^URG\s+\*\s+Supports Intel unrestricted guest') { L 'COREINFO_URG' 'YES' } else { L 'COREINFO_URG' 'NO_OR_NOT_VISIBLE' }
L 'COREINFO_DECODE_BYTES' ((Get-Item $vmxOut).Length)
$cpuzText = Read-TextAuto (Join-Path $out 'cpuz_report.txt')
if ($cpuzText) {
    $hit = ($cpuzText -split "`r?`n" | Where-Object { $_ -match 'VT-x|AMD-V|Instructions|Specification|Package|Code Name' } | Select-Object -First 8)
    L 'CPUZ_KEY_LINES' ($hit -join ' | ')
    $instr = (($cpuzText -split "`r?`n" | Where-Object { $_ -match 'Instructions' } | Select-Object -First 1) -replace '\s+',' ')
    if ($instr -match 'VT-x') { L 'CPUZ_VTX' 'YES' } else { L 'CPUZ_VTX' 'NO_OR_NOT_VISIBLE' }
    if ($instr -match '(^|[,\s])AVX2([,\s]|$)') { L 'CPUZ_AVX2' 'YES' } elseif ($instr -match 'AVX2') { L 'CPUZ_AVX2' 'YES' } else { L 'CPUZ_AVX2' 'NO_OR_NOT_VISIBLE' }
    if ($instr -match 'AVX(?!2)') { L 'CPUZ_AVX' 'YES' } else { L 'CPUZ_AVX' 'NO_OR_NOT_VISIBLE' }
} else { L 'CPUZ_KEY_LINES' 'cpuz_report.txt not found (check CPUZ_TXT_FILE)' }

L 'FILES' ((Get-ChildItem $out -File | ForEach-Object { $_.Name + ':' + $_.Length }) -join ' ; ')
L 'DONE' (Get-Date -Format o)
