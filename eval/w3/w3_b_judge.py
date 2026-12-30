#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""w3_b_judge.py — W3 Phase 2 B 档（嵌套档）判读器 (i1848)

定位
----
对 i1834 的 B 档 evaluator 草案（accept_stateB_w3_541n.draft.py，sha e61d65ca…，
1235L）做**不改口径的包装**：8 处 vmx 期望按 +vmx 侧（hint 1813 O-W1-1 分态口径）、
5 工具 record-only（hint 1437，永不设门限）、缺字段 fail-closed（TBD rc=4 / FAIL rc=1
由 evaluator 自身给出）、**不放宽任何门限**。

本脚本只做三件事（不重新实现/不修改任何门限）：
  1) evaluator 身份护栏（fail-closed）：sha256 == e61d65ca…（可用 --evaluator 覆盖路径，
     sha 仍须匹配；--allow-evaluator-sha <sha> 仅在明确需要时由 owner/planner 给出，默认拒绝）；
     再对 evaluator 文本做 B 档字面守卫：必须含 B 档 +vmx 侧 literals（cpu_plus_vmx_token_missing /
     cpu_minus_vmx_token_present / "VM Monitor Mode Extensions: Yes" / "Virtualization Enabled In
     Firmware: Yes" / VT-x / RECORD_ONLY / nested/StateB_pre/vmx / eval_wsl2 / eval_hyperv），
     且不得含 A 档 -vmx 侧 literals（cpu_minus_vmx_token_missing / nested/StateA/vmx / "A档 -vmx"）。
     任一不满足 → 不运行 evaluator，直接判 rc=20 (JUDGE_FAIL_CLOSED)。
  2) 证据契约完整性独立复核：按 i1834 执行器草案 §4 的必填证据文件清单检查 --ev；缺项记
     MISSING_CONTRACT_FILES=n 并列出。若 evaluator 竟判 PASS(rc=0) 而契约缺项 → 覆盖为 rc=20
     （fail-closed：绝不在缺契约文件时接受 PASS）。evaluator 的 FAIL(1)/TBD(4)/EV_MISSING(3) 原样传播。
  3) 调用 evaluator（子进程）并归档 stdout/json。

退出码（与 evaluator 对齐 + 判读器自有 fail-closed）：
  0  PASS | 1  FAIL | 3  EV_DIR_MISSING | 4  TBD/WARN | 5  CLI 用法
  20 JUDGE_FAIL_CLOSED（evaluator sha/字面守卫失败、或 PASS 但契约缺项）
  --core-only（仅窗内中途硬门用，**非最终裁决**）：只跑 core sections（preflight/host_invariants/
  gate_whitelist/cpu_identity/wsl2/hyperv/gpu），不含 residual/five_tool；rc 0=PASS 1=FAIL 4=TBD。

约束：只读证据目录（除非 --write，由其透传 evaluator 写 RESULT_541N_WINDOW.txt 等）；
不启 qemu、不取锁、不做 WinRM/QMP、不写 guest、不改任何原件/门限。
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import importlib.util
import json
import os
import subprocess
import sys

RC_PASS = 0
RC_FAIL = 1
RC_EV_MISSING = 3
RC_TBD = 4
RC_CLI = 5
RC_JUDGE_FC = 20

DEFAULT_EVALUATOR = "/var/lib/rayai/data/tasks/10/i1834/drafts/accept_stateB_w3_541n.draft.py"
EVALUATOR_SHA_PIN = "3535bcc2173ad521d81d248e158c12a20a608be79fe5b483ef8635731445953e"

# B 档字面守卫（evaluator 文本必须包含 / 不得包含）
MUST_HAVE = [
    "cpu_plus_vmx_token_missing",
    "cpu_minus_vmx_token_present",
    "VM\\s*Monitor Mode Extensions\\s*:\\s*Yes",
    "Virtualization Enabled In Firmware\\s*:\\s*Yes",
    "VMX\\s+\\*\\s+Supports Intel hardware-assisted virtualization",
    "VT-x",
    "RECORD_ONLY",
    "eval_wsl2",
    "eval_hyperv",
    "nested\", \"StateB_pre\", \"vmx\"",
]
MUST_NOT_HAVE = [
    "cpu_minus_vmx_token_missing",
    "nested\", \"StateA\", \"vmx\"",
    "Instructions absent VT-x",
    "VM Monitor Mode Extensions: No",
]

# i1834 执行器草案 §4 证据契约：必填文件（相对 --ev）
CONTRACT_REQUIRED = [
    "gate_proc.json",
    "host_invariants.txt",
    "preflight/step0_541n.txt",
    "preflight/residual_step0_541n.txt",
    "nested/StateB_pre/vmx/cpuid_probe.txt",
    "nested/StateB_pre/vmx/systeminfo.txt",
    "nested/StateB_pre/vmx/win32_processor.txt",
    "nested/StateB_pre/vmx/coreinfo_vmx.txt",
    "nested/StateB_pre/vmx/cpuz_report.txt",
    "wsl2/probe_wsl.txt",
    "nested/StateB_hyperv/probe_hyperv.txt",
    "nested/StateB_hyperv/kvm_stats.txt",
]
CONTRACT_GLOBS = [
    ("gpu/status_*.txt", "gpu"),
    ("gpu/cuda_*.txt", "gpu"),
]
# 可选记录项（不参与契约缺项判定；仅提示）
CONTRACT_OPTIONAL = [
    "nested/StateB_pre/probe.txt",
    "nested/StateB_on/probe_on.txt",
    "five_tool",
]

EVIDENCE_MARKS = [
    "gate_proc.json", "host_invariants.txt",
    "preflight/step0_541n.txt", "preflight/residual_step0_541n.txt",
    "nested/StateB_pre/probe.txt",
    "nested/StateB_pre/vmx/cpuid_probe.txt",
    "wsl2/probe_wsl.txt",
    "nested/StateB_hyperv/probe_hyperv.txt",
    "nested/StateB_hyperv/kvm_stats.txt",
    "gpu/status_first.txt",
]


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def normalize_ev(path):
    """接受 window 目录（含 evidence/）或直接 evidence 目录。"""
    p = os.path.abspath(path)
    if os.path.isdir(p):
        sub = os.path.join(p, "evidence")
        if os.path.isdir(sub) and os.path.isfile(os.path.join(sub, "preflight", "step0_541n.txt")):
            return sub
        if os.path.basename(p) == "evidence":
            return p
        if os.path.isdir(sub):
            return sub
    return p


def ev_has_any(ev):
    return any(os.path.exists(os.path.join(ev, m)) for m in EVIDENCE_MARKS)


def contract_missing(ev):
    miss = []
    for rel in CONTRACT_REQUIRED:
        if not os.path.exists(os.path.join(ev, rel)):
            miss.append(rel)
    import glob as _glob
    for pat, _sec in CONTRACT_GLOBS:
        if not _glob.glob(os.path.join(ev, pat)):
            miss.append(pat)
    return miss


def check_evaluator(eval_path, allow_sha):
    """返回 (ok, reasons, sha)."""
    reasons = []
    if not os.path.isfile(eval_path):
        return False, ["evaluator_missing:" + eval_path], ""
    sha = sha256_file(eval_path)
    if allow_sha:
        if sha != allow_sha:
            reasons.append("evaluator_sha_not_allowed:%s" % sha)
    elif sha != EVALUATOR_SHA_PIN:
        reasons.append("evaluator_sha_drift:%s(expected %s)" % (sha, EVALUATOR_SHA_PIN))
    try:
        txt = open(eval_path, "r", encoding="utf-8", errors="replace").read()
    except OSError as e:
        return False, reasons + ["evaluator_unreadable:%r" % (e,)], sha
    for lit in MUST_HAVE:
        if lit not in txt:
            reasons.append("b_literal_missing:%s" % lit)
    for lit in MUST_NOT_HAVE:
        if lit in txt:
            reasons.append("a_literal_present:%s" % lit)
    # 5 工具 record-only 不得被改成门限：要求 five_tool 所有 add 都是 RECORD
    # 粗略静态：确认 eval_five_tool_record 中存在 R.add(sec, ..., "RECORD" 形式
    if '"RECORD"' not in txt or "five_tool_record_only" not in txt:
        reasons.append("five_tool_record_only_marker_missing")
    return (len(reasons) == 0), reasons, sha


def load_evaluator_module(eval_path):
    spec = importlib.util.spec_from_file_location("stateb_eval_mod", eval_path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)  # noqa: S102 (trusted, sha-guarded)
    return mod


def run_core_only(eval_path, ev, expected_sig, expected_brand):
    """窗内中途 core gate（非最终裁决）：直接调用 evaluator 自身函数，口径零改动。"""
    mod = load_evaluator_module(eval_path)
    has_any = ev_has_any(ev)
    R = mod.Result()
    mod.eval_preflight(ev, R, has_any)
    mod.eval_host_invariants(ev, R, has_any)
    mod.eval_gate_whitelist(ev, R, has_any, expected_brand)
    cpu_info = mod.eval_cpu_identity(ev, R, has_any, expected_brand, expected_sig) or {}
    mod.eval_wsl2(ev, R, has_any)
    mod.eval_hyperv(ev, R, has_any)
    mod.eval_gpu(ev, R, has_any)
    mod.eval_five_tool_record(ev, R, has_any)
    core = [c for c in R.checks if c["section"] in mod.CORE_SECTIONS]
    core_st = mod.status_of(core)
    for sec in mod.CORE_SECTIONS:
        print("CORE %-16s %s" % (sec, mod.status_of(R.section_checks(sec))))
    for c in R.checks:
        if c["status"] in ("FAIL", "WARN", "TBD"):
            print("%-4s %-16s %s | expected=%s | observed=%s" % (
                c["status"], c["section"], c["name"], c["expected"][:70], c["observed"][:90]))
    print("MIDWINDOW_CORE_ONLY=1 (not a final verdict; residual/five_tool excluded)")
    print("CORE_STATUS=%s ev_has_any=%s" % (core_st, has_any))
    counts = mod.count_status(R.checks)
    print("COUNTS pass=%d warn=%d fail=%d tbd=%d record=%d" % (
        counts.get("PASS", 0), counts.get("WARN", 0), counts.get("FAIL", 0),
        counts.get("TBD", 0), counts.get("RECORD", 0)))
    if not has_any:
        rc = RC_TBD
    elif core_st == "FAIL":
        rc = RC_FAIL
    elif core_st == "PASS":
        rc = RC_PASS
    else:
        rc = RC_TBD
    print("MIDWINDOW_CORE_RC=%d" % rc)
    return rc


def main(argv=None):
    ap = argparse.ArgumentParser(description="W3 Phase 2 B 档判读器 (i1848, wraps i1834 accept_stateB draft)")
    ap.add_argument("--ev", required=True, help="evidence dir (or window dir containing evidence/)")
    ap.add_argument("--evaluator", default=DEFAULT_EVALUATOR)
    ap.add_argument("--allow-evaluator-sha", default="", help="override evaluator sha pin (default: refuse drift)")
    ap.add_argument("--write", action="store_true", help="pass --write to evaluator (only for final window judge)")
    ap.add_argument("--strict", action="store_true", help="pass --strict to evaluator")
    ap.add_argument("--expected-sig", default="auto")
    ap.add_argument("--expected-brand", default="Intel(R) Core(TM) i7-5775C CPU @ 3.30GHz")
    ap.add_argument("--json-out", default="")
    ap.add_argument("--core-only", action="store_true",
                    help="mid-window core-sections gate only (NOT a final verdict)")
    ap.add_argument("--no-contract-check", action="store_true")
    args = ap.parse_args(argv)

    ts = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
    ev = normalize_ev(args.ev)
    print("=== w3_b_judge.py (i1848) @ %s ===" % ts)
    print("EV=%s EVALUATOR=%s" % (ev, args.evaluator))

    if not os.path.isdir(ev):
        print("EV_DIR_MISSING=%s" % ev)
        print("JUDGE_RC=%d" % RC_EV_MISSING)
        return RC_EV_MISSING

    ok_eval, reasons, esha = check_evaluator(args.evaluator, args.allow_evaluator_sha)
    print("EVALUATOR_SHA=%s" % esha)
    print("EVALUATOR_GUARD=%s%s" % ("PASS" if ok_eval else "FAIL", "" if ok_eval else " reasons=" + ",".join(reasons)))
    if not ok_eval:
        print("JUDGE_FAIL_CLOSED=evaluator_guard")
        print("JUDGE_RC=%d" % RC_JUDGE_FC)
        if args.json_out:
            with open(args.json_out, "w", encoding="utf-8") as f:
                json.dump({"ts": ts, "ev": ev, "rc": RC_JUDGE_FC,
                           "fail_closed": "evaluator_guard", "reasons": reasons,
                           "evaluator_sha": esha}, f, ensure_ascii=False, indent=1)
        return RC_JUDGE_FC

    if args.core_only:
        rc = run_core_only(args.evaluator, ev, args.expected_sig, args.expected_brand)
        print("JUDGE_RC=%d" % rc)
        if args.json_out:
            with open(args.json_out, "w", encoding="utf-8") as f:
                json.dump({"ts": ts, "ev": ev, "mode": "core_only", "rc": rc,
                           "evaluator_sha": esha}, f, ensure_ascii=False, indent=1)
        return rc

    has_any = ev_has_any(ev)
    miss = contract_missing(ev) if has_any and not args.no_contract_check else []
    print("EV_HAS_ANY=%s CONTRACT_MISSING=%d%s" % (
        has_any, len(miss), (" list=" + ",".join(miss)) if miss else ""))

    # 子进程调用 evaluator（原样透传；阈值/口径零改动）
    cp = subprocess.run(
        [sys.executable, args.evaluator, "--ev", ev,
         "--expected-sig", args.expected_sig, "--expected-brand", args.expected_brand]
        + (["--write"] if args.write else [])
        + (["--strict"] if args.strict else []),
        capture_output=True, text=True)
    sys.stdout.write(cp.stdout)
    if cp.stderr:
        sys.stderr.write(cp.stderr)
    ev_rc = cp.returncode
    print("EVALUATOR_RC=%d" % ev_rc)

    # 判读器独立契约护栏：evaluator 判 PASS 但契约缺项 → 覆盖为 rc=20
    rc = ev_rc
    fc_reason = ""
    if ev_rc == RC_PASS and miss:
        rc = RC_JUDGE_FC
        fc_reason = "pass_with_missing_contract_files:" + ",".join(miss)
    elif ev_rc not in (RC_PASS, RC_FAIL, RC_EV_MISSING, RC_TBD):
        rc = RC_JUDGE_FC
        fc_reason = "unexpected_evaluator_rc:%d" % ev_rc

    print("JUDGE_RC=%d%s" % (rc, (" fail_closed=" + fc_reason) if fc_reason else ""))
    if args.json_out:
        doc = {
            "schema": "i1848-w3b-judge/v1",
            "ts": ts, "ev": ev,
            "evaluator": args.evaluator,
            "evaluator_sha": esha,
            "evaluator_rc": ev_rc,
            "rc": rc,
            "fail_closed": fc_reason,
            "has_any": has_any,
            "contract_missing": miss,
            "write": bool(args.write),
        }
        with open(args.json_out, "w", encoding="utf-8") as f:
            json.dump(doc, f, ensure_ascii=False, indent=1)
    return rc


if __name__ == "__main__":
    sys.exit(main())
