#!/usr/bin/env python3
"""fill_next_rebuild.py — fill the next-rebuild slots in docs/11_uldetect_hardening.md.

Context
-------
`docs/11_uldetect_hardening.md` §10 (added by i3158) carries 8 next-rebuild slots
delimited by HTML comment markers:

    <!-- NR:<key> -->[TBD-FINAL]<!-- /NR -->

`tools/fill_final.py` replaces *every* `[TBD-FINAL]` literal in this file with the
final-combo score text, so the post-window order MUST be:

    1) tools/fill_next_rebuild.py --ledger <json> --apply     (this tool)
    2) tools/fill_final.py ... --apply                        (score/screenshot fill)
    3) tools/gen_manifest.py                                  (recompute MANIFEST)

Usage
-----
    python3 tools/fill_next_rebuild.py --ledger <ledger.json> [--dry-run|--apply]
                                       [--root DIR] [--doc RELPATH]

Ledger JSON: object with exactly the 8 keys below (all non-empty strings):
    full72_scores, kvm_srcversion, kvm_sha256, kvm_zst_sha256,
    kvm_intel_srcversion, kvm_intel_sha256, kvm_intel_zst_sha256,
    regress_conclusion

Default is dry-run (nothing written). --apply writes the doc and re-runs
tools/gen_manifest.py (skip with --no-manifest). Exit codes: 0 ok, 2 bad input,
3 write error.
"""
import argparse
import json
import os
import re
import sys

SELF_DIR = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True  # never drop __pycache__ into the delivery dir
if SELF_DIR not in sys.path:
    sys.path.insert(0, SELF_DIR)
import gen_manifest  # noqa: E402

DEFAULT_ROOT = os.path.dirname(SELF_DIR)
DOC_REL = "docs/11_uldetect_hardening.md"
KEYS = [
    "full72_scores",
    "kvm_srcversion",
    "kvm_sha256",
    "kvm_zst_sha256",
    "kvm_intel_srcversion",
    "kvm_intel_sha256",
    "kvm_intel_zst_sha256",
    "regress_conclusion",
]
TBD = "[TBD-FINAL]"


def slot_re(key):
    return re.compile(
        r"<!-- NR:" + re.escape(key) + r" -->.*?<!-- /NR -->", re.DOTALL)


def load_ledger(path):
    with open(path, "r", encoding="utf-8") as f:
        d = json.load(f)
    if not isinstance(d, dict):
        raise ValueError("ledger must be a JSON object")
    missing = [k for k in KEYS if not str(d.get(k, "")).strip()]
    if missing:
        raise ValueError("missing/empty keys: %s" % ",".join(missing))
    bad = [k for k in KEYS if TBD in str(d[k])]
    if bad:
        raise ValueError("value still contains TBD marker: %s" % ",".join(bad))
    unknown = sorted(set(d) - set(KEYS))
    if unknown:
        print("WARN unknown ledger keys ignored: %s" % ",".join(unknown))
    return d


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ledger", required=True, help="JSON with the 8 next-rebuild keys")
    ap.add_argument("--root", default=DEFAULT_ROOT)
    ap.add_argument("--doc", default=DOC_REL)
    ap.add_argument("--apply", action="store_true", help="write changes (default: dry-run)")
    ap.add_argument("--dry-run", action="store_true",
                    help="explicit dry-run (the default); takes precedence over --apply")
    ap.add_argument("--no-manifest", action="store_true",
                    help="with --apply: do not re-run tools/gen_manifest.py")
    a = ap.parse_args()
    if a.dry_run:
        a.apply = False
    root = os.path.abspath(a.root)
    doc = os.path.join(root, a.doc)

    if not os.path.isfile(a.ledger):
        print("FAIL missing ledger: %s" % a.ledger)
        return 2
    if not os.path.isfile(doc):
        print("FAIL missing doc: %s" % doc)
        return 2
    try:
        led = load_ledger(a.ledger)
    except Exception as e:
        print("FAIL bad ledger: %s" % e)
        return 2

    txt = open(doc, "r", encoding="utf-8").read()
    new = txt
    print("== fill_next_rebuild plan (root=%s) ==" % root)
    miss = []
    for k in KEYS:
        rx = slot_re(k)
        n = len(rx.findall(new))
        if n == 0:
            miss.append(k)
            print("PLAN %-24s NO_MARKER" % k)
            continue
        val = str(led[k]).strip()
        print("PLAN %-24s slots=%d len=%d -> %s" % (k, n, len(val), val[:80]))
        new = rx.sub(lambda m, k=k, val=val: "<!-- NR:%s -->%s<!-- /NR -->" % (k, val), new)
    if miss:
        print("FAIL markers missing: %s" % ",".join(miss))
        return 2

    # after fill there must be no TBD inside NR markers
    left = re.findall(r"<!-- NR:.*?-->.*?<!-- /NR -->", new, re.DOTALL)
    left_tbd = [m for m in left if TBD in m]
    print("NR_SLOTS_AFTER=%d NR_TBD_LEFT=%d TBD_TOTAL_DOC_AFTER=%d" % (
        len(left), len(left_tbd), new.count(TBD)))
    if left_tbd:
        print("FAIL TBD left inside NR slots")
        return 2

    if not a.apply:
        print("DRY_RUN: no files changed (use --apply to write)")
        return 0

    with open(doc, "w", encoding="utf-8", newline="\n") as f:
        f.write(new)
    print("WROTE %s" % doc)

    if a.no_manifest:
        print("SKIP gen_manifest (--no-manifest)")
        return 0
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
