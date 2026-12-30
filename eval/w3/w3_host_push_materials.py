#!/usr/bin/env python3
"""w3_host_push_materials.py — i2882 host-side pusher for the 3 big W3 materials.

Usage: w3_host_push_materials.py <port> <path|name|sha256|size> [...]

Channel: slirp hostfwd added at runtime via QMP human-monitor-command
`hostfwd_add net0 tcp:127.0.0.1:<port>-:<port>` (no run.sh change; B-tier
run.sh keeps restrict=on).  Connects to 127.0.0.1:<port>, which slirp forwards
to guest 10.0.2.15:<port> where w3_recv_materials.ps1 listens.

Per file:  "PUT <name> <length>\n" + raw bytes  ->  "OK <sha256>\n" | "ERR ...\n"
Fail-closed: local sha/size must match the pinned value; the guest-returned
sha256 must match the pinned value; any mismatch => exit 1.
"""
import hashlib
import os
import socket
import sys
import time


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(4 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def connect(port, timeout=120):
    t0 = time.time()
    last = None
    while time.time() - t0 < timeout:
        try:
            s = socket.create_connection(("127.0.0.1", port), timeout=10)
            s.settimeout(3600)
            return s
        except OSError as e:
            last = e
            time.sleep(1.0)
    raise SystemExit("MAT_PUSH_CONNECT_FAIL port=%d err=%r" % (port, last))


def _push_once(port, path, name, want_sha, size):
    s = connect(port)
    buf = b""
    try:
        s.sendall(("PUT %s %d\n" % (name, size)).encode("ascii"))
        sent = 0
        last = time.time()
        with open(path, "rb") as fh:
            while True:
                chunk = fh.read(4 << 20)
                if not chunk:
                    break
                s.sendall(chunk)
                sent += len(chunk)
                if time.time() - last > 15:
                    print("MAT_PUSH progress name=%s sent=%d/%d" % (name, sent, size), flush=True)
                    last = time.time()
        while not buf.endswith(b"\n"):
            d = s.recv(1)
            if not d:
                break
            buf += d
            if len(buf) > 512:
                break
    finally:
        try:
            s.close()
        except OSError:
            pass
    return buf.decode("ascii", "replace").strip()


def push(port, path, name, want_sha, want_size, attempts=4):
    if not os.path.isfile(path):
        print("MAT_PUSH_LOCAL_MISSING name=%s path=%s" % (name, path), flush=True)
        return False
    size = os.path.getsize(path)
    if size != want_size:
        print("MAT_PUSH_LOCAL_SIZE_MISMATCH name=%s got=%d want=%d" % (name, size, want_size), flush=True)
        return False
    got_local = sha256_file(path)
    if got_local != want_sha:
        print("MAT_PUSH_LOCAL_SHA_MISMATCH name=%s got=%s want=%s" % (name, got_local, want_sha), flush=True)
        return False
    reply = ""
    for att in range(1, attempts + 1):
        try:
            reply = _push_once(port, path, name, want_sha, size)
        except (OSError, socket.timeout) as e:
            reply = "ATTEMPT_ERR %r" % (e,)
        except SystemExit as e:
            reply = "ATTEMPT_ERR %s" % (e,)
        if reply.startswith("OK "):
            got = reply.split()[1].lower()
            if got == want_sha:
                print("MAT_PUSH_OK name=%s bytes=%d sha=%s attempt=%d" % (name, size, got, att), flush=True)
                return True
            print("MAT_PUSH_SHA_MISMATCH name=%s got=%s want=%s" % (name, got, want_sha), flush=True)
            return False
        print("MAT_PUSH retry name=%s attempt=%d reply=%r" % (name, att, reply[:120]), flush=True)
        time.sleep(2)
    print("MAT_PUSH_FAIL name=%s reply=%r" % (name, reply), flush=True)
    return False


def main():
    if len(sys.argv) < 3:
        print("usage: %s <port> <path|name|sha256|size> ..." % sys.argv[0], flush=True)
        return 2
    port = int(sys.argv[1])
    ok = True
    for spec in sys.argv[2:]:
        parts = spec.split("|")
        if len(parts) != 4:
            print("MAT_PUSH_BAD_SPEC %r" % spec, flush=True)
            ok = False
            break
        path, name, sha, size = parts[0], parts[1], parts[2], int(parts[3])
        if not push(port, path, name, sha, size):
            ok = False
            break
    print("MAT_PUSH_ALL_OK=%d" % (1 if ok else 0), flush=True)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
