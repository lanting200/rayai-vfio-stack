$ErrorActionPreference='Continue'
$p='C:\Users\rayai\hv'
Write-Output ("TOOL=ALKHASER T0=" + (Get-Date).ToString('HH:mm:ss') + " HOST=" + $env:COMPUTERNAME)
$os=Get-CimInstance Win32_OperatingSystem
Write-Output ("UPTIME_MIN=" + [int]((Get-Date)-$os.LastBootUpTime).TotalMinutes)
Write-Output '=== AL-KHASER FULL ==='
$o=Join-Path $p 'i171_alk_full.txt'
Remove-Item $o -ErrorAction SilentlyContinue
$sw=[Diagnostics.Stopwatch]::StartNew()
$alkArgs=@('--check','GEN_SANDBOX','--check','VBOX','--check','VMWARE','--check','VPC','--check','QEMU','--check','KVM','--check','XEN','--check','WINE','--check','PARALLELS','--check','HYPERV','--check','TIMING_ATTACKS','--sleep','1')
$pr=Start-Process -FilePath "$p\al-khaser_x64.exe" -ArgumentList $alkArgs -RedirectStandardInput NUL -RedirectStandardOutput $o -RedirectStandardError (Join-Path $p 'i171_alk_full_err.txt') -Wait -PassThru -NoNewWindow
$sw.Stop()
Write-Output ("ALK_ELAPSED=" + [int]$sw.Elapsed.TotalSeconds + " Exited=" + $pr.HasExited)
$ca = Get-Content $o -ErrorAction SilentlyContinue
Write-Output ("ALK_TOTAL_LINES=" + $ca.Count + " GOOD_COUNT=" + ($ca | Select-String '\[ GOOD').Count + " BAD_COUNT=" + ($ca | Select-String '\[ BAD').Count)
Write-Output ("ALK_ANALYSIS_DONE=" + ($ca | Select-String -SimpleMatch 'Analysis done').Count)
Write-Output '--- ALK KEY LINES ---'
$ca | Select-String 'ACPI|RDTSC|Hyper-V|Locky|SMBIOS|MemoryDevice|CacheMemory|Temperature|Fan|SystemSlot|PortConnector|VoltageProbe|ThermalZone|CIM_|WMI' | ForEach-Object { $_.Line }
Write-Output '--- ALK BAD LINES ---'
$ca | Select-String '\[ BAD' | ForEach-Object { $_.Line }
Write-Output '=== ALK_DONE ==='
