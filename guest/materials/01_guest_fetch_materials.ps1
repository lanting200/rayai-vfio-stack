# =============================================================================
# i540-materials / 01_guest_fetch_materials.ps1   (DRAFT — NOT executed by i573)
# -----------------------------------------------------------------------------
# Run INSIDE the Win11 guest (elevated PowerShell, maintenance window).
# Pulls the 5 offline materials from the host loopback HTTP server
# (00_host_serve_materials.sh) through the QEMU SLIRP host alias 10.0.2.2
# and verifies size + SHA256 in the guest before use.
#
# Prereqs on host:  ./00_host_serve_materials.sh 8123
# Usage in guest:
#   powershell -NoProfile -ExecutionPolicy Bypass -File C:\i540\01_guest_fetch_materials.ps1
# =============================================================================
param(
    [string]$Base = 'http://10.0.2.2:8123',
    [string]$Dest = 'C:\i540\materials'
)

$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $Dest | Out-Null

# name, size(bytes), sha256
$items = @(
    @{ Name = 'wsl.3.0.5.0.x64.msi';                     Size = 367788032; Sha256 = '2313efc5873e3f8552f42e77f950fabd913c0289078fa89d2100f3421a525eaa' },
    @{ Name = 'ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz'; Size = 356739129; Sha256 = '8251e27ffff381a4af5f41dcb94d867de3e0d9774a9241908ab34555d99315ea' },
    @{ Name = 'cpu-z_2.12-en.zip';                        Size = 3683525;   Sha256 = 'd90f51777a346b70e128e2d7e2e749589df312b0f13f1ca6da98e0209106b9dc' },
    @{ Name = 'Coreinfo.zip';                             Size = 3182276;   Sha256 = 'da7d48956d66cfc2ac3766c30e7f46209cdc5824eb25b1bbd4cb10f124b2d7a4' },
    @{ Name = 'wsl_update_x64.msi';                       Size = 17104896;  Sha256 = '4d09c776c8d45f70a202281d18e19be1118f53159b0c217a5274a31ce18525fe' }
)

foreach ($it in $items) {
    $out = Join-Path $Dest $it.Name
    if (Test-Path $out) {
        $h0 = (Get-FileHash -Algorithm SHA256 -Path $out).Hash.ToLower()
        $s0 = (Get-Item $out).Length
        if ($h0 -eq $it.Sha256 -and $s0 -eq $it.Size) {
            Write-Output ("SKIP_OK  {0}  size={1}  sha256={2}" -f $it.Name, $s0, $h0)
            continue
        }
        Remove-Item $out -Force
    }
    $url = ($Base.TrimEnd('/') + '/' + $it.Name)
    Write-Output ("FETCH    {0}  <- {1}" -f $it.Name, $url)
    # curl.exe ships with Win11 (System32) and streams large files to disk
    & curl.exe -sS -L --fail --retry 2 -o $out $url
    if ($LASTEXITCODE -ne 0) {
        # fallback: .NET WebClient (streams to disk, works in PS 5.1)
        $wc = New-Object System.Net.WebClient
        $wc.DownloadFile($url, $out)
    }
    $s = (Get-Item $out).Length
    $h = (Get-FileHash -Algorithm SHA256 -Path $out).Hash.ToLower()
    if ($s -ne $it.Size) { throw ("SIZE MISMATCH {0}: got {1}, expected {2}" -f $it.Name, $s, $it.Size) }
    if ($h -ne $it.Sha256) { throw ("SHA256 MISMATCH {0}: got {1}, expected {2}" -f $it.Name, $h, $it.Sha256) }
    Write-Output ("OK       {0}  size={1}  sha256={2}" -f $it.Name, $s, $h)
}

Write-Output ("FETCH_DONE  dest={0}  freeGB={1:N2}" -f $Dest, ((Get-PSDrive C).Free / 1GB))
