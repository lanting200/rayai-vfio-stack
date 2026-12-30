$ErrorActionPreference='Continue'
Write-Output ("TOOL=NOHV33 T0=" + (Get-Date).ToString('HH:mm:ss') + " HOST=" + $env:COMPUTERNAME)
$os=Get-CimInstance Win32_OperatingSystem
Write-Output ("UPTIME_MIN=" + [int]((Get-Date)-$os.LastBootUpTime).TotalMinutes)
Write-Output '=== NOHV33 ==='
& sc.exe stop nohv33 | Out-Null
Start-Sleep -Seconds 2
& sc.exe start nohv33 | Out-Null
Start-Sleep -Seconds 12
sc.exe query nohv33 | Select-String 'STATE'
$c = Get-Content 'C:\Users\rayai\nohv_res.txt' -ErrorAction SilentlyContinue
Write-Output ("NOHV COUNT=" + $c.Count + " PASS=" + ($c | Select-String '^PASS').Count + " FAIL=" + ($c | Select-String '^FAIL').Count + " SKIP=" + ($c | Select-String '^SKIP').Count)
$c | Select-String '^FAIL|^SKIP' | ForEach-Object { $_.Line }
Write-Output '--- tail raw ---'
$c | Select-Object -Last 12 | ForEach-Object { Write-Output $_ }
Write-Output '=== NOHV_DONE ==='
