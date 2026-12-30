$ErrorActionPreference='Continue'
$p='C:\Users\rayai\hv'
$eofFile = Join-Path $env:TEMP 'w1_eof.txt'
if (-not (Test-Path -LiteralPath $eofFile)) { [System.IO.File]::WriteAllBytes($eofFile, [byte[]]@()) }
Write-Output ("TOOL=PAFISH64 T0=" + (Get-Date).ToString('HH:mm:ss') + " HOST=" + $env:COMPUTERNAME)
$os=Get-CimInstance Win32_OperatingSystem
Write-Output ("UPTIME_MIN=" + [int]((Get-Date)-$os.LastBootUpTime).TotalMinutes)
Write-Output '=== PAFISH64 ==='
$o3 = Join-Path $p 'i171_pafish.txt'
Remove-Item $o3 -ErrorAction SilentlyContinue
Start-Process -FilePath "$p\pafish64.exe" -RedirectStandardInput $eofFile -RedirectStandardOutput $o3 -RedirectStandardError (Join-Path $p 'i171_pafish_err.txt') -Wait -NoNewWindow
$c3 = Get-Content $o3 -ErrorAction SilentlyContinue
Write-Output ("PAFISH_LINES=" + $c3.Count + " OK=" + ($c3 | Select-String '\.\.\. OK').Count + " TRACED=" + ($c3 | Select-String 'traced').Count + " FAIL=" + ($c3 | Select-String 'FAIL').Count)
$c3 | Select-String 'rdtsc|FAIL|detected' | ForEach-Object { $_.Line }
Write-Output '=== PAFISH_RAW_BEGIN ==='
foreach ($ln in @($c3)) { Write-Output ("PAFRAW=" + $ln) }
Write-Output ("PAFISH_RAW_LINES=" + @($c3).Count)
Write-Output '=== PAFISH_DONE ==='
