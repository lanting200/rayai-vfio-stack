#!/usr/bin/env bash
# =============================================================================
# i540-materials / 00_host_serve_materials.sh   (DRAFT — NOT executed by i573)
# -----------------------------------------------------------------------------
# Host-side loopback HTTP server used to get the offline materials into the
# Win11 guest without internet.
#
# Why this works: the running Win11 VM (pid 6605) uses QEMU user-mode networking
#   -netdev user,id=net0,hostfwd=tcp:127.0.0.1:33389-:3389
# In QEMU SLIRP the guest's default gateway 10.0.2.2 is the host alias and any
# connection to 10.0.2.2:PORT is forwarded to the host's 127.0.0.1:PORT.
# So binding to 127.0.0.1 only is enough for the guest (10.0.2.15) to reach it,
# and NOTHING is exposed to the public network.
#
# Usage (maintenance window only):
#   ./00_host_serve_materials.sh [port]        # default 8123
#   # guest side: see 01_guest_fetch_materials.ps1
#   # stop with Ctrl+C after the transfer; verify with: ss -ltnp | grep 8123
# =============================================================================
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT="${1:-8123}"

echo "[i540] serving $DIR"
echo "[i540] host URL   : http://127.0.0.1:${PORT}/"
echo "[i540] guest URL  : http://10.0.2.2:${PORT}/  (QEMU SLIRP host alias)"
echo "[i540] loopback only (bind 127.0.0.1) -> not reachable from public network"
exec python3 -m http.server "${PORT}" --bind 127.0.0.1 --directory "${DIR}"
