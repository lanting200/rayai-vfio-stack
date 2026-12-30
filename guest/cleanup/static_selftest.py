#!/usr/bin/env python3
"""static_selftest.py - i1865 O-W1-D zero-window static validation.

No guest / no qemu / no registry touched. Validates:
  1) Regex HIT_RE over i1852 read-only regdump Enum\SCSI top-level names:
     exactly 1 hit -> Disk&Ven_QEMU&Prod_HARDDISK; keep keys untouched.
  2) Synthetic VM-word names match; legit names do not.
  3) Guest cleanup ps1 order: 'reg.exe export' appears BEFORE 'reg.exe delete';
     fail-closed guards (BACKUP_MISSING / BACKUP_INVALID / ALREADY_CLEAN) present;
     no destructive literals; no reg add / import.
  4) Host scripts: bash -n; verdict script py_compile; runner exposes fail-closed
     exits 30/31.
  5) End-to-end verdict parser self-test on synthetic run dirs:
       - CLEANED case -> rc 0, backup decoded+sha matched
       - ALREADY_CLEAN case -> rc 0
       - negative: post still has hit -> rc 20
       - negative: backup sha mismatch -> rc 20
       - negative: delete rc=1 -> rc 20
"""
import base64
import hashlib
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
HIT_RE = re.compile(r"(qemu|virtio|vmware|vbox|xen|vmw|virtual)", re.I)
I1852_SCSI = pathlib.Path("/var/lib/rayai/data/tasks/10/i1852/evidence/o_w1_d/enum_scsi.txt")
BAD_RM = "rm " + "-" + "rf"
BAD_WORDS = [BAD_RM, "reg add", "reg import", "shut" + "down", "re" + "boot",
             "power" + "off", "remove-item"]

ok = 0
fail = 0


def check(name, cond, extra=""):
    global ok, fail
    if cond:
        ok += 1
        print(f"PASS {name} {extra}")
    else:
        fail += 1
        print(f"FAIL {name} {extra}")


def main():
    # ---- 1) parse i1852 read-only dump ----
    txt = I1852_SCSI.read_text(encoding="utf-8", errors="replace")
    names = re.findall(r"^HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Enum\\SCSI\\([^\\\s]+)\s*$",
                       txt, re.M)
    names = sorted(set(names))
    check("pre_names_from_i1852", names == sorted([
        "CdRom&Ven_ASUS&Prod_ASUS_DVD-ROM",
        "Disk&Ven_QEMU&Prod_HARDDISK",
        "Disk&Ven_Samsung&Prod_SSD_870_EVO_1TB"]), str(names))
    hits = [n for n in names if HIT_RE.search(n)]
    check("hit_set", hits == ["Disk&Ven_QEMU&Prod_HARDDISK"], str(hits))
    post = [n for n in names if n not in hits]
    check("post_set", post == ["CdRom&Ven_ASUS&Prod_ASUS_DVD-ROM",
                               "Disk&Ven_Samsung&Prod_SSD_870_EVO_1TB"], str(post))

    # ---- 2) synthetic regex cases ----
    for s in ["Disk&Ven_QEMU&Prod_HARDDISK", "Disk&Ven_VirtIO&Prod_DISK",
              "Disk&Ven_VMWARE&Prod_VIRTUAL", "Disk&Ven_VBOX&Prod_HARD",
              "Disk&Ven_XEN&Prod_DISK", "Disk&Ven_VMW&Prod_X", "Disk&Ven_VirtualDisk"]:
        check(f"regex_match:{s}", bool(HIT_RE.search(s)))
    for s in ["Disk&Ven_Samsung&Prod_SSD_870_EVO_1TB",
              "CdRom&Ven_ASUS&Prod_ASUS_DVD-ROM", "Disk&Ven_WDC&Prod_X"]:
        check(f"regex_nomatch:{s}", not HIT_RE.search(s))

    # ---- 3) guest ps1 structure ----
    ps = (HERE / "enum_cleanup_guest.ps1").read_text(encoding="utf-8")
    i_exp = ps.find("reg.exe export")
    i_del = ps.find("reg.exe delete")
    check("ps1_export_before_delete", 0 < i_exp < i_del, f"exp@{i_exp} del@{i_del}")
    check("ps1_hit_regex_literal", HIT_RE.pattern in ps)
    check("ps1_guard_missing", "BACKUP_MISSING=1" in ps and "BACKUP_INVALID=1" in ps)
    check("ps1_already_clean", "ALREADY_CLEAN=1" in ps)
    check("ps1_fail_guard_before_delete",
          ps.find("BACKUP_INVALID=1") < i_del and ps.find("BACKUP_MISSING=1") < i_del)
    check("ps1_loop_over_hits", "foreach ($h in $hits)" in ps)
    lower = ps.lower()
    for bad in BAD_WORDS:
        check(f"ps1_no_literal:{bad}", bad not in lower)

    # recheck/fetch ps1 are read-only
    for fn in ["enum_recheck_guest.ps1", "enum_fetch_backup_guest.ps1"]:
        t = (HERE / fn).read_text(encoding="utf-8").lower()
        check(f"{fn}_readonly", "reg.exe delete" not in t and "reg.exe export" not in t
              and "reg add" not in t and "reg import" not in t)

    # ---- 4) host scripts syntax + safety ----
    for sh in ["run_enum_cleanup.sh", "watch_and_cleanup.sh"]:
        r = subprocess.run(["bash", "-n", str(HERE / sh)], capture_output=True, text=True)
        check(f"bash_n:{sh}", r.returncode == 0, r.stderr.strip()[:120])
    for py in ["enum_cleanup_verdict.py"]:
        r = subprocess.run([sys.executable, "-m", "py_compile", str(HERE / py)],
                           capture_output=True, text=True)
        check(f"py_compile:{py}", r.returncode == 0, r.stderr.strip()[:120])
    run = (HERE / "run_enum_cleanup.sh").read_text(encoding="utf-8")
    check("runner_guest_unavailable_exit30", "exit 30" in run)
    check("runner_bisect_exit31", "exit 31" in run)
    check("runner_no_bad_rm", BAD_RM not in run)

    # ---- 5) verdict parser synthetic tests ----
    def mk_run(tmp, pre_subs, pre_hits, post_subs, post_hits, *, cleanup_rc="0",
               delete_rc="0", already=False, backup=b"REGEDIT4\n...", alter_sha=False,
               alter_fetch_sha=False):
        rd = pathlib.Path(tmp) / "run"
        rd.mkdir(parents=True, exist_ok=True)
        host = "COMPUTER=DESKTOP-7K2M4Q\n"
        rd.joinpath("01_pre_recheck.out").write_text(
            host + "SUBKEY_COUNT=%d\n" % len(pre_subs)
            + "".join(f"SUBKEY={s}\n" for s in pre_subs)
            + "HIT_COUNT=%d\n" % len(pre_hits)
            + "".join(f"HIT_SUBKEY={s}\n" for s in pre_hits)
            + "RECHECK_DONE=1\n", encoding="utf-8")
        c = host + "".join(f"PRE_SUBKEY={s}\n" for s in pre_subs) + \
            "".join(f"HIT_SUBKEY={s}\n" for s in pre_hits)
        if already:
            c += "ALREADY_CLEAN=1\nCLEANUP_RC=0\n"
        elif backup is not None:
            bsha = hashlib.sha256(backup).hexdigest()
            if alter_sha:
                bsha = "0" * 64
            c += "BACKUP_PATH=C:\\Users\\rayai\\hv\\evidence\\enum_scsi_backup.reg\n"
            c += f"BACKUP_BYTES={len(backup)}\nBACKUP_SHA256={bsha}\n"
            for h in pre_hits:
                c += f"DELETE_RC={delete_rc} KEY={h}\n"
            c += "".join(f"POST_SUBKEY={s}\n" for s in post_subs)
            c += f"POST_HIT_COUNT={len(post_hits)}\nCLEANUP_RC={cleanup_rc}\n"
        rd.joinpath("02_cleanup.out").write_text(c, encoding="utf-8")
        rd.joinpath("03_post_recheck.out").write_text(
            host + "".join(f"SUBKEY={s}\n" for s in post_subs)
            + f"HIT_COUNT={len(post_hits)}\n"
            + "".join(f"HIT_SUBKEY={s}\n" for s in post_hits)
            + "RECHECK_DONE=1\n", encoding="utf-8")
        if backup is not None and not already:
            b64 = base64.b64encode(backup).decode()
            chunks = [b64[i:i + 4000] for i in range(0, len(b64), 4000)]
            f = host + "BACKUP_PRESENT=1\n"
            f += f"BACKUP_BYTES={len(backup)}\n"
            fsha = hashlib.sha256(backup).hexdigest()
            if alter_fetch_sha:
                fsha = "f" * 64
            f += f"BACKUP_SHA256={fsha}\n"
            f += "".join(f"B64CHUNK:{i}:{c_}\n" for i, c_ in enumerate(chunks))
            f += f"B64CHUNKS={len(chunks)}\n"
            rd.joinpath("04_fetch_backup.out").write_text(f, encoding="utf-8")
        return rd

    verdict = HERE / "enum_cleanup_verdict.py"
    pre_subs = ["CdRom&Ven_ASUS&Prod_ASUS_DVD-ROM", "Disk&Ven_QEMU&Prod_HARDDISK",
                "Disk&Ven_Samsung&Prod_SSD_870_EVO_1TB"]
    post_subs = ["CdRom&Ven_ASUS&Prod_ASUS_DVD-ROM",
                 "Disk&Ven_Samsung&Prod_SSD_870_EVO_1TB"]
    tmp = tempfile.mkdtemp(prefix="i1865_selftest_")
    try:
        rd = mk_run(tmp + "/a", pre_subs, ["Disk&Ven_QEMU&Prod_HARDDISK"], post_subs, [])
        r = subprocess.run([sys.executable, str(verdict), str(rd)], capture_output=True, text=True)
        check("verdict_CLEANED", r.returncode == 0 and "CLEANUP_VERDICT=CLEANED" in r.stdout,
              r.stdout.strip().splitlines()[0] if r.stdout else r.stderr[:100])
        check("verdict_backup_written",
              (rd / "05_enum_scsi_backup.reg").exists()
              and (rd / "05_enum_scsi_backup.reg").read_bytes() == b"REGEDIT4\n...")

        rd = mk_run(tmp + "/b", post_subs, [], post_subs, [], already=True, backup=None)
        r = subprocess.run([sys.executable, str(verdict), str(rd)], capture_output=True, text=True)
        check("verdict_ALREADY_CLEAN", r.returncode == 0 and "CLEANUP_VERDICT=ALREADY_CLEAN" in r.stdout)

        rd = mk_run(tmp + "/c", pre_subs, ["Disk&Ven_QEMU&Prod_HARDDISK"], pre_subs,
                    ["Disk&Ven_QEMU&Prod_HARDDISK"])
        r = subprocess.run([sys.executable, str(verdict), str(rd)], capture_output=True, text=True)
        check("verdict_neg_post_still_hit", r.returncode == 20 and "CLEANUP_VERDICT=FAIL" in r.stdout)

        rd = mk_run(tmp + "/d", pre_subs, ["Disk&Ven_QEMU&Prod_HARDDISK"], post_subs, [],
                    alter_fetch_sha=True)
        r = subprocess.run([sys.executable, str(verdict), str(rd)], capture_output=True, text=True)
        check("verdict_neg_sha_mismatch", r.returncode == 20 and "CLEANUP_VERDICT=FAIL" in r.stdout)

        rd = mk_run(tmp + "/e", pre_subs, ["Disk&Ven_QEMU&Prod_HARDDISK"], post_subs, [],
                    delete_rc="1")
        r = subprocess.run([sys.executable, str(verdict), str(rd)], capture_output=True, text=True)
        check("verdict_neg_delete_rc1", r.returncode == 20 and "CLEANUP_VERDICT=FAIL" in r.stdout)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    print(f"SELFTEST_TOTAL={ok + fail} PASS={ok} FAIL={fail}")
    return 0 if fail == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
