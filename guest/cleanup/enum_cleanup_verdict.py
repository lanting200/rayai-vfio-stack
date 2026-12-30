#!/usr/bin/env python3
"""enum_cleanup_verdict.py <run_dir> : parse i1865 O-W1-D Enum\\SCSI cleanup evidence.

Independent verification inputs:
  01_pre_recheck.out   (guest read-only recheck BEFORE)
  02_cleanup.out       (guest cleanup ps1: pre snapshot + reg export backup + delete + post)
  03_post_recheck.out  (guest read-only recheck AFTER, different script)
  04_fetch_backup.out  (base64 chunks of guest backup .reg, guest-reported sha256/bytes)

Checks (fail-closed):
  - guest hostname == EXPECT_HOST
  - pre top-level subkey set P; hits H = names matching HIT_RE
  - post top-level set Q == P - H  (set equality)
  - post has no HIT_RE-matching names
  - if H nonempty: cleanup output has CLEANUP_RC=0, every DELETE_RC=0, a BACKUP_SHA256,
    and the fetched backup decodes to the same sha256/bytes -> writes 05_enum_scsi_backup.reg
Verdict:
  CLEANED          if H nonempty and post clean and backup verified
  ALREADY_CLEAN    if H empty and post clean
  FAIL             otherwise
exit: 0 CLEANED/ALREADY_CLEAN; 20 FAIL
"""
import base64
import hashlib
import json
import pathlib
import re
import sys

EXPECT_HOST = "DESKTOP-7K2M4Q"
HIT_RE = re.compile(r"(qemu|virtio|vmware|vbox|xen|vmw|virtual)", re.I)


def read(p):
    try:
        return p.read_text(encoding="utf-8", errors="replace")
    except FileNotFoundError:
        return ""


def kv_one(text, key):
    m = re.search(rf"^{key}=(.*)$", text, re.M)
    return m.group(1).strip() if m else None


def multi(text, key):
    return [m.group(1).strip() for m in re.finditer(rf"^{key}=(.+)$", text, re.M)]


def main(run_dir: pathlib.Path) -> int:
    pre = read(run_dir / "01_pre_recheck.out")
    cln = read(run_dir / "02_cleanup.out")
    post = read(run_dir / "03_post_recheck.out")
    fetch = read(run_dir / "04_fetch_backup.out")

    problems = []

    host_pre = kv_one(pre, "COMPUTER")
    host_cln = kv_one(cln, "COMPUTER")
    host_post = kv_one(post, "COMPUTER")
    for tag, h in (("pre", host_pre), ("cleanup", host_cln), ("post", host_post)):
        if h is not None and h != EXPECT_HOST:
            problems.append(f"hostname mismatch in {tag}: {h} != {EXPECT_HOST}")
    if host_pre is None:
        problems.append("pre recheck produced no COMPUTER line (guest ps1 failed?)")

    pre_subs = multi(pre, "SUBKEY")
    pre_hits = multi(pre, "HIT_SUBKEY")
    post_subs = multi(post, "SUBKEY")
    post_hits = multi(post, "HIT_SUBKEY")

    # cross-check pre hits vs regex
    calc_hits = sorted(s for s in pre_subs if HIT_RE.search(s))
    if sorted(pre_hits) != calc_hits:
        problems.append(f"pre HIT_SUBKEY {pre_hits} != regex hits {calc_hits}")

    # cleanup ps1 internal pre/post
    c_pre = multi(cln, "PRE_SUBKEY")
    c_hits = multi(cln, "HIT_SUBKEY")
    c_post = multi(cln, "POST_SUBKEY")
    c_post_hits = multi(cln, "POST_SUBKEY")
    c_rc = kv_one(cln, "CLEANUP_RC")

    already = (kv_one(cln, "ALREADY_CLEAN") == "1")
    results = {"pre_subs": pre_subs, "pre_hits": pre_hits, "post_subs": post_subs,
               "post_hits": post_hits}

    backup_sha = kv_one(cln, "BACKUP_SHA256")
    backup_bytes = kv_one(cln, "BACKUP_BYTES")
    backup_path = kv_one(cln, "BACKUP_PATH")

    verdict = "FAIL"
    if cln and sorted(pre_subs) != sorted(c_pre):
        problems.append(f"cleanup pre snapshot {c_pre} != recheck pre {pre_subs}")

    if not problems:
        if not pre_hits:
            if post_hits:
                problems.append(f"pre had no hits but post has hits: {post_hits}")
            elif kv_one(pre, "HIT_COUNT") not in (None, "0"):
                problems.append("pre HIT_COUNT != 0 while HIT_SUBKEY list empty")
            else:
                verdict = "ALREADY_CLEAN"
        else:
            # CLEANED path
            if already:
                problems.append("ALREADY_CLEAN=1 contradicts nonempty pre hits")
            if c_rc != "0":
                problems.append(f"cleanup CLEANUP_RC={c_rc} != 0")
            for m in re.finditer(r"^DELETE_RC=(-?\d+) KEY=(.*)$", cln, re.M):
                if m.group(1) != "0":
                    problems.append(f"DELETE_RC={m.group(1)} for {m.group(2)}")
            expected_post = sorted(s for s in pre_subs if s not in set(pre_hits))
            if sorted(post_subs) != expected_post:
                problems.append(f"post subs {sorted(post_subs)} != expected {expected_post}")
            if post_hits:
                problems.append(f"post still has hits: {post_hits}")
            if sorted(c_post) != expected_post:
                problems.append(f"cleanup post list {sorted(c_post)} != expected {expected_post}")
            # backup verification
            if not backup_sha:
                problems.append("no BACKUP_SHA256 reported by cleanup")
            else:
                if kv_one(fetch, "BACKUP_PRESENT") != "1":
                    problems.append("fetched backup not present on guest (04)")
                fsha = kv_one(fetch, "BACKUP_SHA256")
                fbytes = kv_one(fetch, "BACKUP_BYTES")
                if fsha != backup_sha:
                    problems.append(f"guest fetch sha {fsha} != cleanup sha {backup_sha}")
                if backup_bytes and fbytes != backup_bytes:
                    problems.append(f"guest fetch bytes {fbytes} != cleanup bytes {backup_bytes}")
                chunks = {}
                for m in re.finditer(r"^B64CHUNK:(\d+):([A-Za-z0-9+/=]+)$", fetch, re.M):
                    chunks[int(m.group(1))] = m.group(2)
                nchunk = kv_one(fetch, "B64CHUNKS")
                if nchunk is not None and len(chunks) != int(nchunk):
                    problems.append(f"chunks {len(chunks)} != B64CHUNKS {nchunk}")
                b64 = "".join(chunks[i] for i in sorted(chunks))
                try:
                    raw = base64.b64decode(b64, validate=True)
                except Exception as e:
                    raw = b""
                    problems.append(f"base64 decode failed: {e}")
                if raw:
                    h = hashlib.sha256(raw).hexdigest()
                    if h != backup_sha:
                        problems.append(f"host-decoded backup sha {h} != guest {backup_sha}")
                    if backup_bytes and len(raw) != int(backup_bytes):
                        problems.append(f"host-decoded bytes {len(raw)} != guest {backup_bytes}")
                    # write host-side backup copy
                    out = run_dir / "05_enum_scsi_backup.reg"
                    out.write_bytes(raw)
                    (run_dir / "05_fetch_verify.txt").write_text(
                        f"BACKUP_PATH_GUEST={backup_path}\nBACKUP_BYTES={len(raw)}\n"
                        f"BACKUP_SHA256={h}\nHOST_COPY={out.name}\n"
                        f"MATCH_GUEST_SHA={h == backup_sha}\n",
                        encoding="utf-8")
            if not problems:
                verdict = "CLEANED"

    info = {
        "verdict": verdict,
        "problems": problems,
        "host": host_pre,
        "pre_subkeys": pre_subs,
        "pre_hits": pre_hits,
        "post_subkeys": post_subs,
        "post_hits": post_hits,
        "cleanup_rc": c_rc,
        "already_clean": already,
        "backup_path_guest": backup_path,
        "backup_sha256": backup_sha,
        "backup_bytes": backup_bytes,
        "run_dir": str(run_dir),
    }
    print(f"CLEANUP_VERDICT={verdict}")
    print(f"PRE_SUBKEYS={';'.join(pre_subs)}")
    print(f"PRE_HITS={';'.join(pre_hits)}")
    print(f"POST_SUBKEYS={';'.join(post_subs)}")
    print(f"POST_HITS={';'.join(post_hits)}")
    print(f"BACKUP_GUEST_PATH={backup_path}")
    print(f"BACKUP_SHA256={backup_sha}")
    print(f"BACKUP_BYTES={backup_bytes}")
    print(f"PROBLEMS={len(problems)}")
    for p in problems:
        print(f"PROBLEM={p}")
    (run_dir / "06_verdict.json").write_text(json.dumps(info, ensure_ascii=False, indent=2),
                                            encoding="utf-8")
    return 0 if verdict in ("CLEANED", "ALREADY_CLEAN") and not problems else 20


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("usage: enum_cleanup_verdict.py <run_dir>", file=sys.stderr)
        sys.exit(2)
    sys.exit(main(pathlib.Path(sys.argv[1])))
