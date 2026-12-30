# i3068 · 07_cpuid_probe_ebx8.ps1 — guest 侧 CPUID/拓扑探针（EBX=8 私有 QEMU 窗内单变量验证）
# 期望（fact 3025 / i3010 diff）：
#   CPUID.1 EBX bits23:16 = 0x08（LOW24 = 0x080800，与 8-vCPU PASS 值相同）
#   leaf 0xB sub1 EBX = 0x24（36 logical per package，不变）；sub0 EBX = 0x02
#   leaf 0x80000008 ECX = 0x6023（不变）
#   WMI: NumberOfCores=18 / NumberOfLogicalProcessors=36（仍 18C36T）
# 跑法（host，窗口内）：
#   bash winrm_ps1.sh 07_cpuid_probe_ebx8.ps1 07_cpuid_probe.out 120 60 70
$ErrorActionPreference='Continue'
$p='C:\Users\rayai\hv'
$id=[Security.Principal.WindowsIdentity]::GetCurrent()
Write-Output ("WHO=" + $id.Name)
Write-Output ("ISADMIN=" + (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))
$os=Get-CimInstance Win32_OperatingSystem
Write-Output ("UPTIME_MIN=" + [int]((Get-Date)-$os.LastBootUpTime).TotalMinutes + " BOOT=" + $os.LastBootUpTime.ToString('yyyy-MM-dd HH:mm:ss'))

Write-Output '=== WMI CPU ==='
Get-CimInstance Win32_Processor | ForEach-Object {
  Write-Output ("WMI Name=" + $_.Name)
  Write-Output ("WMI Cores=" + $_.NumberOfCores + " Logical=" + $_.NumberOfLogicalProcessors)
  Write-Output ("WMI_18C36T=" + (($_.NumberOfCores -eq 18) -and ($_.NumberOfLogicalProcessors -eq 36)))
}

Write-Output '=== cpuid_probe_min.exe ==='
$probe = Join-Path $p 'cpuid_probe_min.exe'
if(Test-Path $probe){
  $out = & $probe 2>&1
  $out | ForEach-Object { Write-Output ("CP| " + $_) }
  $l1 = @($out | Where-Object { "$_" -match '^CPUID 00000001\.00' }) | Select-Object -First 1
  if($l1 -and ("$l1" -match 'ebx=([0-9a-fA-F]{8})')){
    $ebx=[Convert]::ToUInt32($matches[1],16)
    $lp=[int](($ebx -shr 16) -band 0xFF)
    $low24=$ebx -band 0x00FFFFFF
    $apic=[int](($ebx -shr 24) -band 0xFF)
    Write-Output ("LEAF1_EBX=0x{0:X8} LP_BITS23_16=0x{1:X2} LOW24=0x{2:X6} APIC=0x{3:X2}" -f $ebx,$lp,$low24,$apic)
    Write-Output ("LEAF1_LP_IS_8=" + ($lp -eq 8))
    Write-Output ("LEAF1_LOW24_IS_080800=" + ($low24 -eq 0x080800))
  } else { Write-Output 'LEAF1_EBX_PROBE_LINE_NOT_FOUND' }
} else { Write-Output ('CPUID_PROBE_MIN_MISSING ' + $probe) }

Write-Output '=== cpuid_dump.exe (optional, raw lines) ==='
$dump = Join-Path $p 'cpuid_dump.exe'
if(Test-Path $dump){
  $dout = & $dump 2>&1
  $dout | Where-Object { "$_" -match '0000000[Bb]|80000008|00000001\.00|BRAND=' } | ForEach-Object { Write-Output ("DUMP| " + $_) }
} else { Write-Output 'CPUID_DUMP_MISSING' }

Write-Output '=== CPU-Z report CPUID table (leaf 0xB / 0x80000008) ==='
foreach($fn in @('cpuz_i3068.txt','cpuz_i2999.txt.txt')){
  $cz = Join-Path $p $fn
  if(Test-Path $cz){
    Write-Output ("CPUZ_SRC=" + $cz)
    $t = Get-Content $cz -ErrorAction SilentlyContinue
    $t | Where-Object { "$_" -match '^\s*CPUID\s+0000000[Bb]\.|^\s*CPUID\s+80000008|^\s*CPUID\s+00000001\.00' } | ForEach-Object { Write-Output ("CZCPUID| " + $_.Trim()) }
    $t | Where-Object { "$_" -match '^\s*(Max CPUID level|Max CPUID ext\. level|Number of cores|Specification|CPUID|Extended CPUID|Core Stepping|Instructions sets|L1 Data cache|L1 Instruction cache)\s' } | Select-Object -First 12 | ForEach-Object { Write-Output ("CZKEY| " + $_.Trim()) }
  }
}
Write-Output '=== CPUID_PROBE_DONE ==='
