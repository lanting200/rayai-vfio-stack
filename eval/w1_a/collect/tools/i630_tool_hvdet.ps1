$ErrorActionPreference='Continue'
$p='C:\Users\rayai\hv'
Write-Output ("TOOL=HVDET64 T0=" + (Get-Date).ToString('HH:mm:ss') + " HOST=" + $env:COMPUTERNAME)
$os=Get-CimInstance Win32_OperatingSystem
Write-Output ("UPTIME_MIN=" + [int]((Get-Date)-$os.LastBootUpTime).TotalMinutes)
Write-Output '=== HVDET64 ==='
$o4 = Join-Path $p 'i171_hvdet.txt'
Remove-Item $o4 -ErrorAction SilentlyContinue
Start-Process -FilePath "$p\hvdet64.exe" -RedirectStandardInput NUL -RedirectStandardOutput $o4 -RedirectStandardError (Join-Path $p 'i171_hvdet_err.txt') -Wait -NoNewWindow
Get-Content $o4 -ErrorAction SilentlyContinue | Select-String 'Checking|Passed|Detected' | ForEach-Object { $_.Line }
Write-Output '=== HVDET_DONE ==='
