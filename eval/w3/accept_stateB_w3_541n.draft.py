#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""accept_stateB_w3_541n.py — State B (W3 Phase 2 B档 / 嵌套档) evidence evaluator (DRAFT, i1834).

Derived verbatim from i1815/drafts/eval_stateA_541n_w1r2_a1.py (sha256
0c6264d3a642628bb907fc663330a456c2993afd0c8ea86423ea8d1f5065486f, 1293L);
the A-tier evaluator file is NOT modified.  B-tier flips the 8 vmx literals to
the +vmx side (hint 1813 O-W1-1 分态口径: A档 -vmx / B档 +vmx), adds the
WSL2 / Hyper-V nested hard gates, and makes the 5 anti-detection tools
RECORD-ONLY (hint 1437: B档 5 工具永不设门限).

Reads an evidence directory laid out per W3 executor contract
(W3_B_WINDOW_EXECUTOR_DRAFT.md §4):
  preflight/step0_541n.txt               (collector --phase pre, Step0 11 items)
  preflight/residual_step0_541n.txt      (collector --phase post)
  host_invariants.txt                    (B format: RUN_SH_SHA_WORK/QEMU_BIN_SHA_WORK/NESTED_PARAM/NOHV_*)
  gate_proc.json                         (QEMU 10.2.1 + cmdline, +vmx required, -vmx forbidden)
  nested/StateB_pre/vmx/*.txt            (cpuid_probe/systeminfo/win32_processor/coreinfo_vmx/cpuz_report)
  wsl2/probe_wsl.txt                     (guest_probe -Mode wsl)
  nested/StateB_hyperv/probe_hyperv.txt  (guest_probe -Mode hyperv)
  nested/StateB_hyperv/kvm_stats.txt     (QMP query-stats nested_run_total/is output)
  gpu/status_*.txt + gpu/cuda_*.txt      (guest-check status/cuda)
  five_tool/StateB_*.out                 (RECORD-ONLY, never FAIL)

Hard gates (B档): VMX visible (8 flipped +vmx 期望) / WSL2 跑通 / Hyper-V
nested COM1+nested_run_total>0 / GPU 4x10de Code0+nvidia-smi rc=0+CUDA.
Missing B fixtures/fields -> fail-closed rc!=0 (TBD rc=4 when evidence
absent, FAIL rc=1 when partial).  Exit codes same as A: 0=PASS, 1=FAIL,
3=EV_DIR_MISSING, 4=WARN/TBD (non-strict), 5=CLI/argparse usage error.
"""
from __future__ import annotations

import argparse
import datetime
import json
import os
import re
import struct
import sys

# ---------------------------------------------------------------- constants
RC_PASS = 0
RC_FAIL = 1
RC_EV_MISSING = 3
RC_TBD = 4
RC_CLI = 5


class _CLIParser(argparse.ArgumentParser):
    """argparse usage errors exit with RC_CLI (5), not argparse's default 2.

    v1 returned rc=2 for both CLI errors and WARN/TBD overall (ambiguous);
    v2 keeps TBD/WARN at 4 and CLI errors at 5.
    """

    def error(self, message):
        self.print_usage(sys.stderr)
        self.exit(RC_CLI, "%s: error: %s\n" % (self.prog, message))


def rc_for(overall):
    if overall == "PASS":
        return RC_PASS
    if overall == "FAIL":
        return RC_FAIL
    return RC_TBD


BRAND_DEFAULT = "Intel(R) Core(TM) i7-5775C CPU @ 3.30GHz"
SIG_PRE_C1 = 0x000306D2
SIG_POST_C1 = 0x00040671
ALLOWED_SIGS = {SIG_PRE_C1, SIG_POST_C1}
ALLOWED_DECODED = {(6, 61, 2), (6, 71, 1)}
TIER_CANONICAL = "W3_PHASE2_B"
QEMU_VERSION_NEEDLE = "10.2.1"
QEMU_SHA_PIN = "0d87c85c1048193d224f8ae51b108fda7451ee7d702f3167e421eb357d8061ed"
# i1834 W3 B档 anchors (read-only pins)
B_ANCHOR_RUNSH_SHA = "e8eb5cf5bf7f673c2fc6b9baad89ed107c87db5a27a59b7a9e8ff5e641c88ca4"  # i1825 run.sh.w3_b_tier.draft (168L)
B_ANCHOR_A_RUNSH_SHA = "508485f5f3f3e31eb79e2a54da68375f4808a887ef91807437da20ddf1699238"  # i1814 run.sh.w1_qemubin (154L)
B_QEMU_SHA_PIN = "1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3"  # i1814 private qemu 10.2.1
B_HYPERV_ISO_SHA = "44de5526b5d5cb66f5f4b29ccaab8bd6b0b494d8bb85b229e63553538e35cd11"  # alpine-virt-3.25.1-x86_64-serial.iso
B_VMX_TOKEN_REQUIRED = "+vmx"
B_VMX_TOKEN_FORBIDDEN = "-vmx"
GATE_NAME = "win11-vfio541"
GATE_MACHINE_PREFIX = "pc-q35-10.2"
GATE_SMP = "8,sockets=1,cores=4,threads=2"
GATE_DISK_RE = re.compile(r"/root/vfio541-(?:native|work-[0-9][0-9-]*)/system\.qcow2")
GATE_MAX_BASIC_LEAF = 0xD
VFIO_DEVS = {"2184", "1AEB", "1AEC", "1AED"}
GPU_4_DEVS = {"2184", "1AEB", "1AEC", "1AED"}
FORBIDDEN_PUBLIC_PORTS = ("5901", "33389", "45987", "3389", "5985")
VM_VENDOR_STRINGS = ("KVMKVMKVM", "Microsoft Hv", "VMwareVMware",
                     "XenVMMXen", "VBoxVBoxVBox")
ALK_ENV_ALLOW = {"mouse movement", "lack of user input"}
ALK_SNAP_ALLOW = {"hyper-v driver objects"}
ALK_LOAD_ALLOW = {"rdtsc locky trick"}

B64_LINE_RE = re.compile(r"^[A-Za-z0-9+/]{16,}={0,2}$")
PROMPT_RE = re.compile(r"Evil-WinRM\*?\s+PS\s+[^>]*>")
HEX_LINE_RE = re.compile(r"^[0-9a-fA-F]{8,16}$")


# ---------------------------------------------------------------- utilities
def read_text_auto(path):
    with open(path, "rb") as f:
        b = f.read()
    if b.startswith(b"\xff\xfe"):
        return b[2:].decode("utf-16-le", "replace")
    if b.startswith(b"\xfe\xff"):
        return b[2:].decode("utf-16-be", "replace")
    if b.startswith(b"\xef\xbb\xbf"):
        return b[3:].decode("utf-8", "replace")
    n = min(len(b), 1024)
    if n >= 4:
        zeros = sum(1 for i in range(1, n, 2) if b[i] == 0)
        if zeros > n / 8:
            return b.decode("utf-16-le", "replace")
    try:
        return b.decode("utf-8")
    except UnicodeDecodeError:
        return b.decode("utf-8", "replace")


def clean_winrm(text):
    """Drop Evil-WinRM banner / prompt echoes / lone base64 lines."""
    out = []
    for ln in text.splitlines():
        s = ln.rstrip("\r")
        t = s.strip()
        if not t:
            continue
        if t.startswith("Evil-WinRM") or t.startswith("Info:"):
            continue
        if PROMPT_RE.search(t):
            rest = PROMPT_RE.split(t, maxsplit=1)[-1].strip().lstrip("<>").strip()
            if rest and not B64_LINE_RE.match(rest):
                out.append(rest)
            continue
        if B64_LINE_RE.match(t) and not HEX_LINE_RE.match(t):
            continue
        out.append(s)
    return "\n".join(out)


def parse_kv(text):
    kv = {}
    for ln in text.splitlines():
        m = re.match(r"^\s*([A-Za-z0-9_.\-]+)\s*=\s*(.*)$", ln)
        if m and m.group(1) not in kv:
            kv[m.group(1)] = m.group(2).strip()
    return kv


def parse_colon_kv(text):
    kv = {}
    for ln in text.splitlines():
        m = re.match(r"^\s*([A-Za-z0-9_.\-]+)\s*:\s*(.*)$", ln)
        if m and m.group(1) not in kv:
            kv[m.group(1)] = m.group(2).strip()
    return kv


def to_int(v):
    if v is None:
        return None
    try:
        return int(str(v).strip())
    except Exception:
        return None


def to_bool(v):
    if v is None:
        return None
    s = str(v).strip().lower()
    if s in ("true", "yes", "1"):
        return True
    if s in ("false", "no", "0"):
        return False
    return None


def normalize_cpuz_cpuid(cpuid_line, ext_line):
    """CPU-Z report CPUID normalization (i2882; port of i1868 dual-format fix).
    CPU-Z 2.12 prints 'CPUID 6.7.1' + 'Extended CPUID 6.47' while the Intel
    signature decodes to (family, base_model | ext_model<<4, stepping).
    Recombine only when model == (ext_model & 0xF) and ext_model >= 0x10;
    otherwise keep the legacy tuple unchanged. Tampered values still FAIL.
    """
    if cpuid_line is None:
        return None, "missing"
    fam, model, step = cpuid_line
    if ext_line is None:
        return cpuid_line, "cpuid"
    efam, emodel = ext_line
    if fam == efam and model == (emodel & 0xF) and emodel >= 0x10:
        return (fam, emodel, step), "cpuid+ext"
    return cpuid_line, "cpuid"


def decode_sig(sig):
    stepping = sig & 0xF
    base_model = (sig >> 4) & 0xF
    family = (sig >> 8) & 0xF
    ext_model = (sig >> 16) & 0xF
    if family == 0xF:
        family += (sig >> 20) & 0xFF
    model = base_model + (ext_model << 4) if family in (6, 15) else base_model
    return family, model, stepping


def signed64(v):
    return v - (1 << 64) if v >= (1 << 63) else v


class Result:
    def __init__(self):
        self.checks = []

    def add(self, section, name, status, expected="", observed="", note=""):
        self.checks.append({
            "section": section, "name": name, "status": status,
            "expected": str(expected), "observed": str(observed), "note": note,
        })

    def section_checks(self, section):
        return [c for c in self.checks if c["section"] == section]


def status_of(checks):
    sts = [c["status"] for c in checks if c["status"] != "RECORD"]
    if "FAIL" in sts:
        return "FAIL"
    if "WARN" in sts:
        return "WARN"
    if "TBD" in sts:
        return "TBD"
    return "PASS"


def norm(name):
    return re.sub(r"\s+", " ", str(name or "").strip()).lower()


# --------------------------------------------------------------- sections
def eval_preflight(ev, R, ev_has_any):
    """B档 Step0 11 项（collector --phase pre → preflight/step0_541n.txt）。"""
    sec = "preflight"
    p = os.path.join(ev, "preflight", "step0_541n.txt")
    if not os.path.exists(p):
        R.add(sec, "step0_file", "FAIL" if ev_has_any else "TBD",
              "preflight/step0_541n.txt", "MISSING",
              "collector --phase pre 的 Step0 11 项未归档 -> fail-closed")
        return
    txt = read_text_auto(p)
    m = re.search(r"^STEP0_RESULT=(\S+)\s*$", txt, re.M)
    R.add(sec, "step0_result", "PASS" if (m and m.group(1) == "PASS") else "FAIL",
          "STEP0_RESULT=PASS", m.group(1) if m else "MISSING")
    mf = re.search(r"^STEP0_FAILS=(\d+)\s*$", txt, re.M)
    R.add(sec, "step0_fails", "PASS" if (mf and int(mf.group(1)) == 0) else "FAIL",
          "STEP0_FAILS=0", mf.group(1) if mf else "MISSING")
    checks = [
        ("step0_01_locks", r"^STEP0_01_LOCKS\s+window=(\S+)\s+measure=(\S+)\s*$",
         lambda g: g[0] == "free" and g[1] == "free", "window=free measure=free"),
        ("step0_02_vm", r"^STEP0_02_VM\s+qemu=(\d+)\s+swtpm=(\d+)\s*$",
         lambda g: int(g[0]) == 0 and int(g[1]) == 0, "qemu=0 swtpm=0"),
        ("step0_03_vfio_group46", r"^STEP0_03_VFIO_GROUP46\s+count=(\d+)\s*$",
         lambda g: int(g[0]) == 4, "count=4"),
        ("step0_03b_vfio_driver", r"^STEP0_03B_VFIO_DRIVER\s+bad=(\d+)\s*$",
         lambda g: int(g[0]) == 0, "bad=0"),
        ("step0_04_ports", r"^STEP0_04_PORTS\s+forbidden_listen=(\d+)\s*$",
         lambda g: int(g[0]) == 0, "forbidden_listen=0"),
        ("step0_05_disk", r"^STEP0_05_DISK_AVAIL_BYTES\s+(\d+)\s*$",
         lambda g: int(g[0]) > 12884901888, "> 12884901888"),
        ("step0_06_baseline", r"^STEP0_06_BASELINE\s+native_orig_sha256_readable=(\S+)\s*$",
         lambda g: g[0] == "yes", "native_orig_sha256_readable=yes"),
        ("step0_09_failstop", r"^STEP0_09_FAILSTOP\s+(\S+)\s*$",
         lambda g: g[0] == "armed", "armed"),
    ]
    for name, rx, fn, exp in checks:
        mm = re.search(rx, txt, re.M)
        ok = bool(mm) and fn(mm.groups())
        R.add(sec, name, "PASS" if ok else "FAIL", exp,
              ("|".join(mm.groups()) if mm else "MISSING"))
    for rx, name in ((r"^STEP0_10_INFO\s+.*$", "step0_10_info_record"),
                     (r"^STEP0_11_FORBID\s+.*$", "step0_11_forbid_record")):
        mm = re.search(rx, txt, re.M)
        R.add(sec, name, "RECORD", "record-only", (mm.group(0)[:160] if mm else "MISSING"))


def eval_host_invariants(ev, R, ev_has_any):
    """B档 host_invariants（collector --phase pre 的 B 格式）。"""
    sec = "host_invariants"
    p = os.path.join(ev, "host_invariants.txt")
    if not os.path.exists(p):
        R.add(sec, "host_invariants_file", "FAIL" if ev_has_any else "TBD",
              "host_invariants.txt", "MISSING")
        return
    txt = read_text_auto(p)
    kv = parse_kv(txt)
    checks = [
        ("RUN_SH_SHA_WORK", B_ANCHOR_RUNSH_SHA,
         lambda v: (v or "").strip().lower() == B_ANCHOR_RUNSH_SHA),
        ("QEMU_BIN_SHA_WORK", B_QEMU_SHA_PIN,
         lambda v: (v or "").strip().lower() == B_QEMU_SHA_PIN),
        ("NESTED_PARAM", "Y", lambda v: (v or "").strip().upper() == "Y"),
    ]
    for key, exp, fn in checks:
        v = kv.get(key)
        R.add(sec, key, "PASS" if fn(v) else "FAIL", exp,
              v if v is not None else "MISSING")
    for key in ("NOHV_REWIND_ADAPTIVE", "NOHV_TF_DBFIX", "NOHV_HPET_FASTPATH",
                "W3_B_DRAFT_SHA"):
        R.add(sec, key + "_record", "RECORD", "record-only",
              kv.get(key, "MISSING"))
    # optional A-format keys: if present they must still hold (no semantic relaxation)
    if "PUBLIC_LISTEN_COUNT" in kv:
        R.add(sec, "PUBLIC_LISTEN_COUNT", "PASS" if to_int(kv.get("PUBLIC_LISTEN_COUNT")) == 0 else "FAIL",
              "0", str(kv.get("PUBLIC_LISTEN_COUNT")))
        R.add(sec, "VFIO_4X_OK", "PASS" if kv.get("VFIO_4X_OK") == "1" else "FAIL", "1", str(kv.get("VFIO_4X_OK")))
        R.add(sec, "GROUP46_COUNT", "PASS" if to_int(kv.get("GROUP46_COUNT")) == 4 else "FAIL", "4", str(kv.get("GROUP46_COUNT")))
        R.add(sec, "DISK_STAT_MATCH", "PASS" if kv.get("DISK_STAT_MATCH") == "1" else "FAIL", "1", str(kv.get("DISK_STAT_MATCH")))


def gate_whitelist_match(proc, expected_brand):
    """QEMU 10.2.1 + cmdline token match (mirrors i1441 semantics, NO pid pin)."""
    reasons = []
    exe = os.path.basename(proc.get("exe") or "")
    cmd = proc.get("cmdline") or []
    if isinstance(cmd, str):
        cmd = cmd.split()
    argv0 = os.path.basename(cmd[0]) if cmd else ""
    ver = proc.get("qemu_version") or ""
    sha = (proc.get("qemu_sha256") or "").strip().lower()
    if QEMU_VERSION_NEEDLE not in ver and sha != QEMU_SHA_PIN:
        reasons.append("qemu_version_not_10.2.1")
    if exe != "qemu-system-x86_64" and argv0 != "qemu-system-x86_64":
        reasons.append("exe_not_qemu_system_x86_64")

    def val_of(flag):
        for i, t in enumerate(cmd):
            if t == flag and i + 1 < len(cmd):
                return cmd[i + 1]
            if t.startswith(flag + "="):
                return t.split("=", 1)[1]
        return None

    name = val_of("-name")
    if not name or name.split(",")[0] != GATE_NAME:
        reasons.append("name_token_mismatch")
    mach = val_of("-machine")
    if not mach or not mach.startswith(GATE_MACHINE_PREFIX):
        reasons.append("machine_token_mismatch")
    smp = val_of("-smp")
    if smp != GATE_SMP:
        reasons.append("smp_token_mismatch")
    if "-kernel" in cmd:
        reasons.append("kernel_override")
    joined = " ".join(cmd)
    if "win11-staging" in joined or "/mnt/staging" in joined:
        reasons.append("staging_instance")
    if not GATE_DISK_RE.search(joined):
        reasons.append("disk_path_not_new_baseline")

    cpu = val_of("-cpu") or ""
    toks = set(cpu.split(",")) if cpu else set()
    if not cpu:
        reasons.append("cpu_token_missing")
    else:
        miss = sorted({"Broadwell-v2", "kvm=off", "-hypervisor", "pmu=on"} - toks)
        if miss:
            reasons.append("cpu_tokens_missing:" + ",".join(miss))
        # i1834 W3 B档: B档 = +vmx（+vmx 必须显式存在；-vmx 必须不存在 -> 互斥 fail-closed）
        if "+vmx" not in toks:
            reasons.append("cpu_plus_vmx_token_missing")
        if "-vmx" in toks:
            reasons.append("cpu_minus_vmx_token_present")
        model_ok = (("model=61" in toks and "stepping=2" in toks) or
                    ("model=71" in toks and "stepping=1" in toks))
        if not model_ok:
            reasons.append("cpu_model_stepping_mismatch")
        if ("model-id=" + expected_brand) not in toks:
            reasons.append("cpu_model_id_mismatch")
    if any("intel-iommu" in t for t in cmd):
        reasons.append("vioMMU_present")
    vfio_hosts = set()
    for t in cmd:
        if t.startswith("vfio-pci,") and "host=" in t:
            vfio_hosts.add(t.split("host=", 1)[1].split(",")[0])
    if not {"0000:03:00.0", "0000:03:00.1", "0000:03:00.2", "0000:03:00.3"}.issubset(vfio_hosts):
        reasons.append("vfio4_missing")
    if "33389" not in joined or "45987" not in joined:
        reasons.append("hostfwd_missing")
    if "127.0.0.1:1" not in joined:
        reasons.append("vnc_not_loopback")
    n_smbios = sum(1 for t in cmd if t == "-smbios")
    if n_smbios < 31:
        reasons.append("smbios_count_lt_31(%d)" % n_smbios)
    meta = {"pid": proc.get("pid"), "cpu_tokens": len(toks), "smbios_count": n_smbios}
    return (len(reasons) == 0), reasons, meta


def eval_gate_whitelist(ev, R, ev_has_any, expected_brand):
    sec = "gate_whitelist"
    p = os.path.join(ev, "gate_proc.json")
    if not os.path.exists(p):
        R.add(sec, "gate_proc_json", "FAIL" if ev_has_any else "TBD",
              "gate_proc.json", "MISSING")
        return None
    try:
        proc = json.loads(read_text_auto(p))
    except Exception as e:
        R.add(sec, "gate_proc_json", "FAIL", "valid json", f"parse error: {e}")
        return None
    ok, reasons, meta = gate_whitelist_match(proc, expected_brand)
    R.add(sec, "gate_whitelist_match", "PASS" if ok else "FAIL",
          "QEMU 10.2.1 + cmdline tokens match (B档 +vmx required; -vmx forbidden)", "match" if ok else "reasons=" + ",".join(reasons),
          "no hardcoded pid; pid=%s" % meta.get("pid"))
    R.add(sec, "gate_proc_meta", "PASS",
          "record", "pid=%s cpu_tokens=%s smbios=%s" % (meta.get("pid"), meta.get("cpu_tokens"), meta.get("smbios_count")))
    return proc


def eval_cpu_identity(ev, R, ev_has_any, expected_brand, expected_sig):
    """B档 (W3 Phase2): VMX 可见 — 8 处 vmx 期望翻为 +vmx 侧（hint 1813）。"""
    sec = "cpu_identity"
    vmx = os.path.join(ev, "nested", "StateB_pre", "vmx")

    def need_file(name, section=sec, label=None):
        p = os.path.join(vmx, name) if not os.path.isabs(name) else name
        if not os.path.exists(p):
            R.add(section, label or ("file:" + name), "FAIL" if ev_has_any else "TBD",
                  name, "MISSING")
            return None
        return p

    sig_from_probe = None
    brand_from_probe = None
    hv_bit = None
    vmx_bit = None
    maxleaf = None

    # ---- cpuid_probe.txt (B-pre: vmx bit=1, hypervisor bit=0)
    cp = need_file("cpuid_probe.txt")
    if cp:
        txt = read_text_auto(cp)
        m = re.search(r"MAX_BASIC_LEAF\s*=\s*([0-9a-fA-F]{1,8})", txt)
        leaves = {}
        for ln in txt.splitlines():
            mm = re.match(r"^(?:CPUID\s+)?([0-9a-fA-F]{8})\.(\d+)\s+eax=([0-9a-fA-F]{8})\s+"
                          r"ebx=([0-9a-fA-F]{8})\s+ecx=([0-9a-fA-F]{8})\s+edx=([0-9a-fA-F]{8})",
                          ln.strip())
            if mm:
                f, idx = int(mm.group(1), 16), int(mm.group(2))
                leaves[(f, idx)] = tuple(int(mm.group(i), 16) for i in range(3, 7))
        if m:
            maxleaf = int(m.group(1), 16)
        elif (0, 0) in leaves:
            maxleaf = leaves[(0, 0)][0]
        l1 = leaves.get((1, 0))
        if l1 is not None:
            sig_from_probe = l1[0]
            hv_bit = (l1[2] >> 31) & 1
            vmx_bit = (l1[2] >> 5) & 1
            R.add(sec, "cpuid_leaf1_signature", "PASS",
                  "record", "0x%08X" % sig_from_probe)
            R.add(sec, "cpuid_hypervisor_bit_0", "PASS" if hv_bit == 0 else "FAIL",
                  "0 [B-pre -hypervisor]", str(hv_bit))
            R.add(sec, "cpuid_vmx_bit_1", "PASS" if vmx_bit == 1 else "FAIL",
                  "1 [B档 +vmx]", str(vmx_bit))
            if expected_sig and expected_sig.lower() != "auto":
                try:
                    expv = int(expected_sig, 16)
                    R.add(sec, "cpuid_signature_expected", "PASS" if sig_from_probe == expv else "FAIL",
                          "0x%08X" % expv, "0x%08X" % sig_from_probe)
                    exp_phase = ("pre-C-1" if expv == SIG_PRE_C1
                                 else ("post-C-1" if expv == SIG_POST_C1 else "other"))
                    R.add(sec, "cpuid_signature_c1_phase",
                          "PASS" if sig_from_probe == expv else "FAIL",
                          "explicit expected-sig phase=%s" % exp_phase,
                          "0x%08X" % sig_from_probe)
                except ValueError:
                    R.add(sec, "cpuid_signature_expected", "FAIL", "hex", expected_sig)
            else:
                R.add(sec, "cpuid_signature_allowed",
                      "PASS" if sig_from_probe in ALLOWED_SIGS else "FAIL",
                      "one of " + ",".join("0x%08X" % s for s in sorted(ALLOWED_SIGS)),
                      "0x%08X" % sig_from_probe)
                R.add(sec, "cpuid_signature_c1_phase",
                      "PASS" if sig_from_probe == SIG_POST_C1 else "WARN",
                      "post-C-1 preferred 0x%08X" % SIG_POST_C1,
                      "0x%08X" % sig_from_probe)
            dec = decode_sig(sig_from_probe)
            R.add(sec, "cpuid_signature_decoded",
                  "PASS" if dec in ALLOWED_DECODED else "FAIL",
                  "family/model/stepping in %s" % sorted(ALLOWED_DECODED),
                  "family=%d model=%d stepping=%d" % dec)
        else:
            R.add(sec, "cpuid_leaf1", "FAIL", "CPUID 00000001.00 line", "MISSING")
        if maxleaf is not None:
            R.add(sec, "cpuid_max_basic_leaf",
                  "PASS" if maxleaf == GATE_MAX_BASIC_LEAF else "FAIL",
                  "0x%X" % GATE_MAX_BASIC_LEAF, "0x%X" % maxleaf)
        else:
            R.add(sec, "cpuid_max_basic_leaf", "FAIL", "MAX_BASIC_LEAF", "MISSING")
        l4 = leaves.get((0x40000000, 0))
        if l4 is not None:
            vend = struct.pack("<III", l4[1], l4[2], l4[3]).decode("latin-1", "replace")
            bad_v = [v for v in VM_VENDOR_STRINGS if v in vend]
            R.add(sec, "cpuid_leaf_40000000_no_vm_vendor",
                  "PASS" if not bad_v else "FAIL",
                  "no known hypervisor vendor [B-pre]", repr(vend) if not bad_v else "vendor=" + ",".join(bad_v))
        else:
            R.add(sec, "cpuid_leaf_40000000", "PASS", "record", "leaf line absent (abbreviated probe)")
        mb = re.search(r"BRAND=\[(.*?)\]", txt)
        if mb:
            brand_from_probe = mb.group(1).strip()
            R.add(sec, "cpuid_brand", "PASS" if brand_from_probe == expected_brand else "FAIL",
                  expected_brand, brand_from_probe)

    # ---- systeminfo (B档 +vmx -> Yes / zh 是)
    sp = need_file("systeminfo.txt")
    if sp:
        txt = read_text_auto(sp)
        low = txt.lower()
        hyp_det = ("hypervisor has been detected" in low or
                   "已检测到虚拟机监控程序" in txt or "检测到虚拟机监控程序" in txt)
        yes_mm = (re.search(r"VM\s*Monitor Mode Extensions\s*:\s*Yes\b", txt, re.I) is not None or
                  re.search(r"(?:VM\s*|虚拟机\s*)监视器模式扩展\s*[:：]\s*是", txt) is not None)
        yes_vf = (re.search(r"Virtualization Enabled In Firmware\s*:\s*Yes\b", txt, re.I) is not None or
                  re.search(r"固件中已启用虚拟化\s*[:：]\s*是", txt) is not None)
        R.add(sec, "systeminfo_vm_monitor_mode_yes", "PASS" if yes_mm else "FAIL",
              "VM Monitor Mode Extensions: Yes (or zh 是) [B档 +vmx]", "found" if yes_mm else "MISSING")
        R.add(sec, "systeminfo_virt_firmware_yes", "PASS" if yes_vf else "FAIL",
              "Virtualization Enabled In Firmware: Yes (or zh 是) [B档 +vmx]", "found" if yes_vf else "MISSING")
        R.add(sec, "systeminfo_no_hypervisor_detected", "PASS" if not hyp_det else "FAIL",
              "no 'hypervisor has been detected' [B-pre]", "detected" if hyp_det else "absent")

    # ---- win32_processor (WMI; B档 +vmx -> True)
    wp = need_file("win32_processor.txt")
    wmi_name = None
    wmi_pid = None
    if wp:
        txt = read_text_auto(wp)
        kv = parse_colon_kv(txt)
        wmi_name = kv.get("Name")
        R.add(sec, "wmi_name_brand", "PASS" if wmi_name and expected_brand in wmi_name else "FAIL",
              expected_brand, wmi_name or "MISSING")
        wmi_pid = kv.get("ProcessorId")
        m = re.search(r"([0-9A-Fa-f]{8})\s*$", wmi_pid or "")
        if m and wmi_pid:
            low32 = int(m.group(1), 16)
            if sig_from_probe is not None:
                R.add(sec, "type4_processorid_matches_cpuid",
                      "PASS" if low32 == sig_from_probe else "FAIL",
                      "0x%08X" % sig_from_probe, "0x%08X" % low32)
            else:
                R.add(sec, "type4_processorid_matches_cpuid", "PASS",
                      "record", "0x%08X (cpuid probe missing)" % low32)
        else:
            R.add(sec, "type4_processorid_matches_cpuid", "FAIL",
                  "8-hex ProcessorId suffix", wmi_pid or "MISSING")
        fam = to_int(kv.get("Family"))
        R.add(sec, "type4_family_198", "PASS" if fam == 198 else "FAIL", "198", fam if fam is not None else kv.get("Family", "MISSING"))
        R.add(sec, "wmi_cores_4", "PASS" if to_int(kv.get("NumberOfCores")) == 4 else "FAIL",
              "4", kv.get("NumberOfCores", "MISSING"))
        R.add(sec, "wmi_threads_8", "PASS" if to_int(kv.get("NumberOfLogicalProcessors")) == 8 else "FAIL",
              "8", kv.get("NumberOfLogicalProcessors", "MISSING"))
        R.add(sec, "wmi_vm_monitor_mode_true",
              "PASS" if to_bool(kv.get("VMMonitorModeExtensions")) is True else "FAIL",
              "True [B档 +vmx]", kv.get("VMMonitorModeExtensions", "MISSING"))
        R.add(sec, "wmi_virt_firmware_true",
              "PASS" if to_bool(kv.get("VirtualizationFirmwareEnabled")) is True else "FAIL",
              "True [B档 +vmx]", kv.get("VirtualizationFirmwareEnabled", "MISSING"))
        R.add(sec, "wmi_clocks_record", "PASS", "record",
              "MaxClockSpeed=%s CurrentClockSpeed=%s" % (kv.get("MaxClockSpeed", "NA"), kv.get("CurrentClockSpeed", "NA")))

    # ---- coreinfo (B档 +vmx -> VMX * ; B-pre HYPERVISOR -)
    ci = need_file("coreinfo_vmx.txt")
    if ci:
        txt = read_text_auto(ci)
        vmx_ok = re.search(r"(?m)^VMX\s+\*\s+Supports Intel hardware-assisted virtualization", txt) is not None
        hyp_present = re.search(r"(?m)^HYPERVISOR\s+\*\s+Hypervisor is present", txt) is not None
        hyp_absent = re.search(r"(?m)^HYPERVISOR\s+-\s+Hypervisor is present", txt) is not None
        R.add(sec, "coreinfo_vmx_star", "PASS" if vmx_ok else "FAIL",
              "VMX * Supports Intel hardware-assisted virtualization [B档 +vmx]",
              "found" if vmx_ok else "MISSING")
        R.add(sec, "coreinfo_hypervisor_absent",
              "PASS" if (hyp_absent and not hyp_present) else "FAIL",
              "HYPERVISOR - Hypervisor is present [B-pre]",
              ("PRESENT" if hyp_present else ("ABSENT" if hyp_absent else "UNKNOWN")))
        ept = re.search(r"(?m)^EPT\s+\*\s+", txt) is not None
        urg = re.search(r"(?m)^URG\s+\*\s+", txt) is not None
        R.add(sec, "coreinfo_ept_urg_record", "PASS", "record", "EPT=%s URG=%s" % (ept, urg))

    # ---- cpuz report (B档 +vmx -> Instructions 含 VT-x)
    cz = need_file("cpuz_report.txt")
    if cz:
        txt = read_text_auto(cz)
        spec = None
        instr = None
        cpuid_line = None
        cpuid_ext = None
        for ln in txt.splitlines():
            if re.search(r"^\s*Specification\s+", ln) and spec is None:
                spec = re.sub(r"^\s*Specification\s+", "", ln).strip()
            if re.search(r"^\s*Instructions\s+", ln) and instr is None:
                instr = re.sub(r"^\s*Instructions\s+", "", ln).strip()
            mm = re.match(r"^\s*CPUID\s+([0-9A-Fa-f]+)\.([0-9A-Fa-f]+)\.([0-9A-Fa-f]+)\s*$", ln)
            if mm and cpuid_line is None:
                cpuid_line = tuple(int(mm.group(i), 16) for i in (1, 2, 3))
            me = re.match(r"^\s*Extended\s+CPUID\s+([0-9A-Fa-f]+)\.([0-9A-Fa-f]+)\s*$", ln)
            if me and cpuid_ext is None:
                cpuid_ext = tuple(int(me.group(i), 16) for i in (1, 2))
        R.add(sec, "cpuz_specification_brand",
              "PASS" if spec and expected_brand in spec else "FAIL",
              expected_brand, spec or "MISSING")
        R.add(sec, "cpuz_vtx", "PASS" if instr and re.search(r"VT-x", instr) else "FAIL",
              "Instructions contains VT-x [B档 +vmx]", instr[:100] if instr else "MISSING")
        if cpuid_line and sig_from_probe is not None:
            dec = decode_sig(sig_from_probe)
            norm_line, norm_src = normalize_cpuz_cpuid(cpuid_line, cpuid_ext)
            R.add(sec, "cpuz_cpuid_matches_signature",
                  "PASS" if norm_line == dec else "FAIL",
                  "family.model.stepping=%d.%X.%X" % dec,
                  "%d.%X.%X" % norm_line,
                  ("normalized from %d.%X.%X via %s" % (cpuid_line + (norm_src,))) if norm_src == "cpuid+ext" else "")
        else:
            R.add(sec, "cpuz_cpuid_matches_signature", "FAIL",
                  "CPUID line", cpuid_line if cpuid_line else "MISSING")
    sig_phase = "TBD"
    if sig_from_probe is not None:
        sig_phase = ("pre-C-1" if sig_from_probe == SIG_PRE_C1
                     else ("post-C-1" if sig_from_probe == SIG_POST_C1 else "other"))
    return {"sig": sig_from_probe, "hv_bit": hv_bit, "vmx_bit": vmx_bit,
            "brand": brand_from_probe or wmi_name, "wmi_pid": wmi_pid, "maxleaf": maxleaf,
            "sig_phase": sig_phase}


def eval_wsl2(ev, R, ev_has_any):
    """B档硬门: WSL2 离线安装并跑命令成功（guest_probe -Mode wsl → wsl2/probe_wsl.txt）。"""
    sec = "wsl2"
    p = os.path.join(ev, "wsl2", "probe_wsl.txt")
    if not os.path.exists(p):
        R.add(sec, "wsl2_file", "FAIL" if ev_has_any else "TBD",
              "wsl2/probe_wsl.txt", "MISSING")
        return "TBD" if not ev_has_any else "FAIL"
    txt = read_text_auto(p)
    checks = [
        ("wsl_verdict_pass", r"^W3_WSL_VERDICT=PASS\s*$", "W3_WSL_VERDICT=PASS"),
        ("wsl_kernel", r"^WSL_UNAME=.*microsoft-standard-WSL2", "WSL_UNAME contains microsoft-standard-WSL2"),
        ("wsl_ok_marker", r"^WSL_PROBE=.*W3_WSL2_OK", "WSL_PROBE contains W3_WSL2_OK"),
        ("wsl_vmx_in_l2", r"^W3_WSL_VMX_IN_L2=True\s*$", "W3_WSL_VMX_IN_L2=True"),
        ("wsl_uname_rc_0", r"^WSL_UNAME_RC=0\s*$", "WSL_UNAME_RC=0"),
    ]
    for name, rx, exp in checks:
        mm = re.search(rx, txt, re.M)
        R.add(sec, name, "PASS" if mm else "FAIL", exp,
              mm.group(0)[:120] if mm else "MISSING")
    return status_of(R.section_checks(sec))


def read_nested_total(ev):
    p = os.path.join(ev, "nested", "StateB_hyperv", "kvm_stats.txt")
    if not os.path.exists(p):
        return None, None
    txt = read_text_auto(p)
    m = re.search(r"nested_run_total=(\d+)", txt)
    g = re.search(r"guest_mode_true=(\d+)", txt)
    return (int(m.group(1)) if m else None,
            int(g.group(1)) if g else None)


def eval_hyperv(ev, R, ev_has_any):
    """B档硬门: Hyper-V Gen2 嵌套 VM 启动（COM1 见证）+ nested_run_total>0。"""
    sec = "hyperv"
    p = os.path.join(ev, "nested", "StateB_hyperv", "probe_hyperv.txt")
    if not os.path.exists(p):
        R.add(sec, "hyperv_file", "FAIL" if ev_has_any else "TBD",
              "nested/StateB_hyperv/probe_hyperv.txt", "MISSING")
        return "TBD" if not ev_has_any else "FAIL"
    txt = read_text_auto(p)
    checks = [
        ("hyperv_linux_version", r"^W3_HYPERV_HAS_LINUX_VERSION=True\s*$",
         "COM1_EVIDENCE_BANNER contains 'Linux version'"),
        ("hyperv_console_ttys0", r"^W3_HYPERV_HAS_CONSOLE_TTYS0=True\s*$",
         "console=ttyS0"),
        ("hyperv_vmstate_running", r"^W3_HYPERV_VMSTATE_RUNNING=True\s*$",
         "vmStateAtEnd=Running"),
        ("hyperv_verdict_pass", r"^W3_HYPERV_VERDICT=PASS\s*$", "W3_HYPERV_VERDICT=PASS"),
        ("hyperv_iso_sha", "^HYPERV_ISO_SHA256=" + B_HYPERV_ISO_SHA + "\s*$",
         "HYPERV_ISO_SHA256=" + B_HYPERV_ISO_SHA),
    ]
    for name, rx, exp in checks:
        mm = re.search(rx, txt, re.M)
        R.add(sec, name, "PASS" if mm else "FAIL", exp,
              mm.group(0)[:120] if mm else "MISSING")
    kp = os.path.join(ev, "nested", "StateB_hyperv", "kvm_stats.txt")
    if not os.path.exists(kp):
        R.add(sec, "kvm_stats_file", "FAIL" if ev_has_any else "TBD",
              "nested/StateB_hyperv/kvm_stats.txt", "MISSING")
    else:
        kt = read_text_auto(kp)
        nt, gm = read_nested_total(ev)
        R.add(sec, "nested_run_total_gt0",
              "PASS" if (nt is not None and nt > 0) else "FAIL",
              "nested_run_total > 0", str(nt) if nt is not None else "MISSING")
        R.add(sec, "kvm_stats_verdict_pass",
              "PASS" if re.search(r"^KVM_STATS_VERDICT=PASS\s*$", kt, re.M) else "FAIL",
              "KVM_STATS_VERDICT=PASS", "found" if "KVM_STATS_VERDICT=PASS" in kt else "MISSING")
        R.add(sec, "guest_mode_true_record", "RECORD", "record-only",
              str(gm) if gm is not None else "MISSING")
    return status_of(R.section_checks(sec))


# ------------------------------------------------------------ five tools
def parse_nohv_section(sec):
    d = {}
    m = re.search(r"NOHV COUNT=(\d+)\s+PASS=(\d+)\s+FAIL=(\d+)\s+SKIP=(\d+)", sec)
    if m:
        d.update(count=int(m.group(1)), **{"pass": int(m.group(2))},
                 fail=int(m.group(3)), skip=int(m.group(4)))
    lines = sec.splitlines()
    d["fail_lines"] = [l.strip() for l in lines if re.match(r"^\s*FAIL\s+", l)]
    d["skip_lines"] = [l.strip() for l in lines if re.match(r"^\s*SKIP\s+", l)]
    tail = sec.split("--- tail raw ---")[-1] if "--- tail raw ---" in sec else ""
    hexes = [l.strip() for l in tail.splitlines() if HEX_LINE_RE.match(l.strip())]
    d["tail_hex"] = hexes
    if len(hexes) >= 7:
        vals = [int(h, 16) for h in hexes]
        d["tail"] = {"g_t1": vals[0], "g_t3": signed64(vals[1]),
                     "g_t6uc": vals[3], "n_hex": len(hexes)}
    else:
        d["tail"] = {}
    mm = re.search(r"(?m)^MSRHIT\s+(\S+)", sec)
    d["msrhit"] = mm.group(1) if mm else None
    d["done"] = re.search(r"(?m)^\s*DONE\s*$", sec) is not None
    return d


def parse_pafish_section(sec):
    d = {}
    m = re.search(r"PAFISH_LINES=(\d+)\s+OK=(\d+)\s+TRACED=(\d+)\s+FAIL=(\d+)", sec)
    if m:
        d.update(lines=int(m.group(1)), ok=int(m.group(2)),
                 traced=int(m.group(3)), fail=int(m.group(4)))
    items = []
    for ln in sec.splitlines():
        mm = re.match(r"^\s*\[\*\]\s+(.*?)\s+\.\.\.\s+(\S.*)$", ln)
        if mm:
            name, result = mm.group(1).strip(), mm.group(2).strip()
            low = result.lower()
            if result.upper().startswith("OK"):
                cls = "OK"
            elif "traced" in low:
                cls = "TRACED"
            elif "fail" in low or "detected" in low:
                cls = "FAIL"
            else:
                cls = "OTHER"
            items.append({"name": name, "result": result, "class": cls})
    d["items"] = items
    d["fail_items"] = [i["name"] for i in items if i["class"] == "FAIL"]
    d["traced_items"] = [i["name"] for i in items if i["class"] == "TRACED"]
    return d


def parse_hvdet_section(sec):
    checks = []
    for ln in sec.splitlines():
        mm = re.match(r"^\s*\*\s*(.+?)\s+~\s+(Passed|Detected)\s*\[([+!])\]", ln)
        if mm:
            checks.append({"name": mm.group(1).strip(), "verdict": mm.group(2),
                           "mark": mm.group(3)})
    return {"checks": checks,
            "passed": sum(1 for c in checks if c["verdict"] == "Passed"),
            "detected": [c["name"] for c in checks if c["verdict"] == "Detected"],
            "n": len(checks)}


def parse_vmp_section(sec):
    fields = {}
    for ln in sec.splitlines():
        t = ln.strip()
        for pre in ("VMP=", "VMPOUT=", "VMP_OUT="):
            if t.startswith(pre):
                t = t[len(pre):]
        for key in ("IsProtected", "IsVM", "IsDebugger"):
            mm = re.match(rf"^{key}\s*[=:]\s*(\S+)", t)
            if mm:
                try:
                    fields[key] = int(mm.group(1))
                except ValueError:
                    fields[key] = mm.group(1)
    return {"fields": fields}


def alk_key(line):
    s = line.strip()
    s = re.sub(r"\s*\[ (GOOD|BAD|SKIPPED) \s*\]\s*$", "", s).strip()
    s = re.sub(r"^\[\*\]\s*", "", s).strip()
    s = re.sub(r"^Checking\s+", "", s).strip()
    s = re.sub(r"^for\s+", "", s).strip()
    return re.sub(r"\s+", " ", s)


def parse_alk_section(sec):
    d = {}
    m = re.search(r"ALK_TOTAL_LINES=(\d+)\s+GOOD_COUNT=(\d+)\s+BAD_COUNT=(\d+)", sec)
    if m:
        d.update(total_lines=int(m.group(1)), good=int(m.group(2)), bad=int(m.group(3)))
    m = re.search(r"ALK_ANALYSIS_DONE=(\d+)", sec)
    if m:
        d["analysis_done"] = int(m.group(1))
    verdicts = {}
    bad_lines = []
    for ln in sec.splitlines():
        if "[ GOOD" in ln or "[ BAD" in ln:
            k = alk_key(ln)
            v = "BAD" if "[ BAD" in ln else "GOOD"
            if k and k not in verdicts:
                verdicts[k] = v
            if v == "BAD" and k and k not in bad_lines:
                bad_lines.append(k)
    d["verdicts"] = verdicts
    d["bad_lines_short"] = bad_lines
    return d


def parse_anomaly(text):
    d = {"drv": []}
    for ln in clean_winrm(text).splitlines():
        if ln.strip().startswith("DRV="):
            d["drv"].append(ln.strip())
    return d


def eval_five_tool_record(ev, R, ev_has_any):
    """B档: 5 工具一律 RECORD-ONLY（hint 1437）—— 永不 FAIL / 永不设门限。

    读取 five_tool/ 下 StateB_*.out（或 StateA_*.out）；有则记 counts（best-effort），
    无则记 ABSENT。所有 check 状态=RECORD（status_of 忽略 RECORD）。
    """
    sec = "five_tool"
    ft = os.path.join(ev, "five_tool")
    cand = {
        "nohv33": ["StateB_nohv33.out", "StateB_pre_nohv.out", "StateA_nohv33.out"],
        "pafish64": ["StateB_pafish64.out", "StateB_pre_pafish.out", "StateA_pafish64.out"],
        "hvdet64": ["StateB_hvdet64.out", "StateB_pre_hvdet.out", "StateA_hvdet64.out"],
        "vmpcheck": ["StateB_vmpcheck.out", "StateB_pre_vmp.out", "StateA_vmpcheck.out"],
        "alkhaser": ["StateB_alkhaser.out", "StateB_pre_alk.out", "StateA_alkhaser.out"],
    }
    for tool, names in cand.items():
        path = None
        for n in names:
            q = os.path.join(ft, n)
            if os.path.exists(q):
                path = q
                break
        if path is None:
            R.add(sec, tool + ":record", "RECORD", "record-only", "ABSENT")
            continue
        raw = read_text_auto(path)
        if not raw.strip():
            R.add(sec, tool + ":record", "RECORD", "record-only", "EMPTY")
            continue
        txt = clean_winrm(raw)
        obs = "present(%s)" % os.path.basename(path)
        try:
            if tool == "nohv33":
                n = parse_nohv_section(txt)
                if "count" in n:
                    obs = "COUNT=%d PASS=%d FAIL=%d SKIP=%d" % (
                        n["count"], n["pass"], n["fail"], n["skip"])
            elif tool == "pafish64":
                p = parse_pafish_section(txt)
                if "lines" in p:
                    obs = "LINES=%d OK=%d TRACED=%d FAIL=%d" % (
                        p["lines"], p["ok"], p["traced"], p["fail"])
            elif tool == "hvdet64":
                h = parse_hvdet_section(txt)
                obs = "n=%s passed=%s detected=%s" % (h.get("n"), h.get("passed"), h.get("detected"))
            elif tool == "vmpcheck":
                v = parse_vmp_section(txt)
                obs = "fields=%s" % (v.get("fields") or {})
            elif tool == "alkhaser":
                a = parse_alk_section(txt)
                obs = "bad=%s total_lines=%s" % (a.get("bad"), a.get("total_lines"))
        except Exception as e:  # record-only: parse failure is recorded, never FAIL
            obs = "parse_error=%r" % (e,)
        R.add(sec, tool + ":record", "RECORD", "record-only", obs[:200])
    R.add(sec, "five_tool_record_only", "RECORD", "record-only", "True")
    return "RECORD_ONLY"


# ------------------------------------------------------------------- GPU
def parse_status_file(txt):
    d = {"pnp": [], "cim": None, "smi_rc": None, "ps_exit": None, "csv": None}
    for ln in txt.splitlines():
        s = ln.strip()
        if s.startswith("PNP="):
            m = re.match(r"^PNP=.*?DEV_([0-9A-Fa-f]{4})\b.*?status=(\S+)\s+code=(\d+)", s)
            if m:
                d["pnp"].append((m.group(1).upper(), m.group(2), int(m.group(3))))
        elif s.startswith("CIM="):
            m = re.match(r"^CIM=(.*?)\s+problem=(\d+)\s+version=(\S+)\s+status=(\S+)", s)
            if m:
                d["cim"] = {"name": m.group(1), "problem": int(m.group(2)),
                            "version": m.group(3), "status": m.group(4)}
        elif s.startswith("NVIDIA_SMI_RC="):
            d["smi_rc"] = to_int(s.split("=", 1)[1])
        elif s.startswith("PS_EXIT="):
            d["ps_exit"] = to_int(s.split("=", 1)[1])
        elif "NVIDIA GeForce GTX 1660" in s and "," in s:
            parts = [x.strip() for x in s.split(",")]
            if len(parts) >= 5:
                d["csv"] = parts
    return d


def parse_cuda_file(txt):
    d = {"ok": False, "fields": {}, "ps_exit": None}
    for ln in txt.splitlines():
        s = ln.strip()
        if s.startswith("CUDA_OK"):
            m = re.match(r"^CUDA_OK\s+device=(.*?)\s+bus=(\S+)\s+kernels=(\d+)\s+checked=(\d+)\s+mismatches=(\d+)", s)
            if m:
                d["ok"] = True
                d["fields"] = {"device": m.group(1), "bus": m.group(2),
                               "kernels": int(m.group(3)), "checked": int(m.group(4)),
                               "mismatches": int(m.group(5))}
        elif s.startswith("PS_EXIT="):
            d["ps_exit"] = to_int(s.split("=", 1)[1])
    return d


def eval_gpu(ev, R, ev_has_any):
    sec = "gpu"
    g = os.path.join(ev, "gpu")
    status_files = sorted([f for f in os.listdir(g) if f.startswith("status_") and f.endswith(".txt")]) if os.path.isdir(g) else []
    cuda_files = sorted([f for f in os.listdir(g) if f.startswith("cuda_") and f.endswith(".txt")]) if os.path.isdir(g) else []
    if not status_files and not cuda_files:
        R.add(sec, "gpu_evidence", "FAIL" if ev_has_any else "TBD",
              "gpu/status_*.txt + gpu/cuda_*.txt", "MISSING")
        return "TBD" if not ev_has_any else "FAIL"
    if not status_files:
        R.add(sec, "gpu_status_files", "FAIL", "at least one status_*.txt", "MISSING")
    if not cuda_files:
        R.add(sec, "gpu_cuda_files", "FAIL", "at least one cuda_*.txt", "MISSING")

    for fn in status_files:
        txt = read_text_auto(os.path.join(g, fn))
        d = parse_status_file(txt)
        devs = [x[0] for x in d["pnp"]]
        ok_set = (set(devs) == GPU_4_DEVS and len(devs) == 4 and
                  all(st == "OK" and code == 0 for _, st, code in d["pnp"]))
        R.add(sec, "status:%s:4x10de_code0" % fn, "PASS" if ok_set else "FAIL",
              "4x 10DE 2184/1AEB/1AEC/1AED code=0 status=OK",
              ",".join("%s:%s:%s" % x for x in d["pnp"]))
        cim = d["cim"] or {}
        ok_cim = (cim.get("problem") == 0 and cim.get("version") == "32.0.16.2147"
                  and cim.get("status") == "OK" and "GTX 1660" in (cim.get("name") or ""))
        R.add(sec, "status:%s:cim" % fn, "PASS" if ok_cim else "FAIL",
              "problem=0 version=32.0.16.2147 status=OK GTX 1660", str(cim))
        csv = d["csv"] or []
        ok_csv = (len(csv) >= 5 and "NVIDIA GeForce GTX 1660" in csv[0] and
                  csv[2] == "00000000:01:00.0" and csv[3] == "621.47" and
                  csv[4].replace("MiB", "").strip() == "6144")
        R.add(sec, "status:%s:nvidia_smi_row" % fn, "PASS" if ok_csv else "FAIL",
              "GTX 1660, 00000000:01:00.0, 621.47, 6144 MiB", str(csv[:5]))
        R.add(sec, "status:%s:smi_rc_0" % fn,
              "PASS" if d["smi_rc"] == 0 else "FAIL", "NVIDIA_SMI_RC=0", str(d["smi_rc"]))
        R.add(sec, "status:%s:ps_exit_0" % fn,
              "PASS" if d["ps_exit"] == 0 else "FAIL", "PS_EXIT=0", str(d["ps_exit"]))

    for fn in cuda_files:
        txt = read_text_auto(os.path.join(g, fn))
        d = parse_cuda_file(txt)
        f = d["fields"]
        ok = (d["ok"] and "GTX 1660" in f.get("device", "") and
              f.get("bus") == "0000:01:00.0" and f.get("kernels") == 8 and
              f.get("checked") == 8388608 and f.get("mismatches") == 0)
        R.add(sec, "cuda:%s:CUDA_OK" % fn, "PASS" if ok else "FAIL",
              "CUDA_OK device=GTX 1660 bus=0000:01:00.0 kernels=8 checked=8388608 mismatches=0",
              str(f) if d["ok"] else "MISSING/UNPARSEABLE")
        R.add(sec, "cuda:%s:ps_exit_0" % fn,
              "PASS" if d["ps_exit"] == 0 else "FAIL", "PS_EXIT=0", str(d["ps_exit"]))

    # drivers_*.txt record-only
    for fn in sorted([f for f in (os.listdir(g) if os.path.isdir(g) else []) if f.startswith("drivers_")]):
        txt = read_text_auto(os.path.join(g, fn))
        bt = re.findall(r"BootType=(\d+)", txt)
        R.add(sec, "drivers:%s" % fn, "PASS", "record-only",
              "BootType=%s" % (",".join(bt) if bt else "NA"))

    # optional four-run aggregate: if present must be consistent
    v4 = os.path.join(g, "VERIFY_FOUR_RUNS.txt")
    if os.path.exists(v4):
        txt = read_text_auto(v4)
        runs = re.findall(r"^(first|restart|restored|cold)\b.*checked (\d+) mismatches=(\d+)", txt, re.M)
        agg = re.search(r"total checked:\s*(\d+)\s+mismatches=(\d+)", txt)
        ok = (len(runs) == 4 and all(int(c) == 8388608 and int(m) == 0 for _, c, m in runs)
              and agg and int(agg.group(1)) == 33554432 and int(agg.group(2)) == 0)
        R.add(sec, "VERIFY_FOUR_RUNS", "PASS" if ok else "FAIL",
              "4 runs / 33554432 / 0", "runs=%d agg=%s" % (len(runs), agg.groups() if agg else None))
    else:
        R.add(sec, "VERIFY_FOUR_RUNS", "PASS", "optional (record-only)", "absent")

    gchecks = R.section_checks(sec)
    return status_of(gchecks)


# --------------------------------------------------------------- residual
def eval_residual(ev, R):
    sec = "residual"
    p = os.path.join(ev, "preflight", "residual_step0_541n.txt")
    if os.path.exists(p):
        txt = read_text_auto(p)
        m = re.search(r"^STEP0_RESULT=(\S+)\s*$", txt, re.M)
        R.add(sec, "residual_step0_result",
              "PASS" if (m and m.group(1) == "PASS") else "FAIL",
              "STEP0_RESULT=PASS", m.group(1) if m else "MISSING")
        mf = re.search(r"^STEP0_FAILS=(\d+)\s*$", txt, re.M)
        R.add(sec, "residual_step0_fails",
              "PASS" if (mf and int(mf.group(1)) == 0) else "FAIL",
              "0", mf.group(1) if mf else "MISSING")
        mm = re.search(r"^STEP0_02_VM\s+qemu=(\d+)\s+swtpm=(\d+)\s*$", txt, re.M)
        R.add(sec, "residual_no_qemu_swtpm",
              "PASS" if (mm and int(mm.group(1)) == 0 and int(mm.group(2)) == 0) else "FAIL",
              "qemu=0 swtpm=0", "|".join(mm.groups()) if mm else "MISSING")
        ml = re.search(r"^STEP0_01_LOCKS\s+window=(\S+)\s+measure=(\S+)\s*$", txt, re.M)
        R.add(sec, "residual_locks_free",
              "PASS" if (ml and ml.group(1) == "free" and ml.group(2) == "free") else "FAIL",
              "window=free measure=free", "|".join(ml.groups()) if ml else "MISSING")
        mp = re.search(r"^STEP0_04_PORTS\s+forbidden_listen=(\d+)\s*$", txt, re.M)
        R.add(sec, "residual_ports_free",
              "PASS" if (mp and int(mp.group(1)) == 0) else "FAIL",
              "forbidden_listen=0", mp.group(1) if mp else "MISSING")
        return status_of(R.section_checks(sec))
    p2 = os.path.join(ev, "preflight", "residual_check.txt")
    if not os.path.exists(p2):
        R.add(sec, "residual_file", "TBD",
              "preflight/residual_step0_541n.txt", "MISSING",
              "post-window residual not collected")
        return "TBD"
    txt = read_text_auto(p2)
    kv = parse_kv(txt)
    req = [
        ("PROC_QEMU_COUNT", lambda v: to_int(v) == 0),
        ("PROC_SWTPM_COUNT", lambda v: to_int(v) == 0),
        ("LOCK_WINDOW", lambda v: (v or "").upper() == "FREE"),
        ("LOCK_MEASURE", lambda v: (v or "").upper() == "FREE"),
        ("VFIO_4X_OK", lambda v: v == "1"),
        ("GROUP46_COUNT", lambda v: to_int(v) == 4),
        ("DEV_VFIO46", lambda v: v == "1"),
        ("DEV_KVM", lambda v: v == "1"),
        ("ARX_ACTIVE", lambda v: (v or "").lower() == "active"),
        ("ARX_HTTP", lambda v: v == "307"),
        ("KALI_CHROOT", lambda v: v == "KALI_OK"),
        ("DISK_STAT_MATCH", lambda v: v == "1"),
    ]
    for port in ("5901", "33389", "45987", "3389", "5985"):
        req.append(("PORT_" + port, lambda v: (v or "").lower() == "free"))
    for key, fn in req:
        v = kv.get(key)
        R.add(sec, key, "PASS" if fn(v) else "FAIL", "expected per residual contract",
              v if v is not None else "MISSING")
    return status_of(R.section_checks(sec))


# -------------------------------------------------------------------- main
CORE_SECTIONS = ("preflight", "host_invariants", "gate_whitelist",
                 "cpu_identity", "wsl2", "hyperv", "gpu")


def evidence_has_any(ev):
    marks = [
        "gate_proc.json", "host_invariants.txt",
        os.path.join("preflight", "step0_541n.txt"),
        os.path.join("preflight", "residual_step0_541n.txt"),
        os.path.join("nested", "StateB_pre", "probe.txt"),
        os.path.join("nested", "StateB_pre", "vmx", "cpuid_probe.txt"),
        os.path.join("wsl2", "probe_wsl.txt"),
        os.path.join("nested", "StateB_hyperv", "probe_hyperv.txt"),
        os.path.join("nested", "StateB_hyperv", "kvm_stats.txt"),
        os.path.join("gpu", "status_first.txt"),
    ]
    return any(os.path.exists(os.path.join(ev, m)) for m in marks)


def find_obs(R, section, name):
    for c in R.checks:
        if c["section"] == section and c["name"] == name:
            return c["observed"]
    return None


def count_status(checks):
    d = {"PASS": 0, "WARN": 0, "FAIL": 0, "TBD": 0, "RECORD": 0}
    for c in checks:
        d[c["status"]] = d.get(c["status"], 0) + 1
    return d


def write_verdicts(ev, overall, five_v, gpu_v, res_v, cpu_info, R, notes, ts,
                   tier=TIER_CANONICAL):
    ft = os.path.join(ev, "five_tool")
    os.makedirs(ft, exist_ok=True)
    fc = R.section_checks("five_tool")
    with open(os.path.join(ft, "5TOOL_StateB_VERDICT.txt"), "w", encoding="utf-8") as f:
        f.write("5TOOL_VERDICT=%s\n" % five_v)
        f.write("ADG_DECISION=RECORD_ONLY\n")
        f.write("tier=%s\nstate=StateB\nts=%s\n" % (tier, ts))
        for c in fc:
            f.write("%s\t%s\texpected=%s\tobserved=%s%s\n" % (
                c["status"], c["name"], c["expected"], c["observed"],
                ("\tnote=" + c["note"]) if c["note"] else ""))
    gd = os.path.join(ev, "gpu")
    os.makedirs(gd, exist_ok=True)
    gc = R.section_checks("gpu")
    gcnt = count_status(gc)
    with open(os.path.join(gd, "GPU_REGRESS_VERDICT.txt"), "w", encoding="utf-8") as f:
        f.write("GPU_REGRESS=%s\nts=%s\nstate=StateB\n" % (gpu_v, ts))
        f.write("checks_pass=%d checks_warn=%d checks_fail=%d\n" % (gcnt["PASS"], gcnt["WARN"], gcnt["FAIL"]))
        for c in gc:
            f.write("%s\t%s\texpected=%s\tobserved=%s%s\n" % (
                c["status"], c["name"], c["expected"], c["observed"],
                ("\tnote=" + c["note"]) if c["note"] else ""))
    wsl_v = status_of(R.section_checks("wsl2"))
    hv_v = status_of(R.section_checks("hyperv"))
    nt, gm = read_nested_total(ev)
    sig = cpu_info.get("sig")
    hv = cpu_info.get("hv_bit")
    vm = cpu_info.get("vmx_bit")
    cpu_line = ("hypervisor_bit:%s:vmx_visible:%s:sig:%s:type4_processor_id:%s" % (
        "TBD" if hv is None else hv,
        "yes" if vm == 1 else ("no" if vm is not None else "TBD"),
        ("0x%08X" % sig) if sig is not None else "TBD",
        cpu_info.get("wmi_pid") or "TBD"))
    if gpu_v == "PASS":
        gpu_line = "4x10de_code0:yes:nvidia_smi_rc:0:621.47:6144MiB:cuda_mismatches:0"
    else:
        gpu_line = "4x10de_code0:TBD:nvidia_smi_rc:TBD:cuda_mismatches:TBD"
    evabs = os.path.abspath(ev)
    outabs = os.path.dirname(evabs)
    with open(os.path.join(ev, "RESULT_541N_WINDOW.txt"), "w", encoding="utf-8") as f:
        f.write("I541N_WINDOW_RESULT=%s\n" % overall)
        f.write("ts=%s\n" % ts)
        f.write("OUT=%s\nEV=%s\n" % (outabs, evabs))
        f.write("state_evidence=StateB:yes StateA:no\n")
        f.write("tier=%s\n" % tier)
        f.write("five_tool=StateB:record-only(%s)\n" % five_v)
        f.write("cpu_identity=%s\n" % cpu_line)
        f.write("cpu_sig_phase=%s\n" % (cpu_info.get("sig_phase") or "TBD"))
        f.write("gpu=%s\n" % gpu_line)
        f.write("nested=vmx:%s wsl2:%s hyperv_vm:%s nested_run_total:%s guest_mode_true:%s\n" % (
            "yes" if vm == 1 else ("no" if vm is not None else "TBD"),
            "yes" if wsl_v == "PASS" else wsl_v.lower(),
            "yes" if hv_v == "PASS" else hv_v.lower(),
            nt if nt is not None else "TBD",
            gm if gm is not None else "TBD"))
        f.write("bench_539=TBD\n")
        f.write("rollback_verified=%s\n" % ("yes" if res_v == "PASS" else "no"))
        f.write("notes=%s\n" % ("; ".join(notes)[:900] if notes else "none"))
    return "StateB:record-only", cpu_line, gpu_line


def main(argv=None):
    ap = _CLIParser(description="State B (W3 Phase2 B档 / 嵌套档) evidence evaluator (i1834 draft)")
    ap.add_argument("--ev", required=True, help="evidence directory (W3 executor contract)")
    ap.add_argument("--write", action="store_true", help="write verdict files into --ev")
    ap.add_argument("--strict", action="store_true", help="treat WARN as FAIL")
    ap.add_argument("--expected-sig", default="auto",
                    help="auto (allowed sigs) | 000306d2 | 00040671")
    ap.add_argument("--expected-brand", default=BRAND_DEFAULT)
    ap.add_argument("--json-out", default="")
    ap.add_argument("--tier", default=TIER_CANONICAL, choices=[TIER_CANONICAL],
                    help="B档 gate tier (W3_PHASE2_B; 8 vmx 期望 +vmx; 5 工具 record-only)")
    args = ap.parse_args(argv)

    ev = args.ev
    if not os.path.isdir(ev):
        print("EV_DIR_MISSING=%s" % ev)
        return RC_EV_MISSING
    ts = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
    ev_has_any = evidence_has_any(ev)
    R = Result()

    eval_preflight(ev, R, ev_has_any)
    eval_host_invariants(ev, R, ev_has_any)
    eval_gate_whitelist(ev, R, ev_has_any, args.expected_brand)
    cpu_info = eval_cpu_identity(ev, R, ev_has_any, args.expected_brand, args.expected_sig) or {}
    eval_wsl2(ev, R, ev_has_any)
    eval_hyperv(ev, R, ev_has_any)
    gpu_v = eval_gpu(ev, R, ev_has_any)
    five_v = eval_five_tool_record(ev, R, ev_has_any)
    res_v = eval_residual(ev, R)

    core_checks = [c for c in R.checks if c["section"] in CORE_SECTIONS]
    core_st = status_of(core_checks)
    all_sts = [c["status"] for c in R.checks]
    if not ev_has_any:
        overall = "TBD"
    elif "FAIL" in all_sts:
        overall = "FAIL"
    elif core_st == "WARN" or res_v == "WARN":
        overall = "TBD"
    elif core_st == "TBD" or res_v == "TBD":
        overall = "TBD"
    elif core_st == "PASS" and res_v == "PASS":
        overall = "PASS"
    else:
        overall = "TBD"
    if args.strict and "WARN" in all_sts and overall != "FAIL":
        overall = "FAIL"

    notes = []
    for c in R.checks:
        if c["status"] in ("FAIL", "WARN", "TBD"):
            notes.append("%s/%s=%s" % (c["section"], c["name"], c["status"]))
    notes = notes[:12]

    print("=== accept_stateB_541n.py @ %s ===" % ts)
    print("EV=%s tier=%s ev_has_any=%s strict=%s" % (ev, args.tier, ev_has_any, args.strict))
    for c in R.checks:
        line = "%-4s %-16s %s | expected=%s | observed=%s" % (
            c["status"], c["section"], c["name"], c["expected"][:70], c["observed"][:90])
        if c["note"]:
            line += " | note=" + c["note"][:110]
        print(line)
    print("--- summary ---")
    print("CORE_STATUS=%s RESIDUAL=%s FIVE_TOOL=%s GPU=%s" % (core_st, res_v, five_v, gpu_v))
    print("OVERALL I541N_WINDOW_RESULT=%s" % overall)
    rc = rc_for(overall)
    print("EXIT_CODE=%d" % rc)

    if args.write:
        write_verdicts(ev, overall, five_v, gpu_v, res_v, cpu_info, R, notes, ts, args.tier)
        print("WROTE=%s/{five_tool/5TOOL_StateB_VERDICT.txt,gpu/GPU_REGRESS_VERDICT.txt,RESULT_541N_WINDOW.txt}" % ev)

    if args.json_out:
        with open(args.json_out, "w", encoding="utf-8") as f:
            json.dump({
                "schema": "stateB-eval-i1834/v1",
                "ts": ts, "ev": ev, "tier": args.tier,
                "expected_sig": args.expected_sig,
                "overall": overall, "rc": rc_for(overall), "core_status": core_st,
                "five_tool_verdict": five_v, "gpu_verdict": gpu_v,
                "residual_verdict": res_v,
                "cpu_info": cpu_info,
                "counts": count_status(R.checks),
                "checks": R.checks,
            }, f, ensure_ascii=False, indent=1)

    return rc_for(overall)


if __name__ == "__main__":
    sys.exit(main())
