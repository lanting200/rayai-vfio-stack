$ErrorActionPreference='Continue'
$p='C:\Users\rayai\hv'
Write-Output ("TOOL=VMPCHECK_P1 T0=" + (Get-Date).ToString('HH:mm:ss') + " HOST=" + $env:COMPUTERNAME)
$os=Get-CimInstance Win32_OperatingSystem
Write-Output ("UPTIME_MIN=" + [int]((Get-Date)-$os.LastBootUpTime).TotalMinutes)
Write-Output '=== VMPCHECK_P1 ==='
$o5 = Join-Path $p 'i171_vmp.txt'
Remove-Item $o5 -ErrorAction SilentlyContinue
Start-Process -FilePath "$p\vmpcheck_p1.exe" -RedirectStandardOutput $o5 -Wait -NoNewWindow
Get-Content $o5 -ErrorAction SilentlyContinue
Write-Output '=== VMP_DONE ==='
