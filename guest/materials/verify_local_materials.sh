#!/usr/bin/env bash
# =============================================================================
# i540-materials / verify_local_materials.sh
# -----------------------------------------------------------------------------
# Host-side (read-only) verification of the 5 offline materials.
# Checks file presence, byte size and SHA256 against the expected values.
# Run:  ./verify_local_materials.sh
# =============================================================================
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

declare -A SIZE=(
  [Coreinfo.zip]=3182276
  [cpu-z_2.12-en.zip]=3683525
  [ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz]=356739129
  [wsl.3.0.5.0.x64.msi]=367788032
  [wsl_update_x64.msi]=17104896
)
declare -A SHA=(
  [Coreinfo.zip]=da7d48956d66cfc2ac3766c30e7f46209cdc5824eb25b1bbd4cb10f124b2d7a4
  [cpu-z_2.12-en.zip]=d90f51777a346b70e128e2d7e2e749589df312b0f13f1ca6da98e0209106b9dc
  [ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz]=8251e27ffff381a4af5f41dcb94d867de3e0d9774a9241908ab34555d99315ea
  [wsl.3.0.5.0.x64.msi]=2313efc5873e3f8552f42e77f950fabd913c0289078fa89d2100f3421a525eaa
  [wsl_update_x64.msi]=4d09c776c8d45f70a202281d18e19be1118f53159b0c217a5274a31ce18525fe
)

rc=0
for f in Coreinfo.zip cpu-z_2.12-en.zip ubuntu-noble-wsl-amd64-wsl.rootfs.tar.gz wsl.3.0.5.0.x64.msi wsl_update_x64.msi; do
  if [[ ! -f "$f" ]]; then echo "MISSING  $f"; rc=1; continue; fi
  s=$(stat -c '%s' "$f")
  h=$(sha256sum "$f" | awk '{print $1}')
  if [[ "$s" == "${SIZE[$f]}" && "$h" == "${SHA[$f]}" ]]; then
    echo "OK       $f  size=$s  sha256=$h"
  else
    echo "FAIL     $f  size=$s (want ${SIZE[$f]})  sha256=$h (want ${SHA[$f]})"; rc=1
  fi
done
if [[ $rc -eq 0 ]]; then echo "ALL_5_MATERIALS_VERIFIED"; else echo "VERIFY_FAILED"; fi
exit $rc
