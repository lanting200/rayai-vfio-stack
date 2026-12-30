#!/usr/bin/env bash
# =============================================================================
# i540-materials / winrm_run_draft.sh   (DRAFT — NOT executed by i573)
# -----------------------------------------------------------------------------
# Host-side helper to run one .ps1 inside the Win11 guest over WinRM, same
# approach as i551/winrm_run.sh (evil-winrm inside /opt/kali-rootfs chroot,
# connecting to the host-side 127.0.0.1:5985 hostfwd).
#
# Usage:  ./winrm_run_draft.sh <ps1-file> [timeout_s]
#
# Prereqs (maintenance window):
#   - WinRM 5985 hostfwd must exist. NOTE (fact 582): it is NOT in the
#     run-win11.sh argv; it was added at runtime via the QEMU monitor
#     (hostfwd_add). After the guest is re-launched it must be re-added:
#       echo 'hostfwd_add net0 tcp:127.0.0.1:5985-:5985' | socat - UNIX-CONNECT:/home/win11-vm/monitor.sock
#     Check with:  echo 'info usernet' | socat - UNIX-CONNECT:/home/win11-vm/monitor.sock
#   - Credentials: rayai / Rayai2026 (from i551 precheck; verify before use).
#   - Do NOT expose 5985 publicly (hostfwd is 127.0.0.1 only).
# =============================================================================
set -euo pipefail
PS1="${1:?usage: $0 <ps1-file> [timeout_s]}"
TMO="${2:-300}"

B64=$(python3 -c 'import base64,sys; d=open(sys.argv[1],"rb").read().decode("utf-8"); print(base64.b64encode(d.encode("utf-16-le")).decode())' "$PS1")
printf 'powershell -NoProfile -ExecutionPolicy Bypass -EncodedCommand %s\n' "$B64" \
  | timeout -s KILL "$TMO" sudo chroot /opt/kali-rootfs evil-winrm -i 127.0.0.1 -u rayai -p Rayai2026 -n 2>&1
