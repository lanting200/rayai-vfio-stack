#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""eval_stateA_541n.py — State A (Phase 1 A档) evidence evaluator (DRAFT, i1491).

Reads an evidence directory laid out per i1423 §3 contract + this driver's
additive files (see A_WINDOW_COLLECT_EVAL_DRIVER_541N.md), runs the State A
threshold checks, and (optionally) writes verdict files back into the evidence
dir.  Pure stdlib; no network; no qemu; read-only except --write.

Sections:
  preflight        i1445 preflight_541n.py output (pre-window go/no-go)
  host_invariants  host invariants (vfio/locks/ports/ARX/Kali/disk.stat/run.sh)
  gate_whitelist   QEMU 10.2.1 + cmdline token match (NO hardcoded pid)
  cpu_identity     State A gate + systeminfo/Coreinfo64/CPU-Z/CPUID/WMI type4
  five_tool        nohv33(28P/2S/0F; O-W1-6 A档口径) pafish64(0F) hvdet64(3/4) vmp(1/0/0) alk
  gpu              4x10de Code 0 / nvidia-smi rc=0 / CUDA 8388608 mismatches=0
  residual         post-window residual check (locks/qemu/ports/vfio)

Exit codes (v2 i1526): 0=PASS(core+residual), 1=FAIL (incl. --strict WARN->FAIL),
3=EV_DIR_MISSING, 4=WARN/TBD (non-strict), 5=CLI/argparse usage error.
Old v1 returned 2 for both argparse errors and WARN/TBD -> ambiguous; v2 splits them.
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


BRAND_DEFAULT = "Intel(R) Xeon(R) CPU           L5630  @ 2.13GHz"
SIG_PRE_C1 = 0x000306D2
SIG_POST_C1 = 0x00040671
SIG_WESTMERE_CB4 = 0x000206C2
ALLOWED_SIGS = {SIG_PRE_C1, SIG_POST_C1, SIG_WESTMERE_CB4}
ALLOWED_DECODED = {(6, 61, 2), (6, 71, 1), (6, 44, 2)}
TIER_CANONICAL = "XSAVE_EXPOSED"
QEMU_VERSION_NEEDLE = "10.2.1"
QEMU_SHA_PIN = "0d87c85c1048193d224f8ae51b108fda7451ee7d702f3167e421eb357d8061ed"
GATE_NAME = "win11-vfio541"
GATE_MACHINE_PREFIX = "pc-q35-10.2"
GATE_SMP = "8,sockets=1,cores=4,threads=2"
GATE_DISK_RE = re.compile(r"/root/vfio541-(?:native|work-[0-9][0-9-]*)/system\.qcow2")
GATE_MAX_BASIC_LEAF = 0xB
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
    """CPU-Z CPUID display normalization across report formats (i1868).

    CPU-Z reports seen in this task:
      legacy (i1736 fixture):  CPUID 6.47.1      + Extended CPUID 6.47
      CPU-Z 2.12 (i1845 run):  CPUID 6.7.1       + Extended CPUID 6.47
    Intel signature semantics: full model = base_model | (ext_model << 4).
    In the 2.12 format the CPUID line carries family.base_model.stepping while
    the "Extended CPUID" line carries family.full_model (0x47 for i7-5775C,
    sig 0x00040671; 0x2C for CB-4 Westmere L5630, sig 0x000206C2 -> CPUID 6.C.2
    + Extended CPUID 6.2C -> (6,44,2)).  Recombine ONLY when the CPUID model equals the low
    nibble of the extended model and the extended model is >= 0x10; otherwise
    keep the legacy tuple unchanged (already the full model).  Values are still
    compared against decode_sig(sig_from_probe); tampered values FAIL.
    Returns (tuple|None, source_label).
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
    sts = [c["status"] for c in checks]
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
    sec = "preflight"
    p = os.path.join(ev, "preflight", "preflight_541n_pre.txt")
    if not os.path.exists(p):
        R.add(sec, "preflight_file", "FAIL" if ev_has_any else "TBD",
              "preflight/preflight_541n_pre.txt", "MISSING",
              "i1445 preflight 未跑/未归档 -> fail-closed")
        return
    txt = read_text_auto(p)
    m = re.search(r"TOTAL\s+(\d+)\s+PASS\s+(\d+)\s+FAIL\s+(\d+)\s+WARN\s+(\d+)\s+INFO\s+(\d+)", txt)
    if not m:
        R.add(sec, "preflight_summary", "FAIL", "TOTAL ... FAIL 0", "UNPARSEABLE")
        return
    total, pas, fail, warn, info = map(int, m.groups())
    R.add(sec, "preflight_summary", "PASS" if fail == 0 else "FAIL",
          "FAIL=0", f"TOTAL={total} PASS={pas} FAIL={fail} WARN={warn} INFO={info}")
    fail_lines = [l for l in txt.splitlines() if re.match(r"^\s*FAIL\s+", l)]
    R.add(sec, "preflight_no_FAIL_lines", "PASS" if not fail_lines else "FAIL",
          "0 FAIL lines", f"{len(fail_lines)} FAIL lines",
          "; ".join(fail_lines[:3]))
    for key in ("locks.no_flock_holder", "proc.no_qemu_swtpm",
                "net.loopback_ports_free", "vfio.4x_vfio_pci_group46",
                "workcopy.run_sh_sha_state", "devirt.cpu_tokens_present",
                "devirt.smbios_count_31", "devirt.dry_argv",
                "devirt.invariants_unchanged"):
        ok = re.search(rf"^\s*PASS\s+{re.escape(key)}\b", txt, re.M) is not None
        if not ok and key == "devirt.smbios_count_31":
            # i1562: value-agnostic smbios-count alias for re-anchored preflights.
            # Accepts canonical 'devirt.smbios_count' (any expected count: 31/36/37/38/39/43...),
            # legacy 'devirt.smbios_count_<N>' and 'routec.smbios_count_<N>'.
            # Output key stays 'key:devirt.smbios_count_31' -> RESULT schema unchanged.
            ok = re.search(r"^\s*PASS\s+(?:devirt|routec)\.smbios_count(?:_\d+)?\b", txt, re.M) is not None
        R.add(sec, f"key:{key}", "PASS" if ok else "FAIL",
              f"PASS {key}", "found" if ok else "MISSING")


def eval_host_invariants(ev, R, ev_has_any):
    sec = "host_invariants"
    p = os.path.join(ev, "host_invariants.txt")
    if not os.path.exists(p):
        R.add(sec, "host_invariants_file", "FAIL" if ev_has_any else "TBD",
              "host_invariants.txt", "MISSING")
        return
    txt = read_text_auto(p)
    kv = parse_kv(txt)
    checks = [
        ("PUBLIC_LISTEN_COUNT", "0", lambda v: v is not None and to_int(v) == 0),
        ("VFIO_4X_OK", "1", lambda v: v == "1"),
        ("GROUP46_COUNT", "4", lambda v: to_int(v) == 4),
        ("DEV_VFIO46", "1", lambda v: v == "1"),
        ("DEV_KVM", "1", lambda v: v == "1"),
        ("ARX_ACTIVE", "active", lambda v: (v or "").lower() == "active"),
        ("ARX_HTTP", "307", lambda v: (v or "") == "307"),
        ("KALI_CHROOT", "KALI_OK", lambda v: v == "KALI_OK"),
        ("DISK_STAT_MATCH", "1", lambda v: v == "1"),
    ]
    for key, exp, fn in checks:
        v = kv.get(key)
        R.add(sec, key, "PASS" if fn(v) else "FAIL", exp, v if v is not None else "MISSING")
    # raw listen lines: forbid public bind of forbidden ports
    bad = []
    for ln in txt.splitlines():
        if "LISTEN" not in ln:
            continue
        if re.search(r"(0\.0\.0\.0|\[::\]|\*):(?:5901|33389|45987|3389|5985)\b", ln):
            bad.append(ln.strip())
    R.add(sec, "forbidden_public_listen", "PASS" if not bad else "FAIL",
          "none of 5901/33389/45987/3389/5985 on wildcard", f"{len(bad)} hits",
          "; ".join(bad[:2])[:160])
    rsha = kv.get("RUN_SH_SHA", "")
    R.add(sec, "run_sh_sha_recorded", "PASS" if re.fullmatch(r"[0-9a-f]{64}", rsha or "") else "FAIL",
          "64-hex run.sh sha", rsha or "MISSING")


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
        miss = sorted({"Westmere-v2", "kvm=off", "-hypervisor", "pmu=on"} - toks)
        if miss:
            reasons.append("cpu_tokens_missing:" + ",".join(miss))
        # i1815 O-W1-1 A案: A档 = -vmx (+vmx 已从必需 token 移除；-vmx token 必须显式存在)
        if "-vmx" not in toks:
            reasons.append("cpu_minus_vmx_token_missing")
        model_ok = ("model=44" in toks and "stepping=2" in toks)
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
          "QEMU 10.2.1 + cmdline tokens match (A档 -vmx required; +vmx removed)", "match" if ok else "reasons=" + ",".join(reasons),
          "no hardcoded pid; pid=%s" % meta.get("pid"))
    R.add(sec, "gate_proc_meta", "PASS",
          "record", "pid=%s cpu_tokens=%s smbios=%s" % (meta.get("pid"), meta.get("cpu_tokens"), meta.get("smbios_count")))
    return proc


def eval_cpu_identity(ev, R, ev_has_any, expected_brand, expected_sig):
    sec = "cpu_identity"
    vmx = os.path.join(ev, "nested", "StateA", "vmx")

    def need_file(name, section=sec, label=None):
        p = os.path.join(vmx, name) if not os.path.isabs(name) else name
        if not os.path.exists(p):
            R.add(section, label or ("file:" + name), "FAIL" if ev_has_any else "TBD",
                  name, "MISSING")
            return None
        return p

    # ---- State A gate (bcdedit/VBS)
    sg = os.path.join(ev, "state_gate_StateA.txt")
    if not os.path.exists(sg):
        R.add(sec, "state_gate_file", "FAIL" if ev_has_any else "TBD", "state_gate_StateA.txt", "MISSING")
    else:
        txt = read_text_auto(sg)
        kv = parse_kv(txt)
        hl = kv.get("STATE_HYPERVISORLAUNCHTYPE")
        if hl is None:
            m = re.search(r"hypervisorlaunchtype\s+(\S+)", txt, re.I)
            hl = m.group(1) if m else None
        hl_ok = hl is not None and hl.strip().lower() in ("off", "关闭")
        R.add(sec, "state_hypervisorlaunchtype_off", "PASS" if hl_ok else "FAIL",
              "Off", hl if hl is not None else "MISSING")
        vbs = kv.get("STATE_VBS_STATUS")
        if vbs is None:
            m = re.search(r"VirtualizationBasedSecurityStatus\s*:\s*(\d+)", txt)
            vbs = m.group(1) if m else None
        R.add(sec, "state_vbs_status_0", "PASS" if to_int(vbs) == 0 else "FAIL",
              "0", vbs if vbs is not None else "MISSING")
        secs = kv.get("STATE_SECURITY_SERVICES_RUNNING")
        if secs is None:
            m = re.search(r"SecurityServicesRunning\s*:\s*(.*)", txt)
            secs = m.group(1).strip() if m else None
        if secs is None:
            R.add(sec, "state_security_services_running", "FAIL", "no HVCI(2)", "MISSING")
        else:
            nums = re.findall(r"\d+", secs)
            R.add(sec, "state_security_services_running",
                  "PASS" if "2" not in nums else "FAIL", "HVCI(2) absent", secs or "{}")

    sig_from_probe = None
    brand_from_probe = None
    hv_bit = None
    vmx_bit = None
    maxleaf = None

    # ---- cpuid_probe.txt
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
                  "0", str(hv_bit))
            R.add(sec, "cpuid_vmx_bit_1", "PASS" if vmx_bit == 0 else "FAIL",
                  "0", str(vmx_bit))
            if expected_sig and expected_sig.lower() != "auto":
                try:
                    expv = int(expected_sig, 16)
                    R.add(sec, "cpuid_signature_expected", "PASS" if sig_from_probe == expv else "FAIL",
                          "0x%08X" % expv, "0x%08X" % sig_from_probe)
                    exp_phase = ("pre-C-1" if expv == SIG_PRE_C1
                                 else ("post-C-1" if expv == SIG_POST_C1
                                       else ("A档-CB4-Westmere" if expv == SIG_WESTMERE_CB4
                                             else "other")))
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
                if sig_from_probe == SIG_WESTMERE_CB4:
                    R.add(sec, "cpuid_signature_c1_phase", "PASS",
                          "A档 CB-4 Westmere identity 0x%08X under auto" % SIG_WESTMERE_CB4,
                          "0x%08X" % sig_from_probe)
                elif sig_from_probe == SIG_POST_C1:
                    R.add(sec, "cpuid_signature_c1_phase", "PASS",
                          "post-C-1 (0x%08X) under auto" % SIG_POST_C1,
                          "0x%08X" % sig_from_probe)
                elif sig_from_probe == SIG_PRE_C1:
                    R.add(sec, "cpuid_signature_c1_phase", "WARN",
                          "A档 CB-4 expected 0x%08X (pass --expected-sig 000206c2)" % SIG_WESTMERE_CB4,
                          "0x%08X (pre-C-1: C-1 not applied)" % sig_from_probe,
                          "auto hit pre-C-1 signature -> annotated pre-C-1, NOT a PASS; "
                          "for the A档 CB-4 window set --expected-sig 000206c2")
                else:
                    R.add(sec, "cpuid_signature_c1_phase", "FAIL",
                          "0x%08X|0x%08X|0x%08X" % (SIG_PRE_C1, SIG_POST_C1, SIG_WESTMERE_CB4),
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
                  "no known hypervisor vendor", repr(vend) if not bad_v else "vendor=" + ",".join(bad_v))
        else:
            R.add(sec, "cpuid_leaf_40000000", "PASS", "record", "leaf line absent (abbreviated probe)")
        mb = re.search(r"BRAND=\[(.*?)\]", txt)
        if mb:
            brand_from_probe = mb.group(1).strip()
            R.add(sec, "cpuid_brand", "PASS" if brand_from_probe == expected_brand else "FAIL",
                  expected_brand, brand_from_probe)

    # ---- systeminfo
    sp = need_file("systeminfo.txt")
    if sp:
        txt = read_text_auto(sp)
        low = txt.lower()
        hyp_det = ("hypervisor has been detected" in low or
                   "已检测到虚拟机监控程序" in txt or "检测到虚拟机监控程序" in txt)
        # i1815 O-W1-1 A案: A档 -vmx -> systeminfo 期望 No (zh 否)
        no_mm = (re.search(r"VM\s*Monitor Mode Extensions\s*:\s*No\b", txt, re.I) is not None or
                 re.search(r"(?:VM\s*|虚拟机\s*)监视器模式扩展\s*[:：]\s*否", txt) is not None)
        no_vf = (re.search(r"Virtualization Enabled In Firmware\s*:\s*No\b", txt, re.I) is not None or
                 re.search(r"固件中已启用虚拟化\s*[:：]\s*否", txt) is not None)
        R.add(sec, "systeminfo_vm_monitor_mode_yes", "PASS" if no_mm else "FAIL",
              "VM Monitor Mode Extensions: No (or zh 否) [A档 -vmx]", "found" if no_mm else "MISSING")
        R.add(sec, "systeminfo_virt_firmware_yes", "PASS" if no_vf else "FAIL",
              "Virtualization Enabled In Firmware: No (or zh 否) [A档 -vmx]", "found" if no_vf else "MISSING")
        R.add(sec, "systeminfo_no_hypervisor_detected", "PASS" if not hyp_det else "FAIL",
              "no 'hypervisor has been detected'", "detected" if hyp_det else "absent")

    # ---- win32_processor (SMBIOS type4 / WMI)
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
              "PASS" if to_bool(kv.get("VMMonitorModeExtensions")) is False else "FAIL",
              "False", kv.get("VMMonitorModeExtensions", "MISSING"))
        R.add(sec, "wmi_virt_firmware_true",
              "PASS" if to_bool(kv.get("VirtualizationFirmwareEnabled")) is False else "FAIL",
              "False", kv.get("VirtualizationFirmwareEnabled", "MISSING"))
        R.add(sec, "wmi_clocks_record", "PASS", "record",
              "MaxClockSpeed=%s CurrentClockSpeed=%s" % (kv.get("MaxClockSpeed", "NA"), kv.get("CurrentClockSpeed", "NA")))

    # ---- coreinfo
    ci = need_file("coreinfo_vmx.txt")
    if ci:
        txt = read_text_auto(ci)
        vmx_ok = re.search(r"(?m)^VMX\s+-\s+Supports Intel hardware-assisted virtualization", txt) is not None
        hyp_present = re.search(r"(?m)^HYPERVISOR\s+\*\s+Hypervisor is present", txt) is not None
        hyp_absent = re.search(r"(?m)^HYPERVISOR\s+-\s+Hypervisor is present", txt) is not None
        R.add(sec, "coreinfo_vmx_star", "PASS" if vmx_ok else "FAIL",
              "VMX - Supports Intel hardware-assisted virtualization [A档 -vmx]",
              "found" if vmx_ok else "MISSING")
        R.add(sec, "coreinfo_hypervisor_absent",
              "PASS" if (hyp_absent and not hyp_present) else "FAIL",
              "HYPERVISOR - Hypervisor is present",
              ("PRESENT" if hyp_present else ("ABSENT" if hyp_absent else "UNKNOWN")))
        ept = re.search(r"(?m)^EPT\s+\*\s+", txt) is not None
        urg = re.search(r"(?m)^URG\s+\*\s+", txt) is not None
        R.add(sec, "coreinfo_ept_urg_record", "PASS", "record", "EPT=%s URG=%s" % (ept, urg))

    # ---- cpuz report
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
        R.add(sec, "cpuz_vtx", "PASS" if instr and not re.search(r"VT-x", instr) else "FAIL",
              "Instructions absent VT-x [A档 -vmx]", instr[:100] if instr else "MISSING")
        if cpuid_line and sig_from_probe is not None:
            dec = decode_sig(sig_from_probe)
            norm_sig, norm_src = normalize_cpuz_cpuid(cpuid_line, cpuid_ext)
            R.add(sec, "cpuz_cpuid_matches_signature",
                  "PASS" if norm_sig == dec else "FAIL",
                  "family.model.stepping=%d.%X.%X" % dec,
                  "%s.%X.%X" % norm_sig,
                  "normalized from %s.%X.%X via %s" % (
                      cpuid_line[0], cpuid_line[1], cpuid_line[2], norm_src)
                  if norm_src == "cpuid+ext" else "")
        else:
            R.add(sec, "cpuz_cpuid_matches_signature", "FAIL",
                  "CPUID line", cpuid_line if cpuid_line else "MISSING")
    sig_phase = "TBD"
    if sig_from_probe is not None:
        sig_phase = ("pre-C-1" if sig_from_probe == SIG_PRE_C1
                     else ("post-C-1" if sig_from_probe == SIG_POST_C1
                           else ("A档-CB4-Westmere" if sig_from_probe == SIG_WESTMERE_CB4
                                 else "other")))
    return {"sig": sig_from_probe, "hv_bit": hv_bit, "vmx_bit": vmx_bit,
            "brand": brand_from_probe or wmi_name, "wmi_pid": wmi_pid, "maxleaf": maxleaf,
            "sig_phase": sig_phase}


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


def eval_five_tool(ev, R, ev_has_any, alk_allow_hv_drv):
    sec = "five_tool"
    ft = os.path.join(ev, "five_tool")
    files = {
        "nohv33": "StateA_nohv33.out",
        "pafish64": "StateA_pafish64.out",
        "hvdet64": "StateA_hvdet64.out",
        "vmpcheck": "StateA_vmpcheck.out",
        "alkhaser": "StateA_alkhaser.out",
    }
    texts = {}
    missing = False
    for tool, fn in files.items():
        p = os.path.join(ft, fn)
        if not os.path.exists(p):
            R.add(sec, f"{tool}:file", "FAIL" if ev_has_any else "TBD", fn, "MISSING")
            missing = True
            continue
        raw = read_text_auto(p)
        if not raw.strip():
            R.add(sec, f"{tool}:file", "FAIL", "non-empty", "EMPTY")
            missing = True
            continue
        texts[tool] = clean_winrm(raw)

    # uptime prerequisite >=13 min (from any tool output)
    uptimes = []
    for t in texts.values():
        uptimes += [int(x) for x in re.findall(r"UPTIME_MIN=(\d+)", t)]
    if uptimes:
        up = min(uptimes)
        R.add(sec, "uptime_min_ge_13", "PASS" if up >= 13 else "FAIL",
              ">=13", str(up))
    elif texts:
        R.add(sec, "uptime_min_ge_13", "FAIL", ">=13", "MISSING")

    # ---- nohv33 (A档 O-W1-6 口径: 28P/2S/0F; 30P/0S 条件化驱动为后续单列项)
    if "nohv33" in texts:
        n = parse_nohv_section(texts["nohv33"])
        if "count" not in n:
            R.add(sec, "nohv33:counts", "FAIL", "NOHV COUNT=39 PASS=28 FAIL=0 SKIP=2", "UNPARSEABLE")
        else:
            obs = "COUNT=%d PASS=%d FAIL=%d SKIP=%d" % (n["count"], n["pass"], n["fail"], n["skip"])
            ok = (n["count"] == 39 and n["pass"] == 28 and n["fail"] == 0 and n["skip"] == 2)
            note = ""
            if n["pass"] == 30 and n["skip"] == 0:
                note = "30P/0S = XSAVE_EXPOSED/条件化驱动输出 -> out of A档 28P/2S/0F 口径 (O-W1-6), not accepted"
            R.add(sec, "nohv33:counts", "PASS" if ok else "FAIL",
                  "COUNT=39 PASS=28 FAIL=0 SKIP=2", obs, note)
            skip_ok = (len(n["skip_lines"]) == 2 and
                       all(("xsetbv_detected_" in sl and "no XSAVE" in sl) for sl in n["skip_lines"]))
            R.add(sec, "nohv33:no_fail_skip_lines",
                  "PASS" if (not n["fail_lines"] and skip_ok) else "FAIL",
                  "no FAIL lines; exactly 2 SKIP lines (xsetbv no XSAVE)",
                  "fail=%d skip=%d" % (len(n["fail_lines"]), len(n["skip_lines"])),
                  "; ".join((n["fail_lines"] + n["skip_lines"])[:3]))
        tail = n.get("tail") or {}
        if "g_t1" in tail:
            R.add(sec, "nohv33:tail_g_t1", "PASS" if 1 <= tail["g_t1"] <= 500 else "FAIL",
                  "1 <= g_t1 <= 500", str(tail["g_t1"]))
            g3 = tail.get("g_t3")
            R.add(sec, "nohv33:tail_g_t3_range", "PASS" if g3 is not None and 1 <= g3 <= 500 else "FAIL",
                  "1 <= g_t3 <= 500", str(g3))
        else:
            R.add(sec, "nohv33:tail_raw", "FAIL", "7 hex tail values", "MISSING/UNPARSEABLE",
                  "tail raw hex=%s" % n.get("tail_hex"))
        R.add(sec, "nohv33:msrhit", "PASS" if n.get("msrhit") == "00000000" else "FAIL",
              "MSRHIT 00000000", str(n.get("msrhit")))
        R.add(sec, "nohv33:done", "PASS" if n.get("done") else "FAIL", "DONE", "found" if n.get("done") else "MISSING")

    # ---- pafish64
    if "pafish64" in texts:
        p = parse_pafish_section(texts["pafish64"])
        if "lines" not in p:
            R.add(sec, "pafish64:counts", "FAIL", "PAFISH_LINES=89 OK=52 TRACED=6 FAIL=0", "UNPARSEABLE")
        else:
            obs = "LINES=%d OK=%d TRACED=%d FAIL=%d" % (p["lines"], p["ok"], p["traced"], p["fail"])
            ok = (p["lines"] == 89 and p["ok"] == 52 and p["traced"] == 6 and p["fail"] == 0 and not p["fail_items"])
            R.add(sec, "pafish64:counts", "PASS" if ok else "FAIL",
                  "LINES=89 OK=52 TRACED=6 FAIL=0", obs,
                  ("fail_items=" + ",".join(p["fail_items"])) if p["fail_items"] else "")
        req = ["Checking the difference between CPU timestamp counters (rdtsc)",
               "Checking the difference between CPU timestamp counters (rdtsc) forcing VM exit"]
        for r in req:
            hit = None
            for it in p.get("items", []):
                if r.lower() in it["name"].lower():
                    hit = it
                    break
            if hit is None:
                R.add(sec, "pafish64:req:" + r[-34:], "FAIL", "required rdtsc OK line", "MISSING")
            else:
                R.add(sec, "pafish64:req:" + r[-34:], "PASS" if hit["class"] == "OK" else "FAIL",
                      "OK", hit["result"])

    # ---- hvdet64
    if "hvdet64" in texts:
        h = parse_hvdet_section(texts["hvdet64"])
        allowed = ["[Profiling CPUID against FYL2XP1]"]
        extra = [d for d in h["detected"] if d not in allowed]
        if h["n"] != 4:
            st, note = "FAIL", "n=%d expected 4" % h["n"]
        elif h["passed"] < 3:
            st, note = "FAIL", "passed=%d < 3" % h["passed"]
        elif h["passed"] == 3 and h["detected"] == allowed:
            st, note = "PASS", "3/4 (FYL2XP1 known residual)"
        elif h["passed"] == 4 and not h["detected"]:
            st, note = "PASS", "4/4 (better than baseline; record)"
        elif extra:
            st, note = "FAIL", "unexpected Detected: " + ",".join(extra)
        else:
            st, note = "FAIL", "combination not in baseline: passed=%d detected=%s" % (h["passed"], h["detected"])
        R.add(sec, "hvdet64:passed_detected", st,
              "Passed=3 Detected=[Profiling CPUID against FYL2XP1] (4/4 also accepted)",
              "Passed=%d Detected=%s (n=%d)" % (h["passed"], h["detected"], h["n"]), note)

    # ---- vmpcheck_p1
    if "vmpcheck" in texts:
        v = parse_vmp_section(texts["vmpcheck"])
        f = v["fields"]
        if "0xdeadc0de" in texts["vmpcheck"].lower() or "deadc0de" in texts["vmpcheck"].lower():
            R.add(sec, "vmpcheck:abort", "FAIL", "no abort", "0xDEADC0DE present")
        if not f:
            R.add(sec, "vmpcheck:fields", "FAIL", "IsProtected/IsVM/IsDebugger", "UNPARSEABLE/EMPTY")
        for k, ev_v in (("IsProtected", 1), ("IsVM", 0), ("IsDebugger", 0)):
            got = f.get(k)
            R.add(sec, "vmpcheck:" + k, "PASS" if got == ev_v else "FAIL",
                  str(ev_v), str(got) if got is not None else "MISSING")

    # ---- al-khaser
    if "alkhaser" in texts:
        a = parse_alk_section(texts["alkhaser"])
        anom = {}
        ap = os.path.join(ft, "StateA_anomaly.txt")
        if os.path.exists(ap):
            anom = parse_anomaly(read_text_auto(ap))
        snap_cond = alk_allow_hv_drv or any("indirectkmd" in x.lower() and "running" in x.lower()
                                            for x in anom.get("drv", []))
        if "analysis_done" not in a:
            R.add(sec, "alkhaser:analysis_done", "FAIL", "ALK_ANALYSIS_DONE=1", "MISSING")
        else:
            R.add(sec, "alkhaser:analysis_done", "PASS" if a.get("analysis_done") == 1 else "FAIL",
                  "1", str(a.get("analysis_done")))
        if "total_lines" not in a:
            R.add(sec, "alkhaser:total_lines", "FAIL", "270", "MISSING")
        else:
            R.add(sec, "alkhaser:total_lines", "PASS" if a["total_lines"] == 270 else "FAIL",
                  "270", str(a["total_lines"]))
        bad_lines = a.get("bad_lines_short", [])
        if "bad" in a:
            R.add(sec, "alkhaser:bad_count_consistent",
                  "PASS" if a["bad"] == len(bad_lines) else "FAIL",
                  "BAD_COUNT == listed BAD lines", "BAD_COUNT=%d listed=%d" % (a["bad"], len(bad_lines)))
            R.add(sec, "alkhaser:bad_count_baseline",
                  "PASS" if a["bad"] in (2, 3) else "FAIL",
                  "in {2,3}", str(a["bad"]))
        for key in bad_lines:
            lk = norm(key)
            if lk in ALK_ENV_ALLOW:
                R.add(sec, "alkhaser:bad:" + key, "PASS", "allowlist(env/WinRM no-input)", key)
            elif lk in ALK_SNAP_ALLOW:
                R.add(sec, "alkhaser:bad:" + key,
                      "PASS" if snap_cond else "FAIL",
                      "allowlist only if snapshot-ID2/IndirectKmd condition", key,
                      "condition met" if snap_cond else "no IndirectKmd evidence and --alk-allow-hyperv-driver-objects not set")
            elif lk in ALK_LOAD_ALLOW:
                R.add(sec, "alkhaser:bad:" + key, "WARN",
                      "load-sensitive: should be GOOD in quiet window", key,
                      "quiet-window retest required")
            else:
                R.add(sec, "alkhaser:bad:" + key, "FAIL",
                      "not in allowlist", key,
                      "new non-allowlist BAD -> fail-closed (known residual firmware_ACPI/QEMU ACPI items still FAIL unless owner adjudicated)")
        # CPU lines (only enforce those captured in output)
        for label, rx in (("cpuid_hypervisor_bit", r"hypervisor field is set|hypervisor bit in cpuid"),
                          ("cpuid_hypervisor_vendor", r"hypervisor vendor"),
                          ("rdtsc_locky", r"RDTSC Locky trick"),
                          ("rdtsc_vmexit", r"RDTSC which force a VM Exit")):
            for k, v in a.get("verdicts", {}).items():
                if re.search(rx, k, re.I):
                    if v == "GOOD":
                        R.add(sec, "alkhaser:cpu:" + label, "PASS", "GOOD", "GOOD")
                    elif label == "rdtsc_locky":
                        R.add(sec, "alkhaser:cpu:" + label, "WARN", "GOOD", "BAD",
                              "load-sensitive")
                    else:
                        R.add(sec, "alkhaser:cpu:" + label, "FAIL", "GOOD", "BAD")
                    break

    fchecks = R.section_checks(sec)
    verdict = status_of(fchecks)
    if verdict not in ("PASS", "WARN", "FAIL"):
        verdict = "TBD"
    R.add(sec, "five_tool_verdict", "PASS" if verdict == "PASS" else ("WARN" if verdict == "WARN" else ("FAIL" if verdict == "FAIL" else "TBD")),
          "PASS/WARN/FAIL", verdict)
    return verdict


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
    p = os.path.join(ev, "preflight", "residual_check.txt")
    if not os.path.exists(p):
        R.add(sec, "residual_file", "TBD", "preflight/residual_check.txt", "MISSING",
              "post-window residual not collected")
        return "TBD"
    txt = read_text_auto(p)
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
                 "cpu_identity", "five_tool", "gpu")


def evidence_has_any(ev):
    marks = [
        "gate_proc.json", "host_invariants.txt", "state_gate_StateA.txt",
        os.path.join("preflight", "preflight_541n_pre.txt"),
        os.path.join("preflight", "residual_check.txt"),
        os.path.join("five_tool", "StateA_nohv33.out"),
        os.path.join("gpu", "status_first.txt"),
        os.path.join("nested", "StateA", "vmx", "cpuid_probe.txt"),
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
    cnt = count_status(fc)
    with open(os.path.join(ft, "5TOOL_StateA_VERDICT.txt"), "w", encoding="utf-8") as f:
        f.write("5TOOL_VERDICT=%s\n" % five_v)
        f.write("ADG_DECISION=%s\n" % five_v)
        f.write("tier=%s\nstate=StateA\nts=%s\n" % (tier, ts))
        f.write("checks_pass=%d checks_warn=%d checks_fail=%d\n" % (cnt["PASS"], cnt["WARN"], cnt["FAIL"]))
        for c in fc:
            f.write("%s\t%s\texpected=%s\tobserved=%s%s\n" % (
                c["status"], c["name"], c["expected"], c["observed"],
                ("\tnote=" + c["note"]) if c["note"] else ""))
    gd = os.path.join(ev, "gpu")
    os.makedirs(gd, exist_ok=True)
    gc = R.section_checks("gpu")
    gcnt = count_status(gc)
    with open(os.path.join(gd, "GPU_REGRESS_VERDICT.txt"), "w", encoding="utf-8") as f:
        f.write("GPU_REGRESS=%s\nts=%s\nstate=StateA\n" % (gpu_v, ts))
        f.write("checks_pass=%d checks_warn=%d checks_fail=%d\n" % (gcnt["PASS"], gcnt["WARN"], gcnt["FAIL"]))
        for c in gc:
            f.write("%s\t%s\texpected=%s\tobserved=%s%s\n" % (
                c["status"], c["name"], c["expected"], c["observed"],
                ("\tnote=" + c["note"]) if c["note"] else ""))
    # RESULT_541N_WINDOW.txt (i1423 §3.2 minimal fields)
    nohv_obs = find_obs(R, "five_tool", "nohv33:counts") or "TBD"
    mm = re.search(r"PASS=(\d+) FAIL=(\d+) SKIP=(\d+)", nohv_obs)
    five_counts = ("%sP/%sS:%sF" % (mm.group(1), mm.group(3), mm.group(2))) if mm else "TBD"
    five_line = "StateA:%s | gate=%s" % (five_counts, five_v)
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
        f.write("state_evidence=StateA:yes StateB:no\n")
        f.write("tier=%s\n" % tier)
        f.write("five_tool=%s\n" % five_line)
        f.write("cpu_identity=%s\n" % cpu_line)
        f.write("cpu_sig_phase=%s\n" % (cpu_info.get("sig_phase") or "TBD"))
        f.write("gpu=%s\n" % gpu_line)
        f.write("nested=vmx:%s wsl2:no hyperv_vm:no\n" %
                ("yes" if vm == 1 else ("no" if vm is not None else "TBD")))
        f.write("bench_539=TBD\n")
        f.write("rollback_verified=%s\n" % ("yes" if res_v == "PASS" else "no"))
        f.write("notes=%s\n" % ("; ".join(notes)[:900] if notes else "none"))
    return five_line, cpu_line, gpu_line


def main(argv=None):
    ap = _CLIParser(description="State A (A档) evidence evaluator (i1491 draft)")
    ap.add_argument("--ev", required=True, help="evidence directory (i1423 §3 layout)")
    ap.add_argument("--write", action="store_true", help="write verdict files into --ev")
    ap.add_argument("--strict", action="store_true", help="treat WARN as FAIL")
    ap.add_argument("--expected-sig", default="000206c2",
                    help="default 000206c2 (A档 CB-4 Westmere-v2 model=44/step=2 identity; i2080) "
                         "| 000306d2 | 00040671 | auto")
    ap.add_argument("--expected-brand", default=BRAND_DEFAULT)
    ap.add_argument("--alk-allow-hyperv-driver-objects", action="store_true",
                    help="allow al-khaser 'Hyper-V driver objects' BAD (snapshot-ID2 evidence)")
    ap.add_argument("--json-out", default="")
    ap.add_argument("--tier", default=TIER_CANONICAL, choices=[TIER_CANONICAL],
                    help="A档 gate tier (canonical XSAVE_EXPOSED; O-W1-6 A档口径 = nohv33 28P/2S/0F; "
                         "30P/0S 条件化驱动 = 后续单列项 -> FAIL)")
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
    five_v = eval_five_tool(ev, R, ev_has_any, args.alk_allow_hyperv_driver_objects)
    gpu_v = eval_gpu(ev, R, ev_has_any)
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

    # print report
    print("=== eval_stateA_541n.py @ %s ===" % ts)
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
        print("WROTE=%s/{five_tool/5TOOL_StateA_VERDICT.txt,gpu/GPU_REGRESS_VERDICT.txt,RESULT_541N_WINDOW.txt}" % ev)

    if args.json_out:
        with open(args.json_out, "w", encoding="utf-8") as f:
            json.dump({
                "schema": "stateA-eval-i1491/v1",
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
