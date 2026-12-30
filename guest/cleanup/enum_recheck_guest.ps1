# enum_recheck_guest.ps1 - i1865 O-W1-D read-only recheck of Enum\SCSI (and Enum\IDE)
# Independent read-only code path from enum_cleanup_guest.ps1: query only, writes nothing.
$ErrorActionPreference = 'Continue'
$Key      = 'HKLM\SYSTEM\CurrentControlSet\Enum\SCSI'
$HitRegex = '(?i)(qemu|virtio|vmware|vbox|xen|vmw|virtual)'

Write-Output 'PLAN=i1865_O_W1_D_ENUM_SCSI_RECHECK'
Write-Output ("COMPUTER=" + $env:COMPUTERNAME)
Write-Output ("TS_UTC=" + (Get-Date).ToUniversalTime().ToString('o'))

$subs = @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Enum\SCSI' -ErrorAction SilentlyContinue | ForEach-Object { $_.PSChildName })
Write-Output ("SUBKEY_COUNT=" + $subs.Count)
foreach ($n in $subs) { Write-Output ("SUBKEY=" + $n) }
$hits = @($subs | Where-Object { $_ -match $HitRegex })
Write-Output ("HIT_COUNT=" + $hits.Count)
foreach ($h in $hits) { Write-Output ("HIT_SUBKEY=" + $h) }

$out = (& reg.exe query $Key /s 2>&1 | Out-String)
Write-Output '===SECTION:enum_scsi_full==='
Write-Output $out.TrimEnd()
Write-Output '===END:enum_scsi_full==='

$ide = (& reg.exe query 'HKLM\SYSTEM\CurrentControlSet\Enum\IDE' 2>&1 | Out-String)
Write-Output ("ENUM_IDE_RC=" + $LASTEXITCODE)
Write-Output ("ENUM_IDE_OUT=" + (($ide -replace '\s+', ' ').Trim()))
Write-Output 'RECHECK_DONE=1'
exit 0
