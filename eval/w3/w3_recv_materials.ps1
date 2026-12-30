# w3_recv_materials.ps1 — i2882 guest-side big-material receiver (host -> guest push)
# -----------------------------------------------------------------------------
# Started in the guest by the W3 window executor (step 11c) and fed over the
# runtime-added slirp hostfwd (QMP human-monitor-command hostfwd_add) — the
# B-tier run.sh (e8eb5cf5) keeps netdev restrict=on, so the guest cannot reach
# 10.0.2.2; hostfwd_add is the only QMP-only runtime channel that needs no
# run.sh change (no hotpluggable bus exists on this q35 topology: ide bus has no
# hotplug handler, pcie.0 has none, gpuport has hotplug=off, no USB controller).
#
# Protocol (one connection per file):
#   host -> "PUT <name> <length>\n" followed by <length> raw bytes
#   guest -> "OK <sha256>\n" | "ERR <msg>\n"
# Files land in C:\i540\materials\<name>; a status log is written to
# C:\i540\w3\mat_recv_status.txt (host re-reads it via WinRM).
#
# Fail-closed: the host side verifies each returned sha256 against the pinned
# sha256 and only then proceeds to enable_hyperv / WSL prep.
# -----------------------------------------------------------------------------
param(
    [int]$Port = 18080,
    [string]$OutDir = 'C:\i540\materials',
    [string]$StatusFile = 'C:\i540\w3\mat_recv_status.txt',
    [int]$ExpectFiles = 3,
    [int]$IdleSeconds = 900
)

$ErrorActionPreference = 'Continue'
function L($m) {
    try { Add-Content -LiteralPath $StatusFile -Value $m -Encoding UTF8 } catch { }
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $StatusFile) | Out-Null
Remove-Item -LiteralPath $StatusFile -Force -ErrorAction SilentlyContinue

$listener = $null
try {
    $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Any, $Port)
    $listener.Start()
    L ("RECV_LISTENING port=$Port ts=" + (Get-Date -Format o))
} catch {
    L ("RECV_LISTEN_FAIL " + $_.Exception.Message)
    exit 1
}

function ReadByteLine($stream) {
    $sb = New-Object System.Text.StringBuilder
    $b = New-Object byte[] 1
    while ($true) {
        $n = $stream.Read($b, 0, 1)
        if ($n -le 0) { return $null }
        if ($b[0] -eq 10) { break }
        if ($b[0] -ne 13) { [void]$sb.Append([char]$b[0]) }
        if ($sb.Length -gt 512) { return $null }
    }
    return $sb.ToString()
}

$done = 0
$deadline = (Get-Date).AddSeconds($IdleSeconds)
try {
    while ($done -lt $ExpectFiles -and (Get-Date) -lt $deadline) {
        if (-not $listener.Pending()) { Start-Sleep -Milliseconds 200; continue }
        $client = $listener.AcceptTcpClient()
        $st = $client.GetStream()
        try { $st.ReadTimeout = 600000 } catch { }
        try {
            $hdr = ReadByteLine $st
            if (-not $hdr) { L 'RECV_BAD_HDR empty'; continue }
            $parts = $hdr.Split(' ')
            if ($parts.Length -ne 3 -or $parts[0] -ne 'PUT') { L ("RECV_BAD_HDR " + $hdr); continue }
            $name = $parts[1]
            if ($name -match '[\\/:*?"<>|]') { L ("RECV_BAD_NAME " + $name); continue }
            $len = [int64]$parts[2]
            $dst = Join-Path $OutDir $name
            $tmp = $dst + '.part'
            $fs = [System.IO.File]::Create($tmp)
            $buf = New-Object byte[] 1048576
            $rem = $len
            while ($rem -gt 0) {
                $want = [int][Math]::Min([int64]$buf.Length, $rem)
                $r = $st.Read($buf, 0, $want)
                if ($r -le 0) { throw ('short read rem=' + $rem) }
                $fs.Write($buf, 0, $r)
                $rem -= $r
            }
            $fs.Flush(); $fs.Close()
            $h = (Get-FileHash -Algorithm SHA256 -LiteralPath $tmp).Hash.ToLower()
            $sz = (Get-Item -LiteralPath $tmp).Length
            Move-Item -LiteralPath $tmp -Destination $dst -Force
            L ("RECV_FILE=$name|bytes=$sz|sha256=$h")
            $done += 1
            $deadline = (Get-Date).AddSeconds($IdleSeconds)
            $resp = [System.Text.Encoding]::ASCII.GetBytes("OK $h`n")
            $st.Write($resp, 0, $resp.Length)
            $st.Flush()
        } catch {
            try { L ("RECV_ERR " + $_.Exception.Message) } catch { }
            try {
                $resp = [System.Text.Encoding]::ASCII.GetBytes("ERR " + $_.Exception.Message + "`n")
                $st.Write($resp, 0, $resp.Length); $st.Flush()
            } catch { }
        } finally {
            try { $st.Close() } catch { }
            try { $client.Close() } catch { }
        }
    }
} catch {
    L ("RECV_LOOP_ERR " + $_.Exception.Message)
} finally {
    try { $listener.Stop() } catch { }
}
L ("RECV_DONE count=$done")
exit 0
