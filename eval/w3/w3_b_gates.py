#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""w3_b_gates.py — W3 Phase 2 B 档窗内闸口解析器 (i1855)

只读解析 evidence 目录里的 B 档证据，打印 PASS/FAIL 行并给出退出码
(0=PASS, 1=FAIL, 2=用法/文件缺失)。口径与 i1834 的 B 档 evaluator
(accept_stateB_w3_541n.draft.py, sha e61d65ca) 的对应 section 一致：
不放宽、不改门限，仅供宿主编排 w3_b_window_exec.sh 在窗内「中途」判闸
（最终裁决仍由 i1848/scripts/w3_b_judge.py → evaluator 给出）。

子命令：
  w2ev <file>                        W2 539 通过证据 schema (kv 或 json) fail-closed
  hostinv <file> <runsh_sha> <qemu_sha>   host_invariants.txt 必填键
  gate_proc <json> <brand> <qemu_sha>     gate_proc.json + cmdline token（B档 +vmx）
  vmx <ev>                           nested/StateB_pre/vmx 五件（+vmx 侧 8 处）
  wsl <ev>                           wsl2/probe_wsl.txt
  hyperv <ev>                        nested/StateB_hyperv/{probe_hyperv,kvm_stats}.txt
  gpu <ev>                           gpu/status_*.txt + gpu/cuda_*.txt
  bon <ev>                           nested/StateB_on/probe_on.txt (record; 存在才判)
"""
from __future__ import annotations

import glob
import json
import os
import re
import struct
import sys

BRAND_DEFAULT = "Intel(R) Core(TM) i7-5775C CPU @ 3.30GHz"
SIG_ALLOWED = {0x000306D2, 0x00040671}
DECODE_ALLOWED = {(6, 61, 2), (6, 71, 1)}
# i2261: cmd_w2ev JSON 分支 verdict 白名单（= i2103/build_w2_pass_evidence.py ALLOWED_VERDICTS）。
#   旧判法 ("FAIL" in str(x) or "TBD" in str(x)) 会误伤 analyzer L561 的合法值
#   "REF(host<1800; not FAIL)"（子串含 FAIL）→ rc1。改白名单后：不在白名单（含 FAIL/TBD/未知值）一律 bad。
W2_OK_VERDICTS = frozenset({
    "PASS", "PASS_TARGET", "PASS_AUX", "PASS_ABS",
    "INFO_BELOW_AUX", "REF(host<1800; not FAIL)",
})
ISO_SHA = "44de5526b5d5cb66f5f4b29ccaab8bd6b0b494d8bb85b229e63553538e35cd11"
GPU_DEVS = {"2184", "1AEB", "1AEC", "1AED"}
VM_VENDORS = ("KVMKVMKVM", "Microsoft Hv", "VMwareVMware", "XenVMMXen", "VBoxVBoxVBox")


class R:
    def __init__(self):
        self.p = 0
        self.f = 0

    def ok(self, name, cond, detail=""):
        if cond:
            self.p += 1
            print("PASS  %-46s %s" % (name, detail[:160]))
        else:
            self.f += 1
            print("FAIL  %-46s %s" % (name, detail[:160]))
        return bool(cond)

    def done(self, tag):
        print("%s=%s pass=%d fail=%d" % (tag, "PASS" if self.f == 0 else "FAIL", self.p, self.f))
        return 0 if self.f == 0 else 1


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
    return b.decode("utf-8", "replace")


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
    try:
        return int(str(v).strip())
    except Exception:
        return None


def to_bool(v):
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


# ---------------------------------------------------------------- subcommands
def cmd_w2ev(path):
    R_ = R()
    if not os.path.isfile(path):
        R_.ok("w2_evidence_file", False, "MISSING " + path)
        return R_.done("W2_EVIDENCE")
    txt = read_text_auto(path).strip()
    if txt.startswith("{"):
        try:
            d = json.loads(txt)
        except Exception as e:
            R_.ok("w2_evidence_json_parse", False, repr(e))
            return R_.done("W2_EVIDENCE")
        sch = str(d.get("schema", ""))
        R_.ok("w2_evidence_schema", sch.startswith("i1843-w2-539-analysis/"), sch)
        v = d.get("verdicts") or {}
        R_.ok("w2_verdict_overall", v.get("OVERALL") == "PASS", str(v.get("OVERALL")))
        R_.ok("w2_verdict_reps_valid", v.get("REPS_VALID") == "PASS", str(v.get("REPS_VALID")))
        R_.ok("w2_verdict_w1_prereq", v.get("W1_PREREQ") == "PASS", str(v.get("W1_PREREQ")))
        R_.ok("w2_valid_n_ge_3", (to_int(d.get("valid_n")) or 0) >= 3, str(d.get("valid_n")))
        bad = [k for k, x in v.items() if str(x).strip() not in W2_OK_VERDICTS]
        R_.ok("w2_no_fail_tbd_verdict", not bad, ",".join(bad))
        return R_.done("W2_EVIDENCE")
    kv = parse_kv(txt)
    req = [
        ("w2_539_pass", (kv.get("W2_539_PASS") == "1" or kv.get("W2_539_VERDICT") == "PASS"),
         "W2_539_PASS=1|W2_539_VERDICT=PASS (%s)" % (kv.get("W2_539_PASS") or kv.get("W2_539_VERDICT"))),
        ("w2_analyzer_overall", kv.get("W2_ANALYZER_OVERALL") == "PASS", kv.get("W2_ANALYZER_OVERALL")),
        ("w2_valid_reps_3", (to_int(kv.get("W2_VALID_REPS")) or 0) >= 3, kv.get("W2_VALID_REPS")),
        ("w2_analyzer_rc_0", kv.get("W2_ANALYZER_RC") == "0", kv.get("W2_ANALYZER_RC")),
        ("w2_sha256sums_rc_0", kv.get("W2_SHA256SUMS_RC") == "0", kv.get("W2_SHA256SUMS_RC")),
        ("w1_prereq", kv.get("W1_PREREQ") == "PASS", kv.get("W1_PREREQ")),
    ]
    for name, cond, det in req:
        R_.ok(name, cond, str(det))
    return R_.done("W2_EVIDENCE")


def cmd_hostinv(path, runsh, qemu):
    R_ = R()
    if not os.path.isfile(path):
        R_.ok("host_invariants_file", False, "MISSING " + path)
        return R_.done("HOST_INVARIANTS")
    kv = parse_kv(read_text_auto(path))
    R_.ok("RUN_SH_SHA_WORK", (kv.get("RUN_SH_SHA_WORK") or "").lower() == runsh.lower(),
          kv.get("RUN_SH_SHA_WORK"))
    R_.ok("QEMU_BIN_SHA_WORK", (kv.get("QEMU_BIN_SHA_WORK") or "").lower() == qemu.lower(),
          kv.get("QEMU_BIN_SHA_WORK"))
    R_.ok("NESTED_PARAM_Y", (kv.get("NESTED_PARAM") or "").upper() == "Y", kv.get("NESTED_PARAM"))
    for k in ("NOHV_REWIND_ADAPTIVE", "NOHV_TF_DBFIX", "NOHV_HPET_FASTPATH", "W3_B_DRAFT_SHA"):
        print("RECORD %-46s %s" % (k, kv.get(k, "MISSING")))
    return R_.done("HOST_INVARIANTS")


def cmd_gate_proc(path, brand, qemu_pin):
    R_ = R()
    if not os.path.isfile(path):
        R_.ok("gate_proc_json", False, "MISSING " + path)
        return R_.done("GATE_PROC")
    try:
        p = json.loads(read_text_auto(path))
    except Exception as e:
        R_.ok("gate_proc_json_parse", False, repr(e))
        return R_.done("GATE_PROC")
    cmd = p.get("cmdline") or []
    if isinstance(cmd, str):
        cmd = cmd.split()
    exe = os.path.basename(p.get("exe") or "")
    argv0 = os.path.basename(cmd[0]) if cmd else ""
    ver = p.get("qemu_version") or ""
    sha = (p.get("qemu_sha256") or "").strip().lower()
    R_.ok("qemu_version_10_2_1", ("10.2.1" in ver) or (sha == "0d87c85c1048193d224f8ae51b108fda7451ee7d702f3167e421eb357d8061ed"),
          ver)
    R_.ok("qemu_sha_private_1007a416", sha == qemu_pin.lower(), sha)
    R_.ok("exe_qemu_system_x86_64", exe == "qemu-system-x86_64" or argv0 == "qemu-system-x86_64",
          exe or argv0)

    def val_of(flag):
        for i, t in enumerate(cmd):
            if t == flag and i + 1 < len(cmd):
                return cmd[i + 1]
            if t.startswith(flag + "="):
                return t.split("=", 1)[1]
        return None

    name = val_of("-name") or ""
    R_.ok("name_win11_vfio541", name.split(",")[0] == "win11-vfio541", name)
    mach = val_of("-machine") or ""
    R_.ok("machine_pc_q35_10_2", mach.startswith("pc-q35-10.2"), mach)
    smp = val_of("-smp") or ""
    R_.ok("smp_8_4_2", smp == "8,sockets=1,cores=4,threads=2", smp)
    R_.ok("no_kernel_override", "-kernel" not in cmd, "")
    joined = " ".join(cmd)
    R_.ok("no_staging_instance", ("win11-staging" not in joined) and ("/mnt/staging" not in joined), "")
    R_.ok("disk_path_new_baseline",
          re.search(r"/root/vfio541-(?:native|work-[0-9][0-9-]*)/system\.qcow2", joined) is not None, "")
    cpu = val_of("-cpu") or ""
    toks = set(cpu.split(",")) if cpu else set()
    R_.ok("cpu_present", bool(cpu), cpu[:120])
    miss = sorted({"Broadwell-v2", "kvm=off", "-hypervisor", "pmu=on"} - toks)
    R_.ok("cpu_base_tokens", not miss, ",".join(miss))
    R_.ok("cpu_plus_vmx_present", "+vmx" in toks, "present" if "+vmx" in toks else "MISSING")
    R_.ok("cpu_minus_vmx_absent", "-vmx" not in toks, "present" if "-vmx" in toks else "absent")
    model_ok = (("model=61" in toks and "stepping=2" in toks) or
                ("model=71" in toks and "stepping=1" in toks))
    R_.ok("cpu_model_stepping", model_ok, "model/stepping")
    R_.ok("cpu_model_id_brand", ("model-id=" + brand) in toks, brand)
    R_.ok("no_intel_iommu", not any("intel-iommu" in t for t in cmd), "")
    vfio_hosts = set()
    for t in cmd:
        if t.startswith("vfio-pci,") and "host=" in t:
            vfio_hosts.add(t.split("host=", 1)[1].split(",")[0])
    R_.ok("vfio4_hosts", {"0000:03:00.0", "0000:03:00.1", "0000:03:00.2", "0000:03:00.3"}.issubset(vfio_hosts),
          ",".join(sorted(vfio_hosts)))
    R_.ok("hostfwd_33389_45987", ("33389" in joined) and ("45987" in joined), "")
    R_.ok("vnc_loopback_1", "127.0.0.1:1" in joined, "")
    n_smbios = sum(1 for t in cmd if t == "-smbios")
    R_.ok("smbios_count_ge_31", n_smbios >= 31, str(n_smbios))
    return R_.done("GATE_PROC")


def cmd_vmx(ev, brand=BRAND_DEFAULT):
    R_ = R()
    vmx = os.path.join(ev, "nested", "StateB_pre", "vmx")

    def need(name):
        p = os.path.join(vmx, name)
        if not os.path.isfile(p):
            R_.ok("file:" + name, False, "MISSING")
            return None
        R_.ok("file:" + name, True, os.path.basename(p))
        return p

    sig = None
    cp = need("cpuid_probe.txt")
    if cp:
        txt = read_text_auto(cp)
        m = re.search(r"MAX_BASIC_LEAF\s*=\s*([0-9a-fA-F]{1,8})", txt)
        leaves = {}
        for ln in txt.splitlines():
            mm = re.match(r"^(?:CPUID\s+)?([0-9a-fA-F]{8})\.(\d+)\s+eax=([0-9a-fA-F]{8})\s+"
                          r"ebx=([0-9a-fA-F]{8})\s+ecx=([0-9a-fA-F]{8})\s+edx=([0-9a-fA-F]{8})",
                          ln.strip())
            if mm:
                leaves[(int(mm.group(1), 16), int(mm.group(2)))] = tuple(
                    int(mm.group(i), 16) for i in range(3, 7))
        maxleaf = int(m.group(1), 16) if m else (leaves.get((0, 0), (None,))[0])
        l1 = leaves.get((1, 0))
        if l1 is not None:
            sig = l1[0]
            hv = (l1[2] >> 31) & 1
            vmxbit = (l1[2] >> 5) & 1
            R_.ok("cpuid_vmx_bit_1", vmxbit == 1, str(vmxbit))
            R_.ok("cpuid_hypervisor_bit_0", hv == 0, str(hv))
            R_.ok("cpuid_signature_allowed", sig in SIG_ALLOWED, "0x%08X" % sig)
            R_.ok("cpuid_signature_decoded", decode_sig(sig) in DECODE_ALLOWED,
                  "family=%d model=%d stepping=%d" % decode_sig(sig))
        else:
            R_.ok("cpuid_leaf1", False, "MISSING")
        R_.ok("cpuid_max_basic_leaf_0xd", maxleaf == 0xD, hex(maxleaf) if maxleaf is not None else "MISSING")
        l4 = leaves.get((0x40000000, 0))
        if l4 is not None:
            vend = struct.pack("<III", l4[1], l4[2], l4[3]).decode("latin-1", "replace")
            badv = [v for v in VM_VENDORS if v in vend]
            R_.ok("cpuid_no_vm_vendor_bpre", not badv, repr(vend))
        mb = re.search(r"BRAND=\[(.*?)\]", txt)
        R_.ok("cpuid_brand", bool(mb and mb.group(1).strip() == brand), mb.group(1) if mb else "MISSING")

    sp = need("systeminfo.txt")
    if sp:
        txt = read_text_auto(sp)
        low = txt.lower()
        R_.ok("systeminfo_vm_monitor_mode_yes",
              re.search(r"VM\s*Monitor Mode Extensions\s*:\s*Yes\b", txt, re.I) is not None or
              re.search(r"(?:VM\s*|虚拟机\s*)监视器模式扩展\s*[:：]\s*是", txt) is not None, "")
        R_.ok("systeminfo_virt_firmware_yes",
              re.search(r"Virtualization Enabled In Firmware\s*:\s*Yes\b", txt, re.I) is not None or
              re.search(r"固件中已启用虚拟化\s*[:：]\s*是", txt) is not None, "")
        R_.ok("systeminfo_no_hypervisor_detected",
              not ("hypervisor has been detected" in low or "已检测到虚拟机监控程序" in txt or
                   "检测到虚拟机监控程序" in txt), "")

    wp = need("win32_processor.txt")
    if wp:
        kv = parse_colon_kv(read_text_auto(wp))
        R_.ok("wmi_name_brand", brand in (kv.get("Name") or ""), kv.get("Name") or "MISSING")
        pid = kv.get("ProcessorId") or ""
        m = re.search(r"([0-9A-Fa-f]{8})\s*$", pid)
        if m and sig is not None:
            R_.ok("type4_processorid_matches_cpuid", int(m.group(1), 16) == sig, pid)
        else:
            R_.ok("type4_processorid_matches_cpuid", False, pid or "MISSING")
        R_.ok("type4_family_198", to_int(kv.get("Family")) == 198, kv.get("Family") or "MISSING")
        R_.ok("wmi_cores_4", to_int(kv.get("NumberOfCores")) == 4, kv.get("NumberOfCores") or "MISSING")
        R_.ok("wmi_threads_8", to_int(kv.get("NumberOfLogicalProcessors")) == 8,
              kv.get("NumberOfLogicalProcessors") or "MISSING")
        R_.ok("wmi_vm_monitor_mode_true", to_bool(kv.get("VMMonitorModeExtensions")) is True,
              kv.get("VMMonitorModeExtensions") or "MISSING")
        R_.ok("wmi_virt_firmware_true", to_bool(kv.get("VirtualizationFirmwareEnabled")) is True,
              kv.get("VirtualizationFirmwareEnabled") or "MISSING")

    ci = need("coreinfo_vmx.txt")
    if ci:
        txt = read_text_auto(ci)
        R_.ok("coreinfo_vmx_star",
              re.search(r"(?m)^VMX\s+\*\s+Supports Intel hardware-assisted virtualization", txt) is not None, "")
        hyp_on = re.search(r"(?m)^HYPERVISOR\s+\*\s+Hypervisor is present", txt) is not None
        hyp_off = re.search(r"(?m)^HYPERVISOR\s+-\s+Hypervisor is present", txt) is not None
        R_.ok("coreinfo_hypervisor_absent", hyp_off and not hyp_on, "")

    cz = need("cpuz_report.txt")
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
        R_.ok("cpuz_specification_brand", bool(spec and brand in spec), spec or "MISSING")
        R_.ok("cpuz_vtx", bool(instr and re.search(r"VT-x", instr)), (instr or "MISSING")[:100])
        if cpuid_line and sig is not None:
            norm_line, norm_src = normalize_cpuz_cpuid(cpuid_line, cpuid_ext)
            R_.ok("cpuz_cpuid_matches_signature", norm_line == decode_sig(sig),
                  ("%d.%X.%X" % norm_line) if norm_src == "cpuid" else
                  ("%d.%X.%X (normalized from %d.%X.%X via %s)" % (norm_line + cpuid_line + (norm_src,))))
        else:
            R_.ok("cpuz_cpuid_matches_signature", False, str(cpuid_line))

    probe = os.path.join(ev, "nested", "StateB_pre", "probe.txt")
    if os.path.isfile(probe):
        t = read_text_auto(probe)
        R_.ok("probe_pre_verdict_pass", re.search(r"^W3_PRE_VERDICT=PASS\s*$", t, re.M) is not None, "")
    else:
        print("RECORD %-46s %s" % ("probe_pre_file", "ABSENT (optional)"))
    return R_.done("VMX_IDENTITY")


def cmd_wsl(ev):
    R_ = R()
    p = os.path.join(ev, "wsl2", "probe_wsl.txt")
    if not os.path.isfile(p):
        R_.ok("wsl2_file", False, "MISSING")
        return R_.done("WSL2")
    txt = read_text_auto(p)
    checks = [
        ("wsl_verdict_pass", r"^W3_WSL_VERDICT=PASS\s*$"),
        ("wsl_kernel", r"^WSL_UNAME=.*microsoft-standard-WSL2"),
        ("wsl_ok_marker", r"^WSL_PROBE=.*W3_WSL2_OK"),
        ("wsl_vmx_in_l2", r"^W3_WSL_VMX_IN_L2=True\s*$"),
        ("wsl_uname_rc_0", r"^WSL_UNAME_RC=0\s*$"),
    ]
    for name, rx in checks:
        m = re.search(rx, txt, re.M)
        R_.ok(name, m is not None, m.group(0)[:120] if m else "MISSING")
    return R_.done("WSL2")


def cmd_hyperv(ev):
    R_ = R()
    p = os.path.join(ev, "nested", "StateB_hyperv", "probe_hyperv.txt")
    if not os.path.isfile(p):
        R_.ok("hyperv_file", False, "MISSING")
        return R_.done("HYPERV")
    txt = read_text_auto(p)
    checks = [
        ("hyperv_linux_version", r"^W3_HYPERV_HAS_LINUX_VERSION=True\s*$"),
        ("hyperv_console_ttys0", r"^W3_HYPERV_HAS_CONSOLE_TTYS0=True\s*$"),
        ("hyperv_vmstate_running", r"^W3_HYPERV_VMSTATE_RUNNING=True\s*$"),
        ("hyperv_verdict_pass", r"^W3_HYPERV_VERDICT=PASS\s*$"),
        ("hyperv_iso_sha", "^HYPERV_ISO_SHA256=" + ISO_SHA + r"\s*$"),
    ]
    for name, rx in checks:
        m = re.search(rx, txt, re.M)
        R_.ok(name, m is not None, m.group(0)[:120] if m else "MISSING")
    kp = os.path.join(ev, "nested", "StateB_hyperv", "kvm_stats.txt")
    if not os.path.isfile(kp):
        R_.ok("kvm_stats_file", False, "MISSING")
    else:
        kt = read_text_auto(kp)
        m = re.search(r"nested_run_total=(\d+)", kt)
        nt = int(m.group(1)) if m else None
        R_.ok("nested_run_total_gt0", nt is not None and nt > 0, str(nt))
        R_.ok("kvm_stats_verdict_pass",
              re.search(r"^KVM_STATS_VERDICT=PASS\s*$", kt, re.M) is not None, "")
    return R_.done("HYPERV")


def _parse_status(txt):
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


def cmd_gpu(ev):
    R_ = R()
    g = os.path.join(ev, "gpu")
    status_files = sorted(glob.glob(os.path.join(g, "status_*.txt")))
    cuda_files = sorted(glob.glob(os.path.join(g, "cuda_*.txt")))
    R_.ok("gpu_status_files_present", bool(status_files), str(len(status_files)))
    R_.ok("gpu_cuda_files_present", bool(cuda_files), str(len(cuda_files)))
    for sp in status_files:
        fn = os.path.basename(sp)
        d = _parse_status(read_text_auto(sp))
        devs = [x[0] for x in d["pnp"]]
        ok_set = (set(devs) == GPU_DEVS and len(devs) == 4 and
                  all(st == "OK" and code == 0 for _, st, code in d["pnp"]))
        R_.ok("status:%s:4x10de_code0" % fn, ok_set, ",".join("%s:%s:%s" % x for x in d["pnp"]))
        cim = d["cim"] or {}
        R_.ok("status:%s:cim" % fn,
              cim.get("problem") == 0 and cim.get("version") == "32.0.16.2147" and
              cim.get("status") == "OK" and "GTX 1660" in (cim.get("name") or ""), str(cim))
        csv = d["csv"] or []
        R_.ok("status:%s:nvidia_smi_row" % fn,
              len(csv) >= 5 and "NVIDIA GeForce GTX 1660" in csv[0] and
              csv[2] == "00000000:01:00.0" and csv[3] == "621.47" and
              csv[4].replace("MiB", "").strip() == "6144", str(csv[:5]))
        R_.ok("status:%s:smi_rc_0" % fn, d["smi_rc"] == 0, str(d["smi_rc"]))
        R_.ok("status:%s:ps_exit_0" % fn, d["ps_exit"] == 0, str(d["ps_exit"]))
    for cp in cuda_files:
        fn = os.path.basename(cp)
        txt = read_text_auto(cp)
        ok = False
        details = "MISSING"
        ps_exit = None
        for ln in txt.splitlines():
            s = ln.strip()
            m = re.match(r"^CUDA_OK\s+device=(.*?)\s+bus=(\S+)\s+kernels=(\d+)\s+checked=(\d+)\s+mismatches=(\d+)", s)
            if m:
                details = m.group(0)[:120]
                ok = ("GTX 1660" in m.group(1) and m.group(2) == "0000:01:00.0" and
                      int(m.group(3)) == 8 and int(m.group(4)) == 8388608 and int(m.group(5)) == 0)
            if s.startswith("PS_EXIT="):
                ps_exit = to_int(s.split("=", 1)[1])
        R_.ok("cuda:%s:CUDA_OK" % fn, ok, details)
        R_.ok("cuda:%s:ps_exit_0" % fn, ps_exit == 0, str(ps_exit))
    return R_.done("GPU")


def cmd_bon(ev):
    p = os.path.join(ev, "nested", "StateB_on", "probe_on.txt")
    if not os.path.isfile(p):
        print("RECORD bon_probe ABSENT (optional)")
        return 0
    t = read_text_auto(p)
    ok = re.search(r"^W3_ON_VERDICT=PASS\s*$", t, re.M) is not None
    print("%s bon_probe W3_ON_VERDICT=%s" % ("PASS" if ok else "FAIL", "PASS" if ok else "NOT_PASS"))
    return 0 if ok else 1


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    cmd = argv[1]
    if cmd == "w2ev":
        return cmd_w2ev(argv[2])
    if cmd == "hostinv":
        return cmd_hostinv(argv[2], argv[3], argv[4])
    if cmd == "gate_proc":
        return cmd_gate_proc(argv[2], argv[3] if len(argv) > 3 else BRAND_DEFAULT,
                             argv[4] if len(argv) > 4 else
                             "1007a4169a062f8446aa4b2a8787cbdacc3edc3319220ef3baae75c05cd2dcc3")
    if cmd == "vmx":
        return cmd_vmx(argv[2], argv[3] if len(argv) > 3 else BRAND_DEFAULT)
    if cmd == "wsl":
        return cmd_wsl(argv[2])
    if cmd == "hyperv":
        return cmd_hyperv(argv[2])
    if cmd == "gpu":
        return cmd_gpu(argv[2])
    if cmd == "bon":
        return cmd_bon(argv[2])
    print("ERR: unknown check %s" % cmd)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
