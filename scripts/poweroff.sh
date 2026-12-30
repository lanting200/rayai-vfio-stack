#!/bin/bash
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
umask 077
if [[ ! -e qemu.pid ]] && ! systemctl is-active -q vfio541-work; then echo 'already off'; exit 0; fi
pid=$(cat qemu.pid)
[[ "$pid" =~ ^[0-9]+$ && $(readlink -f /proc/$pid/exe) == /usr/bin/qemu-system-x86_64 ]]
./qmp.py powerdown
for i in {1..120}; do
  if ! kill -0 "$pid" 2>/dev/null && ! systemctl is-active -q vfio541-work && [[ ! -e qemu.pid && ! -S qmp.sock && ! -S swtpm.sock ]]; then echo "$(date -Is) ACPI poweroff completed PID=$pid"; exit 0; fi
  sleep 1
done
echo 'Windows has not powered off. Use the Windows power menu and check the VM; no force quit was issued.' >&2; exit 1
