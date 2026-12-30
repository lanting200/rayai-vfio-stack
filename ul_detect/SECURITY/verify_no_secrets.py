#!/usr/bin/env python3
"""DELIVERY_FOR_GIT secret hygiene scanner (non-applied, read-only).

Checks every file in the delivery directory for:
  1. the plaintext pfx passphrase token (read at runtime from
     /var/lib/rayai/data/tasks/11/certs_pass.txt; NEVER printed/embedded),
  2. PEM/PKCS#12 private-key markers,
  3. forbidden file-name patterns (*.pfx, *.p12, *.key, *.kdbx, *.pass).

It only prints counts and relative paths; it never echoes secret bytes.
Exit code 0 = clean, 2 = hit.
"""
import hashlib
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SELF = os.path.abspath(__file__)
PASSFILE = "/var/lib/rayai/data/tasks/11/certs_pass.txt"
KEY_MARKERS = [b"BEGIN RSA PRIVATE KEY", b"BEGIN EC PRIVATE KEY",
               b"BEGIN ENCRYPTED PRIVATE KEY", b"BEGIN PRIVATE KEY",
               b"BEGIN PKCS12", b"BEGIN OPENSSH PRIVATE KEY"]
BAD_EXT = (".pfx", ".p12", ".key", ".kdbx", ".pass")


def main():
    hits = []
    scanned = 0
    token = b""
    if os.path.exists(PASSFILE):
        raw = open(PASSFILE, "rb").read()
        token = raw.strip()
        # only the hash prefix is ever shown, and not the token itself
        print("passfile_present=1 token_len=%d token_sha256_12=%s" % (
            len(token), hashlib.sha256(token).hexdigest()[:12]))
    else:
        print("passfile_present=0 (token scan skipped)")
    skipped_self = 0
    for dp, _dn, fn in os.walk(ROOT):
        for name in fn:
            p = os.path.join(dp, name)
            rel = os.path.relpath(p, ROOT)
            if os.path.abspath(p) == SELF:
                # the scanner's own KEY_MARKERS literals would otherwise
                # self-hit; excluded by design (documented in README.md).
                skipped_self = 1
                continue
            scanned += 1
            if name.lower().endswith(BAD_EXT):
                hits.append((rel, "bad_extension"))
                continue
            try:
                data = open(p, "rb").read()
            except Exception as e:
                hits.append((rel, "read_error:%s" % e))
                continue
            if token and token in data:
                hits.append((rel, "pass_token"))
            for m in KEY_MARKERS:
                if m in data:
                    hits.append((rel, "key_marker:" + m.decode("ascii", "replace")))
                    break
    print("scope=DELIVERY_FOR_GIT (certs/ not present in package; excluded by design)")
    print("self_excluded=%d files_scanned=%d hits=%d" % (skipped_self, scanned, len(hits)))
    for rel, why in hits:
        print("HIT %s :: %s" % (rel, why))
    return 0 if not hits else 2


if __name__ == "__main__":
    sys.exit(main())
