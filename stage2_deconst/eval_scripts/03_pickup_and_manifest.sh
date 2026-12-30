#!/usr/bin/env bash
# i3085 . 03_pickup_and_manifest.sh -- fetch guest screenshots (base64, 4000-char lines) into
# tasks/11/<cid>/screenshots/ and build screenshots/MANIFEST.md + screenshots/SHA256SUMS.
#
# usage:
#   bash 03_pickup_and_manifest.sh --cid i30xx [--timeout 420] [--outdir DIR] [--no-fetch]
#   bash 03_pickup_and_manifest.sh --manifest-only /var/lib/rayai/data/tasks/11/<cid>/screenshots
#
# What it fetches from the guest (C:\Users\rayai\Desktop\reports):
#   ul_final_*.png + ul_final_*.meta.txt (Way A, 01_guest_capture_ul.ps1), and for every label found
#   in the meta files the paired ul_report_<label>.json/.md if not already local.
# Way B host screendumps (ul_screen_*.png + .meta.txt) are already in <shots_dir> (02_host_qmp_screendump.sh
# writes them there) and are included automatically in the manifest.
#
# MANIFEST.md per screenshot: file/bytes/dim/sha256, capture method, round/label, total_score, grade,
# PASS/WARN/EXPOSED counts, >=8 deduction items from the 71/72 findings (all non-PASS first, padded with
# lowest-scoring PASS), diff vs the previous paired round, and the paired ul_report_*.json/*.md + sha256.
# SHA256SUMS covers every png/meta/report/manifest in the directory; the script self-verifies it.
set -uo pipefail

PKG="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
D=/var/lib/rayai/data/tasks/11
CID=""; TMO=420; OUTDIR_ARG=""; MANIFEST_ONLY=""; NO_FETCH=0

while [ $# -gt 0 ]; do
  case "$1" in
    --cid) CID="${2:-}"; shift 2 ;;
    --timeout) TMO="${2:-420}"; shift 2 ;;
    --outdir) OUTDIR_ARG="${2:-}"; shift 2 ;;
    --manifest-only) MANIFEST_ONLY="${2:-}"; shift 2 ;;
    --no-fetch) NO_FETCH=1; shift ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 64 ;;
  esac
done

if [ -n "$MANIFEST_ONLY" ]; then
  SHOTS="$MANIFEST_ONLY"
  TASKDIR="$(dirname "$SHOTS")"
elif [ -n "$CID" ]; then
  TASKDIR="$D/$CID"
  SHOTS="${OUTDIR_ARG:-$TASKDIR/screenshots}"
  mkdir -p "$SHOTS" "$TASKDIR/cmd-output"
else
  echo "usage: bash 03_pickup_and_manifest.sh --cid i30xx [--timeout 420] [--outdir DIR] [--no-fetch]" >&2
  echo "       bash 03_pickup_and_manifest.sh --manifest-only <screenshots_dir>" >&2
  exit 64
fi

if [ -z "$MANIFEST_ONLY" ] && [ "$NO_FETCH" = 0 ]; then
  [ -x "$PKG/winrm_ps1.sh" ] || { echo "PICKUP_FAIL=NO_WINRM_HELPER $PKG/winrm_ps1.sh"; exit 20; }
  PS1="$TASKDIR/cmd-output/_fetch_ul_png_i3085.ps1"
  cat > "$PS1" <<'PS'
$ErrorActionPreference='Continue'
$r='C:\Users\rayai\Desktop\reports'
$files=@()
$files += @(Get-ChildItem -Path $r -Filter 'ul_final_*.png' -ErrorAction SilentlyContinue | Sort-Object Name)
$files += @(Get-ChildItem -Path $r -Filter 'ul_final_*.meta.txt' -ErrorAction SilentlyContinue | Sort-Object Name)
$labels=@{}
foreach($m in @(Get-ChildItem -Path $r -Filter 'ul_final_*.meta.txt' -ErrorAction SilentlyContinue)){
  foreach($ln in @(Get-Content -LiteralPath $m.FullName -ErrorAction SilentlyContinue)){
    $s = $ln.TrimStart([char]0xFEFF)
    if($s -match '^label=(.+)$'){ $labels[$Matches[1].Trim()]=$true }
  }
}
foreach($l in @($labels.Keys)){
  foreach($ext in @('json','md')){
    $f = Join-Path $r ("ul_report_" + $l + "." + $ext)
    if(Test-Path -LiteralPath $f){ $files += @(Get-Item -LiteralPath $f) }
  }
}
$uniq=@(); $seen=@{}
foreach($f in $files){
  if($seen.ContainsKey($f.FullName)){ continue }
  $seen[$f.FullName]=$true; $uniq += $f
}
Write-Output ("FETCH_LIST=" + (($uniq | ForEach-Object { $_.Name }) -join ','))
foreach($f in $uniq){
  if(-not (Test-Path -LiteralPath $f.FullName)){ Write-Output ("MISSING " + $f.Name); continue }
  $b=[Convert]::ToBase64String([IO.File]::ReadAllBytes($f.FullName))
  Write-Output ("=== FILE " + $f.Name + " B64LEN=" + $b.Length + " ===")
  for($i=0;$i -lt $b.Length;$i+=4000){ Write-Output $b.Substring($i,[Math]::Min(4000,$b.Length-$i)) }
  Write-Output ("=== END " + $f.Name + " ===")
}
Write-Output '=== FETCH_UL_PNG_DONE ==='
PS

  TS="$(date +%Y%m%d_%H%M%S)"
  FETCH_OUT="$TASKDIR/cmd-output/pickup_fetch_${TS}.out"
  bash "$PKG/winrm_ps1.sh" "$PS1" "$FETCH_OUT" "$TMO" 90 150
  rc=$?
  echo "WINRM_FETCH_RC=$rc out=$FETCH_OUT"
  if ! grep -q 'FETCH_UL_PNG_DONE' "$FETCH_OUT" 2>/dev/null; then
    echo "PICKUP_FAIL=WINRM_FETCH (no FETCH_UL_PNG_DONE marker; see $FETCH_OUT)"
    exit 20
  fi
  python3 "$PKG/90_decode.py" "$FETCH_OUT" "$SHOTS"
  grep '^FETCH_LIST=\|^MISSING ' "$FETCH_OUT" || true
fi

python3 "$PKG/90_manifest.py" "$SHOTS" "$TASKDIR"
rc=$?
if [ "$rc" != "0" ]; then
  echo "PICKUP_FAIL=MANIFEST rc=$rc"
  exit "$rc"
fi
echo "PICKUP_OK shots_dir=$SHOTS manifest=$SHOTS/MANIFEST.md sums=$SHOTS/SHA256SUMS"
exit 0
