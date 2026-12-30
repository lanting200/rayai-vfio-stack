# =============================================================================
# guest_collect_stateA_541n.ps1 — State A guest-side CPU/identity collector
# DRAFT ONLY (i1491): written, not executed. Owner runs it inside the window
# via WinRM (127.0.0.1:45987 -> guest 5985).
#
# Prints delimited sections; host collector splits them into:
#   state_gate_StateA.txt
#   nested/StateA/vmx/{systeminfo.txt,win32_processor.txt,coreinfo_vmx.txt,
#                      cpuz_report.txt,cpuid_probe.txt,SUMMARY.txt}
#   five_tool/StateA_tools_hash.txt
#
# Read-only w.r.t. system config; only writes temporary files under $OutRoot.
# =============================================================================
param(
    [string]$ToolsDir = 'C:\Users\rayai\hv',
    [string]$OutRoot  = 'C:\Users\rayai\hv\i1491_stateA',
    # i2648: bound the CPU-Z step (window22 guest_collect_stateA hung inside CPU-Z and
    # dragged the whole window: guest_cpu 190s partial -> 6 WinRM timeouts).  On timeout
    # kill the process, mark CPUZ_TIMEOUT=1/CPUZ_PARTIAL=1 and CONTINUE to next sections.
    [int]$CpuZTimeoutSec = 60
)
if ($CpuZTimeoutSec -lt 5 -or $CpuZTimeoutSec -gt 120) {
    Write-Output ("CPUZ_TIMEOUT_CFG_INVALID=" + $CpuZTimeoutSec + " (bounds 5..120; using 60)")
    $CpuZTimeoutSec = 60
}

$ErrorActionPreference = 'Continue'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$work = Join-Path $OutRoot ("collect_" + $stamp)
New-Item -ItemType Directory -Force -Path $work | Out-Null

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

function Find-Tool([string[]]$cands) {
    foreach ($c in $cands) { if ($c -and (Test-Path -LiteralPath $c)) { return $c } }
    return $null
}

function File-Sha256([string]$path) {
    try {
        $h = Get-FileHash -Algorithm SHA256 -LiteralPath $path -ErrorAction Stop
        $len = (Get-Item -LiteralPath $path).Length
        return ("TOOL_FILE=" + (Split-Path $path -Leaf) + "|path=" + $path + "|size=" + $len + "|sha256=" + $h.Hash.ToLower())
    } catch { return ("TOOL_FILE=" + (Split-Path $path -Leaf) + "|path=" + $path + "|ERROR=" + $_.Exception.Message) }
}

Write-Output "GUEST_COLLECT_START=$(Get-Date -Format o) COMPUTER=$env:COMPUTERNAME"

# ---------------------------------------------------------------- state_gate
Write-Output '===SECTION:state_gate_StateA.txt==='
Write-Output ("STATE_QUERYUTC=" + [DateTime]::UtcNow.ToString('o'))
$bcd = ''
try { $bcd = (& bcdedit.exe /enum '{current}' 2>&1 | Out-String) } catch { $bcd = 'BCDEDIT_ERROR' }
$hlt = 'UNKNOWN'
if ($bcd -match '(?im)^\s*hypervisorlaunchtype\s+(\S+)') { $hlt = $Matches[1].Trim() }
Write-Output ("STATE_HYPERVISORLAUNCHTYPE=" + $hlt)
$vbs = $null
try {
    $vbs = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop
} catch { $vbs = $null }
if ($vbs) {
    Write-Output ("STATE_VBS_STATUS=" + $vbs.VirtualizationBasedSecurityStatus)
    Write-Output ("STATE_SECURITY_SERVICES_RUNNING=" + (($vbs.SecurityServicesRunning | ForEach-Object { [string]$_ }) -join ','))
    Write-Output '--- raw Win32_DeviceGuard ---'
    Write-Output ("VirtualizationBasedSecurityStatus : " + $vbs.VirtualizationBasedSecurityStatus)
    Write-Output ("SecurityServicesRunning : " + (($vbs.SecurityServicesRunning | ForEach-Object { [string]$_ }) -join ','))
} else {
    Write-Output 'STATE_VBS_STATUS=UNKNOWN'
    Write-Output 'STATE_SECURITY_SERVICES_RUNNING=UNKNOWN'
}
Write-Output '--- raw bcdedit /enum {current} ---'
Write-Output $bcd

# ------------------------------------------------------------------ systeminfo
Write-Output '===SECTION:systeminfo.txt==='
try { Write-Output (& systeminfo.exe 2>&1 | Out-String) } catch { Write-Output 'SYSTEMINFO_ERROR' }

# ------------------------------------------------------------- win32_processor
Write-Output '===SECTION:win32_processor.txt==='
try {
    $p = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
    foreach ($k in @('Name','Manufacturer','ProcessorId','Family','MaxClockSpeed','CurrentClockSpeed',
                     'NumberOfCores','NumberOfLogicalProcessors','VMMonitorModeExtensions',
                     'VirtualizationFirmwareEnabled','SecondLevelAddressTranslationExtensions')) {
        $v = $p.$k
        Write-Output ("$k : $v")
    }
} catch {
    Write-Output ('WIN32_PROCESSOR_ERROR=' + $_.Exception.Message)
}

# ---------------------------------------------------------------- coreinfo -v
Write-Output '===SECTION:coreinfo_vmx.txt==='
$ci = Find-Tool @((Join-Path $ToolsDir 'Coreinfo64.exe'), (Join-Path $ToolsDir 'coreinfo64.exe'),
                  'C:\i540\tools\coreinfo\Coreinfo64.exe')
if (-not $ci) {
    Write-Output 'COREINFO_MISSING=1'
} else {
    $ciOut = Join-Path $work 'coreinfo_vmx.txt'
    $p1 = Start-Process -FilePath $ci -ArgumentList @('-accepteula','-nobanner','-v') -Wait -PassThru `
          -RedirectStandardOutput $ciOut -RedirectStandardError ($ciOut + '.err')
    Write-Output ("COREINFO_PATH=" + $ci)
    Write-Output ("COREINFO_RC=" + $p1.ExitCode)
    Write-Output (Read-TextAuto $ciOut)
}

# -------------------------------------------------------------------- CPU-Z
Write-Output '===SECTION:cpuz_report.txt==='
$cz = Find-Tool @((Join-Path $ToolsDir 'cpuz_x64.exe'), 'C:\i540\tools\cpuz\cpuz_x64.exe',
                  'C:\Users\rayai\cpuz_x64.exe')
if (-not $cz) {
    Write-Output 'CPUZ_MISSING=1'
} else {
    $czDir = Split-Path $cz -Parent
    Push-Location $czDir
    try {
        $before = @(Get-ChildItem -Filter '*.txt' -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
        # i2648: bounded wait (was: Start-Process -Wait = unbounded; window22 hung here)
        $czSw = [System.Diagnostics.Stopwatch]::StartNew()
        $p2 = Start-Process -FilePath $cz -ArgumentList '-txt=cpuz_report.txt' -PassThru
        $czDeadline = (Get-Date).AddSeconds($CpuZTimeoutSec)
        while ((-not $p2.HasExited) -and ((Get-Date) -lt $czDeadline)) { Start-Sleep -Milliseconds 500 }
        $czTimedOut = $false
        if (-not $p2.HasExited) {
            $czTimedOut = $true
            try { $p2.Kill() } catch {}
            try { Wait-Process -Id $p2.Id -Timeout 5 -ErrorAction SilentlyContinue } catch {}
            Write-Output ("CPUZ_TIMEOUT=1 timeout_sec=" + $CpuZTimeoutSec + " elapsed_sec=" + [Math]::Round($czSw.Elapsed.TotalSeconds,1))
            Write-Output 'CPUZ_PARTIAL=1'
        } else {
            Write-Output ("CPUZ_TXT_RC=" + $p2.ExitCode + " elapsed_sec=" + [Math]::Round($czSw.Elapsed.TotalSeconds,1))
        }
        Write-Output ("CPUZ_PATH=" + $cz)
        $found = @(Get-ChildItem -Filter '*.txt' -ErrorAction SilentlyContinue |
                 Where-Object { $_.Name -match '^cpuz_report' -or ($before -notcontains $_.Name) })
        foreach ($f in $found) {
            Write-Output ("CPUZ_TXT_FILE=" + $f.FullName + " size=" + $f.Length)
            if ($f.Name -match '^cpuz_report') {
                $txtBody = Read-TextAuto $f.FullName
                if ([string]::IsNullOrWhiteSpace($txtBody)) {
                    Write-Output 'CPUZ_PARTIAL=1'
                    Write-Output 'CPUZ_TXT_EMPTY=1'
                } else {
                    Write-Output $txtBody
                }
                break
            }
        }
        if ($czTimedOut) { Write-Output 'CPUZ_SECTION_CONTINUE=1' }
    } catch {
        Write-Output ('CPUZ_ERROR=' + $_.Exception.Message)
        Write-Output 'CPUZ_PARTIAL=1'
    } finally { Pop-Location }
}

# --------------------------------------------------------------- cpuid_probe
Write-Output '===SECTION:cpuid_probe.txt==='
$cp = Find-Tool @((Join-Path $ToolsDir 'cpuid_dump.exe'), 'C:\Users\rayai\cpuid_dump.exe')
if (-not $cp) {
    Write-Output 'CPUID_PROBE_MISSING=1'
    Write-Output '# cpuid_dump.exe not found under ToolsDir'
} else {
    $cpDir = Join-Path $work 'cpuid'
    New-Item -ItemType Directory -Force -Path $cpDir | Out-Null
    Push-Location $cpDir
    try {
        $stdout = (& $cp 2>&1 | Out-String)
        $txt = ''
        foreach ($cand in @('cpuid_out.txt','cpuid.txt')) {
            if (Test-Path -LiteralPath (Join-Path $cpDir $cand)) {
                $txt = Read-TextAuto (Join-Path $cpDir $cand); break
            }
        }
        if (-not ($txt -match 'MAX_BASIC_LEAF|CPUID\s+[0-9a-fA-F]{8}')) { $txt = $stdout }
        if ($txt -match 'MAX_BASIC_LEAF|CPUID\s+[0-9a-fA-F]{8}') { Write-Output $txt }
        else { Write-Output 'CPUID_PROBE_UNPARSEABLE=1'; Write-Output $stdout }
    } catch {
        Write-Output ('CPUID_PROBE_ERROR=' + $_.Exception.Message)
    } finally { Pop-Location }
}

# --------------------------------------------------------------- tools_hash
Write-Output '===SECTION:tools_hash.txt==='
foreach ($t in @('pafish64.exe','hvdet64.exe','vmpcheck_p1.exe','al-khaser_x64.exe',
                 'nohv33s.sys','cpuid_dump.exe','Coreinfo64.exe','cpuz_x64.exe')) {
    $fp = Find-Tool @((Join-Path $ToolsDir $t), (Join-Path 'C:\Users\rayai' $t))
    if ($fp) { Write-Output (File-Sha256 $fp) }
    else { Write-Output ("TOOL_FILE=" + $t + "|MISSING") }
}

# ----------------------------------------------------------------- SUMMARY
Write-Output '===SECTION:SUMMARY.txt==='
Write-Output ("SUMMARY_TS=" + [DateTime]::UtcNow.ToString('o'))
Write-Output ("COMPUTER=" + $env:COMPUTERNAME)
try {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    Write-Output ("OS_CAPTION=" + $os.Caption + " BUILD=" + $os.BuildNumber)
} catch { Write-Output 'OS_CAPTION=UNKNOWN' }
try {
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    Write-Output ("CS_MANUFACTURER=" + $cs.Manufacturer + " CS_MODEL=" + $cs.Model)
} catch { Write-Output 'CS_MANUFACTURER=UNKNOWN' }
try {
    $bios = Get-CimInstance Win32_BIOS -ErrorAction Stop
    Write-Output ("BIOS_MANUFACTURER=" + $bios.Manufacturer + " BIOS_VERSION=" + $bios.SMBIOSBIOSVersion + " BIOS_DATE=" + $bios.ReleaseDate)
} catch { Write-Output 'BIOS=UNKNOWN' }
try {
    $bb = Get-CimInstance Win32_BaseBoard -ErrorAction Stop
    Write-Output ("BOARD_MANUFACTURER=" + $bb.Manufacturer + " BOARD_PRODUCT=" + $bb.Product + " BOARD_VERSION=" + $bb.Version)
} catch { Write-Output 'BOARD=UNKNOWN' }
Write-Output 'GUEST_COLLECT_DONE=1'
