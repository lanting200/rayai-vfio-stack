#!/usr/bin/env python3
"""fill_final.py — final combo window fill-in automation for DELIVERY_FOR_GIT.

Inputs: the final combo window's ul_detect report JSON + MD + way-A screenshot.
Action (only with --apply; default is dry-run that changes nothing):
  1. validate the report JSON (scorecard.total / grade / findings),
  2. copy screenshot + paired report JSON/MD into screenshots/ + write .meta.txt,
  3. replace every `[TBD-FINAL]` placeholder in docs/README_MATERIALS.md,
     docs/11_uldetect_hardening.md, screenshots/SCREENSHOTS_README.md, README.md
     with the measured score/grade/label/screenshot name,
  4. append/replace a `<!-- FILL_FINAL:BEGIN -->...<!-- FILL_FINAL:END -->` block
     in docs/11_uldetect_hardening.md (score + >=8 deduction deltas),
  5. regenerate screenshots/SHA256SUMS,
  6. regenerate MANIFEST.md + MANIFEST.sha256 via tools/gen_manifest.py.

Idempotent: re-running with the same inputs yields identical bytes.
Exit codes: 0 ok, 2 validation error, 3 write conflict.
"""
import argparse
import hashlib
import json
import os
import shutil
import sys

SELF_DIR = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True  # never drop __pycache__ into the delivery dir
sys.path.insert(0, SELF_DIR)
import gen_manifest  # noqa: E402

DEFAULT_ROOT = os.path.dirname(SELF_DIR)
TBD = "[TBD-FINAL]"
BEGIN = "<!-- FILL_FINAL:BEGIN -->"
END = "<!-- FILL_FINAL:END -->"

PLACEHOLDER_FILES = [
    "docs/11_uldetect_hardening.md",
    "docs/README_MATERIALS.md",
    "screenshots/SCREENSHOTS_README.md",
    "README.md",
]


def sha256_file(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for c in iter(lambda: f.read(1 << 20), b""):
            h.update(c)
    return h.hexdigest()


def parse_json(p):
    d = json.load(open(p, "r", encoding="utf-8"))
    sc = d.get("scorecard") or {}
    total = sc.get("total", d.get("total"))
    grade = sc.get("grade", d.get("grade"))
    summ = d.get("summary") or {}
    findings = d.get("findings") or []
    if total is None or grade is None:
        raise ValueError("missing scorecard.total / scorecard.grade")
    return {
        "total": float(total),
        "grade": str(grade),
        "p": summ.get("pass"), "w": summ.get("warn"), "e": summ.get("exposed"),
        "findings": findings,
        "timestamp": d.get("timestamp", ""),
        "label": d.get("label", ""),
    }


def deductions(findings, n=10):
    rows = []
    for f in findings:
        mx = float(f.get("max_score") or 0.0)
        sc = float(f.get("score") or 0.0)
        loss = mx - sc
        sev = f.get("severity", "")
        rows.append((0 if sev != "PASS" else 1, -loss, str(f.get("id")), sev, sc, mx,
                     str(f.get("detail", ""))[:160]))
    rows.sort()
    out = []
    for r in rows:
        out.append(r)
        if len(out) >= n:
            break
    return out


def fill_block(info, png_name, json_name, md_name, png_sha, png_bytes, json_sha, md_sha):
    L = [BEGIN, "\n## 9. 最终组合窗补录（fill_final.py 自动填入）\n\n"]
    L.append("- label: `%s`  timestamp: `%s`\n" % (info["label"], info["timestamp"]))
    L.append("- total: **%.2f**  grade: **%s**  (P/W/E = %s/%s/%s, findings=%d)\n" % (
        info["total"], info["grade"], info["p"], info["w"], info["e"], len(info["findings"])))
    L.append("- screenshot: `screenshots/%s` (%d B, sha256 `%s`)\n" % (png_name, png_bytes, png_sha))
    L.append("- report: `screenshots/%s` (sha256 `%s`) / `screenshots/%s` (sha256 `%s`)\n" % (
        json_name, json_sha, md_name, md_sha))
    L.append("\n| id | severity | score / max | 扣分 | detail |\n|---|---|---:|---:|---|\n")
    for _p, negloss, fid, sev, sc, mx, det in deductions(info["findings"], 10):
        L.append("| `%s` | %s | %.2f / %.2f | %.2f | %s |\n" % (
            fid, sev, sc, mx, -negloss, det.replace("|", "/")))
    L.append("\n> 本块由 `tools/fill_final.py` 生成；改完后 `MANIFEST.sha256` 已重算。\n")
    L.append(END + "\n")
    return "".join(L)


def replace_tbd(text, repl):
    return text.replace(TBD, repl)


def upsert_block(text, block):
    if BEGIN in text and END in text:
        i = text.index(BEGIN)
        j = text.index(END) + len(END)
        return text[:i] + block.rstrip("\n") + text[j:]
    if not text.endswith("\n"):
        text += "\n"
    return text + "\n" + block


def regen_screenshots_sums(d):
    files = []
    for dp, _dn, fn in os.walk(d):
        for n in fn:
            rel = os.path.relpath(os.path.join(dp, n), d).replace(os.sep, "/")
            if rel == "SHA256SUMS":
                continue
            files.append(rel)
    files.sort(key=lambda s: s.encode())
    out = []
    for rel in files:
        out.append("%s  %s\n" % (sha256_file(os.path.join(d, rel)), rel))
    with open(os.path.join(d, "SHA256SUMS"), "w", encoding="utf-8", newline="\n") as f:
        f.write("".join(out))
    return len(files)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--report-json", required=True)
    ap.add_argument("--report-md", required=True)
    ap.add_argument("--png", required=True)
    ap.add_argument("--label", default="final_combo")
    ap.add_argument("--ts", default="")
    ap.add_argument("--root", default=DEFAULT_ROOT)
    ap.add_argument("--apply", action="store_true", help="write changes (default: dry-run)")
    ap.add_argument("--dry-run", action="store_true", help="explicit dry-run (the default); takes precedence over --apply")
    ap.add_argument("--force", action="store_true", help="overwrite conflicting files")
    a = ap.parse_args()
    if a.dry_run:
        a.apply = False
    root = os.path.abspath(a.root)

    # ---- validate inputs ----
    for p in (a.report_json, a.report_md, a.png):
        if not os.path.isfile(p):
            print("FAIL missing input: %s" % p)
            return 2
    try:
        info = parse_json(a.report_json)
    except Exception as e:
        print("FAIL bad report json: %s" % e)
        return 2
    nf = len(info["findings"])
    if nf != 72:
        print("WARN findings_count=%d (expected 72 for full-72; continuing)" % nf)
    if info["total"] > 100.0 or info["total"] < 0.0:
        print("FAIL total out of range: %s" % info["total"])
        return 2

    ts = a.ts or (info["timestamp"].replace("-", "").replace(":", "").replace("T", "_")[:15])
    ts = ts or "final"
    label = a.label or info["label"] or "final_combo"
    png_name = "ul_final_%s.png" % ts
    json_name = "ul_report_%s.json" % label
    md_name = "ul_report_%s.md" % label
    shots = os.path.join(root, "screenshots")

    repl = "%.2f %s（label=%s，ts=%s，截图 %s，报告 %s）" % (
        info["total"], info["grade"], label, ts, png_name, json_name)

    # final hashes for the block (after copy names are fixed)
    png_sha = sha256_file(a.png)
    png_bytes = os.path.getsize(a.png)
    json_sha = sha256_file(a.report_json)
    md_sha = sha256_file(a.report_md)
    block = fill_block(info, png_name, json_name, md_name, png_sha, png_bytes, json_sha, md_sha)

    plan = []
    plan.append(("copy", a.png, os.path.join(shots, png_name)))
    plan.append(("copy", a.report_json, os.path.join(shots, json_name)))
    plan.append(("copy", a.report_md, os.path.join(shots, md_name)))
    meta = os.path.join(shots, "ul_final_%s.meta.txt" % ts)
    plan.append(("write-meta", meta, ""))
    for rel in PLACEHOLDER_FILES:
        p = os.path.join(root, rel)
        if not os.path.exists(p):
            print("WARN placeholder file missing: %s" % rel)
            continue
        txt = open(p, encoding="utf-8").read()
        if TBD in txt:
            plan.append(("fill-tbd", p, txt.count(TBD)))
        else:
            plan.append(("fill-tbd(no-op)", p, 0))
    plan.append(("fill-block", os.path.join(root, "docs/11_uldetect_hardening.md"), ""))
    plan.append(("regen", os.path.join(shots, "SHA256SUMS"), ""))
    plan.append(("regen", os.path.join(root, "MANIFEST.md"), ""))
    plan.append(("regen", os.path.join(root, "MANIFEST.sha256"), ""))

    print("== fill_final plan (label=%s ts=%s total=%.2f grade=%s P/W/E=%s/%s/%s) ==" % (
        label, ts, info["total"], info["grade"], info["p"], info["w"], info["e"]))
    for act, p, extra in plan:
        print("PLAN %-18s %s %s" % (act, p, extra))
    if not a.apply:
        print("DRY_RUN: no files changed (use --apply to write)")
        return 0

    # ---- apply ----
    os.makedirs(shots, exist_ok=True)
    for src, dst in ((a.png, os.path.join(shots, png_name)),
                     (a.report_json, os.path.join(shots, json_name)),
                     (a.report_md, os.path.join(shots, md_name))):
        if os.path.exists(dst):
            if sha256_file(dst) == sha256_file(src) and os.path.getsize(dst) == os.path.getsize(src):
                continue
            if not a.force:
                print("FAIL conflict (use --force): %s" % dst)
                return 3
        shutil.copyfile(src, dst)

    with open(meta, "w", encoding="utf-8", newline="\n") as f:
        f.write("method=way_a_guest_copyfromscreen\n")
        f.write("label=%s\ntimestamp=%s\ntotal=%.2f\ngrade=%s\n" % (
            label, info["timestamp"], info["total"], info["grade"]))
        f.write("report_json=%s\nreport_md=%s\npng=%s\n" % (json_name, md_name, png_name))
        f.write("png_sha256=%s\npng_bytes=%d\n" % (png_sha, png_bytes))
        f.write("source=fill_final.py\n")

    for rel in PLACEHOLDER_FILES:
        p = os.path.join(root, rel)
        if not os.path.exists(p):
            continue
        txt = open(p, encoding="utf-8").read()
        new = replace_tbd(txt, repl)
        if rel == "docs/11_uldetect_hardening.md":
            new = upsert_block(new, block)
        if new != txt:
            with open(p, "w", encoding="utf-8", newline="\n") as f:
                f.write(new)
            print("WROTE %s" % p)

    n = regen_screenshots_sums(shots)
    print("WROTE screenshots/SHA256SUMS (%d files)" % n)

    # call gen_manifest via argv emulation (it parses sys.argv)
    old_argv = sys.argv
    try:
        sys.argv = ["gen_manifest.py", "--root", root]
        rc = gen_manifest.main()
    finally:
        sys.argv = old_argv
    print("gen_manifest rc=%s" % rc)
    return 0 if rc == 0 else 3


if __name__ == "__main__":
    sys.exit(main())
