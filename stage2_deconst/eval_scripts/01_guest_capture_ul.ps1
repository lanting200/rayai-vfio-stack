# i3085 . 01_guest_capture_ul.ps1 -- Way A (RECOMMENDED): in-guest screenshot of ul_detect while it is
# sitting at its "detection complete, press Enter to close" prompt (the prompt is printed right after
# the report .json/.md are written; ASCII-only script so it parses cleanly under Windows PowerShell 5.1).
#
# WHY an interactive desktop is required
#   CopyFromScreen needs an interactive window station (SessionId != 0, WinSta0\Default).
#   A WinRM (WSMan) PowerShell runs in a non-interactive service session -> CopyFromScreen fails or
#   produces a black image. Use one of:
#     * RDP to the guest: host 127.0.0.1:33389 -> guest 3389 (keep the RDP window connected+unlocked)
#     * console session shown by QEMU VGA/VNC (qemu log says "VNC server running on 127.0.0.1:5900";
#       only works if that console actually shows the Windows desktop -- verify on first use)
#     * the physical/VGA console
#   Run an ELEVATED (Administrator) PowerShell in that interactive session: full 72 items need admin.
#
# MODE A1 -- -Attach (simplest, recommended)
#   Elevated PowerShell on the interactive desktop:
#       cd C:\Users\rayai\Desktop
#       .\ul_detect.exe --label i30xx_final_1 --report reports\ul_report_i30xx_final_1.md --out reports\ul_report_i30xx_final_1.json
#       (NO --no-pause -> ul_detect waits at the Enter prompt)
#   When the prompt is on screen, in a SECOND elevated PowerShell on the SAME desktop run:
#       powershell -NoProfile -ExecutionPolicy Bypass -File <this>\01_guest_capture_ul.ps1 -Attach -Label i30xx_final_1
#   Then switch back to the ul_detect console window and press Enter to close it.
#
# MODE A2 -- -Launch (dual-process wrapper: launch -> wait for JSON -> capture -> try Enter)
#   Elevated PowerShell on the interactive desktop:
#       powershell -NoProfile -ExecutionPolicy Bypass -File <this>\01_guest_capture_ul.ps1 -Launch -Label i30xx_final_1
#   Optional: -ExtraArgs '--only-issues'  (keeps total+grade+deduction rows in one screen; JSON still has 72 items)
#             -NoEnter (do not try to send Enter)   -KillAfter (kill ul_detect after capture if still alive)
#
# OUTPUT (in -OutDir, default C:\Users\rayai\Desktop\reports):
#   ul_final_<yyyyMMdd_HHmmss>.png        full virtual-screen capture
#   ul_final_<yyyyMMdd_HHmmss>_win.png    (optional) crop of the ul_detect window if it could be found
#   ul_final_<yyyyMMdd_HHmmss>.meta.txt   key=value sidecar (label/report_json/total/grade/sha256/dim/...)
#   Console lines: CAPTURE_FILE= SIZE_BYTES= DIM= SHA256= META_FILE= REPORT_JSON= TOTAL= GRADE= NONPASS= CAPTURE_OK=1
#
# SECURITY: no credentials/pfx/keys are read or written. The screenshot may show the guest hostname and
# account name; keep as-is per owner decision (GitHub README use; file-level sha256 only).

param(
  [switch]$Attach,
  [switch]$Launch,
  [string]$Label    = "i30xx_final_1",
  [string]$OutDir   = "C:\Users\rayai\Desktop\reports",
  [string]$UlDir    = "C:\Users\rayai\Desktop",
  [string]$ExtraArgs = "",
  [int]$TimeoutSec  = 240,
  [int]$SettleMs    = 1500,
  [switch]$NoEnter,
  [switch]$KillAfter,
  [switch]$Force
)

$ErrorActionPreference = 'Stop'

$win32 = @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class I3085Win {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder sb, int n);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder sb, int n);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    public static string Title(IntPtr h) { var sb = new StringBuilder(512); GetWindowText(h, sb, sb.Capacity); return sb.ToString(); }
    public static IntPtr Find(uint[] pids, string[] keys) {
        IntPtr found = IntPtr.Zero;
        EnumWindows(delegate(IntPtr h, IntPtr l) {
            if (!IsWindowVisible(h)) return true;
            uint p; GetWindowThreadProcessId(h, out p);
            string t = Title(h);
            bool hit = false;
            if (pids != null) { foreach (uint x in pids) { if (x == p) { hit = true; } } }
            if (!hit && keys != null) { foreach (string k in keys) { if (k != null && k.Length > 0 && t.IndexOf(k, StringComparison.OrdinalIgnoreCase) >= 0) { hit = true; } } }
            if (hit) { found = h; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }
    public static int[] Rect(IntPtr h) { RECT r; if (!GetWindowRect(h, out r)) { return new int[]{0,0,0,0}; } return new int[]{r.L, r.T, r.R, r.B}; }
}
'@
if (-not ('I3085Win' -as [type])) { Add-Type -TypeDefinition $win32 -Language CSharp }

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

function Get-ReportInfo([string]$jsonPath) {
  $info = @{ ok = $false; total = ''; grade = ''; nonpass = ''; n = '' }
  if ($jsonPath -and (Test-Path -LiteralPath $jsonPath)) {
    try {
      $j = Get-Content -LiteralPath $jsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
      if ($j -and $j.scorecard) {
        $info.ok     = $true
        $info.total  = [string]$j.scorecard.total
        $info.grade  = [string]$j.scorecard.grade
        $np          = @($j.findings | Where-Object { $_.severity -ne 'PASS' })
        $info.nonpass = [string]$np.Count
        $info.n      = [string]@($j.findings).Count
      }
    } catch { }
  }
  return $info
}

function Write-Meta([string]$metaPath, [hashtable]$kv) {
  $lines = @()
  foreach ($k in ($kv.Keys | Sort-Object)) { $lines += ("{0}={1}" -f $k, $kv[$k]) }
  [IO.File]::WriteAllLines($metaPath, [string[]]$lines)   # UTF-8 without BOM
}

function Capture-FullScreen([string]$path) {
  $vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $vs.Width, $vs.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  try {
    $g.CopyFromScreen($vs.Left, $vs.Top, 0, 0, $bmp.Size)
  } finally {
    $g.Dispose()
  }
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $w = $bmp.Width; $h = $bmp.Height
  $bmp.Dispose()
  return @($w, $h)
}

function Capture-WindowCrop([IntPtr]$hwnd, [string]$fullPath, [string]$winPath, [int]$vsLeft, [int]$vsTop) {
  if ($hwnd -eq [IntPtr]::Zero) { return $false }
  $r = [I3085Win]::Rect($hwnd)
  $x = $r[0] - $vsLeft; $y = $r[1] - $vsTop; $w = $r[2] - $r[0]; $h = $r[3] - $r[1]
  if ($w -le 0 -or $h -le 0) { return $false }
  $src = [System.Drawing.Image]::FromFile($fullPath)
  try {
    if ($x -lt 0 -or $y -lt 0 -or ($x + $w) -gt $src.Width -or ($y + $h) -gt $src.Height) { return $false }
    $cl = New-Object System.Drawing.Rectangle -ArgumentList $x, $y, $w, $h
    $crop = $src.Clone($cl, $src.PixelFormat)
    try { $crop.Save($winPath, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $crop.Dispose() }
  } finally {
    $src.Dispose()
  }
  return $true
}

$ts       = Get-Date -Format 'yyyyMMdd_HHmmss'
$isAdmin  = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$sessId   = [Diagnostics.Process]::GetCurrentProcess().SessionId
$uat      = [Environment]::UserInteractive
$hostName = $env:COMPUTERNAME
$userName = $env:USERNAME

if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }

Write-Output ("I3085_CAPTURE START ts=$ts HOST=$hostName USER=$userName ISADMIN=$isAdmin SESSION=$sessId USERINTERACTIVE=$uat PSVER=" + $PSVersionTable.PSVersion.ToString())

if ((-not $uat) -or ($sessId -eq 0)) {
  if (-not $Force) {
    Write-Output ("CAPTURE_FAIL=NOT_INTERACTIVE_SESSION session=$sessId userInteractive=$uat (WinRM/service session cannot CopyFromScreen; run from an RDP/VNC/console desktop, or add -Force)")
    exit 2
  }
  Write-Output "WARN=NOT_INTERACTIVE_SESSION_FORCED"
}
if (-not $isAdmin) {
  if (-not $Force) {
    Write-Output "CAPTURE_FAIL=NOT_ADMIN (full 72 items need an elevated PowerShell; launch with 'Run as administrator')"
    exit 3
  }
  Write-Output "WARN=NOT_ADMIN_FORCED"
}

$jsonPath = Join-Path $OutDir ("ul_report_" + $Label + ".json")
$mdPath   = Join-Path $OutDir ("ul_report_" + $Label + ".md")
$hwnd     = [IntPtr]::Zero
$proc     = $null
$parsed   = $null

if ($Launch) {
  $exe = Join-Path $UlDir 'ul_detect.exe'
  if (-not (Test-Path -LiteralPath $exe)) { Write-Output ("CAPTURE_FAIL=UL_DETECT_NOT_FOUND " + $exe); exit 4 }
  if (Test-Path -LiteralPath $jsonPath) { Remove-Item -LiteralPath $jsonPath -Force }
  if (Test-Path -LiteralPath $mdPath)   { Remove-Item -LiteralPath $mdPath -Force }
  $a = @('--label', $Label, '--report', $mdPath, '--out', $jsonPath)
  if ($ExtraArgs.Trim().Length -gt 0) { $a += ($ExtraArgs.Trim() -split '\s+') }
  Write-Output ("LAUNCH_CMD=" + $exe + " " + ($a -join ' '))
  $proc = Start-Process -FilePath $exe -ArgumentList $a -WorkingDirectory $UlDir -PassThru

  $deadline = (Get-Date).AddSeconds($TimeoutSec)
  while ((Get-Date) -lt $deadline) {
    if (Test-Path -LiteralPath $jsonPath) {
      $inf = Get-ReportInfo $jsonPath
      if ($inf.ok) { $parsed = $inf; break }
    }
    if ($proc.HasExited) {
      $inf = Get-ReportInfo $jsonPath
      if ($inf.ok) { $parsed = $inf; break }
      Write-Output ("CAPTURE_FAIL=UL_DETECT_EXITED_BEFORE_REPORT exit=" + $proc.ExitCode)
      exit 5
    }
    Start-Sleep -Milliseconds 300
  }
  if (-not $parsed) { Write-Output ("CAPTURE_FAIL=REPORT_TIMEOUT " + $jsonPath + " after " + $TimeoutSec + "s"); exit 6 }
  Write-Output ("PROC pid=" + $proc.Id + " alive=" + (-not $proc.HasExited) + " total=" + $parsed.total + " grade=" + $parsed.grade)

  # let the "detection complete, press Enter to close" prompt render, then bring the window forward
  Start-Sleep -Milliseconds $SettleMs
  $hwnd = [I3085Win]::Find(@([uint32]$proc.Id), @('ul_detect', 'UnderLens'))
  if ($hwnd -eq [IntPtr]::Zero) { $hwnd = [I3085Win]::Find($null, @('ul_detect', 'UnderLens')) }
  if ($hwnd -ne [IntPtr]::Zero) {
    try {
      [I3085Win]::ShowWindow($hwnd, 3) | Out-Null   # SW_MAXIMIZE
      Start-Sleep -Milliseconds 500
      [I3085Win]::SetForegroundWindow($hwnd) | Out-Null
      Start-Sleep -Milliseconds 300
    } catch { }
    Write-Output ("WINDOW_FOUND title=" + [I3085Win]::Title($hwnd))
  } else {
    Write-Output "WINDOW_FOUND=NO (full-screen capture is still valid if the ul_detect console is visible)"
  }
} else {
  # Attach mode: ul_detect is already waiting at the Enter prompt
  if ((-not (Test-Path -LiteralPath $jsonPath)) -or (-not ((Get-ReportInfo $jsonPath).ok))) {
    $cand = Get-ChildItem -Path $OutDir -Filter 'ul_report_*.json' -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($cand) {
      $jsonPath = $cand.FullName
      $mdPath   = [IO.Path]::ChangeExtension($jsonPath, '.md')
      Write-Output ("ATTACH_USING_LATEST_REPORT=" + $cand.Name)
    }
  }
  $hwnd = [I3085Win]::Find($null, @('ul_detect', 'UnderLens'))
  if ($hwnd -ne [IntPtr]::Zero) { Write-Output ("WINDOW_FOUND title=" + [I3085Win]::Title($hwnd)) } else { Write-Output "WINDOW_FOUND=NO" }
}

$vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
$pngPath = Join-Path $OutDir ("ul_final_" + $ts + ".png")
$winPath = Join-Path $OutDir ("ul_final_" + $ts + "_win.png")

try {
  $dims = Capture-FullScreen $pngPath
} catch {
  Write-Output ("CAPTURE_FAIL=COPYFROMSCREEN " + $_.Exception.Message)
  exit 7
}

$winSaved = $false
if ($hwnd -ne [IntPtr]::Zero) {
  try { $winSaved = Capture-WindowCrop $hwnd $pngPath $winPath $vs.Left $vs.Top } catch { $winSaved = $false }
}

$fi  = Get-Item -LiteralPath $pngPath
$sha = (Get-FileHash -LiteralPath $pngPath -Algorithm SHA256).Hash.ToLower()
$inf = Get-ReportInfo $jsonPath
if ((-not $inf.ok) -and $parsed) { $inf = $parsed }

$modeName = 'Attach'; if ($Launch) { $modeName = 'Launch' }
$meta = @{
  kind            = 'ul_final_wayA'
  method          = 'WayA_CopyFromScreen'
  mode            = $modeName
  captured_at     = (Get-Date).ToString('o')
  host            = $hostName
  user            = $userName
  session         = [string]$sessId
  label           = $Label
  report_json     = [IO.Path]::GetFileName($jsonPath)
  report_md       = [IO.Path]::GetFileName($mdPath)
  total           = [string]$inf.total
  grade           = [string]$inf.grade
  nonpass_count   = [string]$inf.nonpass
  findings_count  = [string]$inf.n
  dim             = ("" + $dims[0] + "x" + $dims[1])
  sha256          = $sha
  bytes           = [string]$fi.Length
  window_crop     = $(if ($winSaved) { [IO.Path]::GetFileName($winPath) } else { '' })
}
$metaPath = Join-Path $OutDir ("ul_final_" + $ts + ".meta.txt")
Write-Meta $metaPath $meta

Write-Output ("CAPTURE_FILE=" + $pngPath)
Write-Output ("SIZE_BYTES=" + $fi.Length)
Write-Output ("DIM=" + $dims[0] + "x" + $dims[1])
Write-Output ("SHA256=" + $sha)
if ($winSaved) {
  Write-Output ("WINDOW_CROP_FILE=" + $winPath)
  Write-Output ("WINDOW_CROP_SHA256=" + (Get-FileHash -LiteralPath $winPath -Algorithm SHA256).Hash.ToLower())
}
Write-Output ("META_FILE=" + $metaPath)
Write-Output ("REPORT_JSON=" + $jsonPath)
Write-Output ("TOTAL=" + $inf.total + " GRADE=" + $inf.grade + " NONPASS=" + $inf.nonpass + " FINDINGS=" + $inf.n)

if ($Launch -and $proc -and (-not $proc.HasExited) -and (-not $NoEnter)) {
  $sent = $false
  try {
    $wsh = New-Object -ComObject WScript.Shell
    if ($hwnd -ne [IntPtr]::Zero) {
      $t = [I3085Win]::Title($hwnd)
      if ($t.Length -gt 0) { if ($wsh.AppActivate($t)) { $sent = $true } }
    }
    if (-not $sent) { if ($wsh.AppActivate($proc.Id)) { $sent = $true } }
    if ($sent) {
      Start-Sleep -Milliseconds 500
      $wsh.SendKeys('{ENTER}')
      Start-Sleep -Seconds 3
    }
  } catch { }
  Write-Output ("ENTER_SENT=" + $sent + " alive_after=" + (-not $proc.HasExited))
  if ((-not $proc.HasExited) -and $KillAfter) {
    try { $proc.Kill(); Write-Output "KILLED_AFTER_CAPTURE=1" } catch { }
  }
  if (-not $proc.HasExited) {
    Write-Output "PROC_STILL_ALIVE=1 (press Enter in the ul_detect console window to close it)"
  }
}

Write-Output "CAPTURE_OK=1"
exit 0
