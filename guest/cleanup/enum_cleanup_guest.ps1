# enum_cleanup_guest.ps1 - i1865 / O-W1-D 收尾实施 (owner approved, hint 1864 #1)
# Goal: eliminate al-khaser "Enum\IDE and Enum\SCSI entries for VM strings" BAD
#   caused by a stale top-level subkey under HKLM\SYSTEM\CurrentControlSet\Enum\SCSI
#   whose name matches qemu|virtio|vmware|vbox|xen|vmw|virtual
# Safety:
#   - Step 1: read-only PRE snapshot of Enum\SCSI top-level subkey names.
#   - Step 2: reg export the WHOLE Enum\SCSI tree to a backup file FIRST; compute
#             bytes + sha256; if export fails or backup is empty -> abort, delete NOTHING.
#   - Step 3: delete ONLY top-level subkeys whose NAME matches the VM-word regex.
#             Non-matching keys (Samsung SSD 870 EVO 1TB / ASUS DVD-ROM) are untouched.
#   - Step 4: reg query verify (top-level list + full tree + Enum\IDE absent).
# Idempotent: if 0 matches -> ALREADY_CLEAN=1 and no deletion.
$ErrorActionPreference = 'Continue'
$Key      = 'HKLM\SYSTEM\CurrentControlSet\Enum\SCSI'
$EvDir    = 'C:\Users\rayai\hv\evidence'
$Backup   = Join-Path $EvDir 'enum_scsi_backup.reg'
$HitRegex = '(?i)(qemu|virtio|vmware|vbox|xen|vmw|virtual)'

function Get-ScsiSubNames {
  $r = @(Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Enum\SCSI' -ErrorAction SilentlyContinue)
  return @($r | ForEach-Object { $_.PSChildName })
}

Write-Output 'PLAN=i1865_O_W1_D_ENUM_SCSI_CLEANUP'
Write-Output ("COMPUTER=" + $env:COMPUTERNAME)
Write-Output ("TS_UTC=" + (Get-Date).ToUniversalTime().ToString('o'))

# --- 1) PRE snapshot (read-only) ---
$pre = @(Get-ScsiSubNames)
Write-Output ("PRE_SUBKEY_COUNT=" + $pre.Count)
foreach ($n in $pre) { Write-Output ("PRE_SUBKEY=" + $n) }

$hits = @($pre | Where-Object { $_ -match $HitRegex })
Write-Output ("HIT_COUNT=" + $hits.Count)
foreach ($h in $hits) { Write-Output ("HIT_SUBKEY=" + $h) }

if ($hits.Count -eq 0) {
  Write-Output 'ALREADY_CLEAN=1'
  Write-Output 'CLEANUP_RC=0'
  exit 0
}

# --- 2) export FULL Enum\SCSI tree BEFORE any delete (fail-closed) ---
New-Item -ItemType Directory -Force -Path $EvDir | Out-Null
if (Test-Path -LiteralPath $Backup) {
  $ts = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
  $old = $Backup + '.prev-' + $ts
  Move-Item -LiteralPath $Backup -Destination $old -Force
  Write-Output ("BACKUP_ROTATED=" + $old)
}
& reg.exe export $Key $Backup /y | Out-Null
$expRc = $LASTEXITCODE
Write-Output ("BACKUP_EXPORT_RC=" + $expRc)
if (-not (Test-Path -LiteralPath $Backup)) {
  Write-Output 'BACKUP_MISSING=1'
  Write-Output 'CLEANUP_RC=20'
  exit 20
}
$bi = Get-Item -LiteralPath $Backup
$bsha = (Get-FileHash -Algorithm SHA256 -LiteralPath $Backup).Hash.ToLower()
Write-Output ("BACKUP_PATH=" + $Backup)
Write-Output ("BACKUP_BYTES=" + $bi.Length)
Write-Output ("BACKUP_SHA256=" + $bsha)
if ($expRc -ne 0 -or $bi.Length -le 0) {
  Write-Output 'BACKUP_INVALID=1'
  Write-Output 'CLEANUP_RC=20'
  exit 20
}

# --- 3) delete ONLY matched top-level stale subkeys ---
$delBad = 0
foreach ($h in $hits) {
  $full = $Key + '\' + $h
  & reg.exe delete $full /f | Out-Null
  $rc = $LASTEXITCODE
  Write-Output ("DELETE_RC=" + $rc + " KEY=" + $h)
  if ($rc -ne 0) { $delBad = 1 }
}

# --- 4) POST verify (read-only) ---
$post = @(Get-ScsiSubNames)
Write-Output ("POST_SUBKEY_COUNT=" + $post.Count)
foreach ($n in $post) { Write-Output ("POST_SUBKEY=" + $n) }
$postHits = @($post | Where-Object { $_ -match $HitRegex })
Write-Output ("POST_HIT_COUNT=" + $postHits.Count)
Write-Output ("POST_HITS=" + ($postHits -join ';'))
$q = (& reg.exe query $Key 2>&1 | Out-String)
Write-Output '===SECTION:post_reg_query_top==='
Write-Output $q.TrimEnd()
Write-Output '===END:post_reg_query_top==='
$ide = (& reg.exe query 'HKLM\SYSTEM\CurrentControlSet\Enum\IDE' 2>&1 | Out-String)
$ideRc = $LASTEXITCODE
Write-Output ("ENUM_IDE_RC=" + $ideRc)
Write-Output ("ENUM_IDE_OUT=" + (($ide -replace '\s+', ' ').Trim()))

if ($delBad -eq 0 -and $postHits.Count -eq 0) {
  Write-Output 'CLEANUP_RC=0'
  exit 0
}
Write-Output 'CLEANUP_RC=20'
exit 20
