# enum_fetch_backup_guest.ps1 - i1865 read-only fetch of the reg-export backup (base64 chunks)
$ErrorActionPreference = 'Continue'
$Backup = 'C:\Users\rayai\hv\evidence\enum_scsi_backup.reg'
$Chunk  = 4000

Write-Output 'PLAN=i1865_FETCH_ENUM_SCSI_BACKUP'
if (-not (Test-Path -LiteralPath $Backup)) {
  Write-Output 'BACKUP_PRESENT=0'
  exit 3
}
$bytes = [System.IO.File]::ReadAllBytes($Backup)
$sha = (Get-FileHash -Algorithm SHA256 -LiteralPath $Backup).Hash.ToLower()
Write-Output 'BACKUP_PRESENT=1'
Write-Output ("BACKUP_BYTES=" + $bytes.Length)
Write-Output ("BACKUP_SHA256=" + $sha)
$b64 = [Convert]::ToBase64String($bytes)
$n = [int][Math]::Ceiling($b64.Length / $Chunk)
for ($i = 0; $i -lt $n; $i++) {
  $start = $i * $Chunk
  $len = [Math]::Min($Chunk, $b64.Length - $start)
  Write-Output ("B64CHUNK:" + $i + ":" + $b64.Substring($start, $len))
}
Write-Output ("B64CHUNKS=" + $n)
Write-Output ("B64LEN=" + $b64.Length)
exit 0
