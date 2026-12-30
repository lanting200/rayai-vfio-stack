#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""pin_diff_whitelist_i2504.py — 预期 pin 差异白名单门（i2504，零窗口静态）

意图 2504：把 i2493 collector r4 接线进 i2496 window20 完整窗脚本后，
执行器/wrapper 的 pin 常量会相对 i2496 base 发生变化。本门把「预期 pin 差异」
**精确写成 4 条断言级白名单**（其余任何差异一律 fail-closed，rc 20）：

  1. asset.collector_env_path   executor L739   I2184_COLLECTOR_PIN
       $HERE/collect_stateA_541n_r3.sh  ->  $HERE/collector/collect/collect_stateA_541n.sh
  2. asset.collector_env_sha    executor L740   I2184_COLLECTOR_SHA_PIN
       f753c796...  ->  7128b37c...
  3. asset.eof_pafish_ps1       executor L762   EOF_PAFISH_PS1_SHA  (+ TOOLS_EOF L75 路径)
       86be4c9b...  ->  e8266609...
  4. asset.wrapper              executor L737   WRAPPER / WRAPPER_SHA
       40cf7472...  ->  f80e2b9a...  (+ wrapper L66 pin -> wrapper L187 check_eof_tools)

实现：对 base 与 wired 两个文件做逐行 diff（difflib.SequenceMatcher），要求
  - 执行器恰好 6 处 1:1 行替换、且每对 (old,new) 都在上面的允许表内；
  - wrapper 恰好 1 处 1:1 行替换（I1964_EOF_PAFISH_SHA_PIN 86be -> e826）；
  - 不允许新增/删除行、不允许其它任何行变化；
  - 4 条白名单条目必须全部出现一次；文件 sha 必须等于各自 pin。

退出码：0 = PASS；20 = FAIL_CLOSED（任何预期外差异 / 缺项 / sha 不符）。
"""
from __future__ import annotations

import argparse
import difflib
import hashlib
import sys

BASE_EXEC_SHA = "9cddf9dc21a05cd824bc46cd2b9128c4faa72da6924359e1555c807f429e2854"
WIRED_EXEC_SHA = "6977ab72950e364cb6333f5826dc93f87a412b636a5aca8b17a3ba1d1a82ccf5"
BASE_WRAPPER_SHA = "40cf7472062250f50f611a4fb4f3fe2ccf875a7db147cee16767b274e9f676ea"
WIRED_WRAPPER_SHA = "f80e2b9ae915b168c986ea84de4338a8648ce62b61eb59a0ae8e0db818c105ef"

# ---- 4 条白名单条目（断言级；顺序固定） ----
WHITELIST = [
    (1, "asset.collector_env_path", "executor:L739", "I2184_COLLECTOR_PIN"),
    (2, "asset.collector_env_sha", "executor:L740", "I2184_COLLECTOR_SHA_PIN"),
    (3, "asset.eof_pafish_ps1", "executor:L762", "EOF_PAFISH_PS1_SHA(+TOOLS_EOF L75)"),
    (4, "asset.wrapper", "executor:L737",
     "WRAPPER/WRAPPER_SHA(+wrapper L66 -> L187 check_eof_tools)"),
]

ALLOWED_EXEC = {
    ('WRAPPER="$T10/i2293/win16/executor/w1r2_collect_alk_guard_wrapper.sh"',
     'WRAPPER="$HERE/collector/w1r2_collect_alk_guard_wrapper.sh"'),
    ('WRAPPER_SHA="40cf7472062250f50f611a4fb4f3fe2ccf875a7db147cee16767b274e9f676ea"',
     'WRAPPER_SHA="f80e2b9ae915b168c986ea84de4338a8648ce62b61eb59a0ae8e0db818c105ef"'),
    ('I2184_COLLECTOR_PIN="$HERE/collect_stateA_541n_r3.sh"',
     'I2184_COLLECTOR_PIN="$HERE/collector/collect/collect_stateA_541n.sh"'),
    ('I2184_COLLECTOR_SHA_PIN="f753c796a1e23b9b55ae7c57dec3538f61a5746c11bdc1aa7d31f65a060e8dc7"',
     'I2184_COLLECTOR_SHA_PIN="adaeec225129993f14cfc02b838df9a1f815b9e2c3f44a094b3fb8e50d9a66b3"'),
    ('TOOLS_EOF="${EOF_TOOLS_DIR:-$T10/i1952/tools_eof}"',
     'TOOLS_EOF="${EOF_TOOLS_DIR:-$HERE/collector/tools_eof}"'),
    ('EOF_PAFISH_PS1_SHA="86be4c9ba3844b1ac3d404c101da7e0a6e2d6bf57a783b4ebced1acf6025d4c7"',
     'EOF_PAFISH_PS1_SHA="e826660909be4411971fa92b888b15fbb04a7fee150e53a8a9e7b3bae1df23cc"'),
}
ALLOWED_WRAPPER = {
    ('I1964_EOF_PAFISH_SHA_PIN="86be4c9ba3844b1ac3d404c101da7e0a6e2d6bf57a783b4ebced1acf6025d4c7"',
     'I1964_EOF_PAFISH_SHA_PIN="e826660909be4411971fa92b888b15fbb04a7fee150e53a8a9e7b3bae1df23cc"'),
}


def sha_of(path: str) -> str:
    try:
        with open(path, "rb") as fh:
            return hashlib.sha256(fh.read()).hexdigest()
    except Exception:
        return ""


def read_lines(path: str):
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        return fh.read().splitlines()


def line_diff(base_lines, wired_lines):
    """Return (changed_pairs, added, deleted). changed_pairs: list of (old,new,line_no)."""
    sm = difflib.SequenceMatcher(None, base_lines, wired_lines, autojunk=False)
    pairs, added, deleted = [], [], []
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == "equal":
            continue
        if tag == "replace" and (i2 - i1) == (j2 - j1):
            for k in range(i2 - i1):
                pairs.append((base_lines[i1 + k], wired_lines[j1 + k], i1 + k + 1))
        elif tag == "insert":
            added.extend(wired_lines[j1:j2])
        else:
            deleted.extend(base_lines[i1:i2])
    return pairs, added, deleted


def check_pair_set(pairs, allowed, label):
    ok = True
    seen = set()
    for old, new, ln in pairs:
        if (old, new) in allowed:
            seen.add((old, new))
            print("PIN_DIFF_ALLOWED %s line=%d :: %s" % (label, ln, new.split("=")[0]))
        else:
            ok = False
            print("PIN_DIFF_VIOLATION %s line=%d old=%r new=%r" % (label, ln, old, new))
    missing = allowed - seen
    if missing:
        ok = False
        for old, new in sorted(missing):
            print("PIN_DIFF_MISSING %s expected_change_not_found :: %s" % (label, new.split("=")[0]))
    return ok


def emit_wired(base_path: str, out_path: str) -> int:
    """Apply the 6 whitelisted executor pin replacements to base -> out (deterministic)."""
    s = open(base_path, encoding="utf-8").read()
    for old, new in sorted(ALLOWED_EXEC):
        if s.count(old) != 1:
            print("PIN_APPLY_FAIL count=%d :: %s" % (s.count(old), old.split("=")[0]))
            return 20
        s = s.replace(old, new)
    with open(out_path, "w", encoding="utf-8") as fh:
        fh.write(s)
    print("PIN_APPLY_OK out=%s sha=%s" % (out_path, hashlib.sha256(s.encode()).hexdigest()))
    return 0


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--emit-wired", action="store_true",
                    help="emit the wired executor from --base into --out (6 allowed replacements)")
    ap.add_argument("--base", default="")
    ap.add_argument("--out", default="")
    ap.add_argument("--base-exec", default="")
    ap.add_argument("--wired-exec", default="")
    ap.add_argument("--base-wrapper", default="")
    ap.add_argument("--wired-wrapper", default="")
    ap.add_argument("--base-exec-sha", default=BASE_EXEC_SHA)
    ap.add_argument("--wired-exec-sha", default=WIRED_EXEC_SHA)
    ap.add_argument("--base-wrapper-sha", default=BASE_WRAPPER_SHA)
    ap.add_argument("--wired-wrapper-sha", default=WIRED_WRAPPER_SHA)
    a = ap.parse_args()

    if a.emit_wired:
        if not a.base or not a.out:
            print("PIN_APPLY_FAIL need --base and --out")
            return 2
        return emit_wired(a.base, a.out)

    for need in ("base_exec", "wired_exec", "base_wrapper", "wired_wrapper"):
        if not getattr(a, need):
            print("PIN_DIFF_WHITELIST=FAIL missing --%s" % need.replace("_", "-"))
            return 20

    fails = 0

    # ---- 1. file sha pins ----
    for label, path, want in (
        ("base_exec", a.base_exec, a.base_exec_sha),
        ("wired_exec", a.wired_exec, a.wired_exec_sha),
        ("base_wrapper", a.base_wrapper, a.base_wrapper_sha),
        ("wired_wrapper", a.wired_wrapper, a.wired_wrapper_sha),
    ):
        got = sha_of(path)
        if got == want:
            print("PIN_SHA_OK %s sha=%s" % (label, got))
        else:
            fails += 1
            print("PIN_SHA_MISMATCH %s got=%s want=%s path=%s" % (label, got or "MISSING", want, path))

    if fails:
        print("PIN_DIFF_WHITELIST=FAIL entries=4")
        return 20

    # ---- 2. whitelist entries (exactly 4) ----
    print("PIN_WHITELIST_ENTRIES=%d" % len(WHITELIST))
    for n, assert_name, loc, const in WHITELIST:
        print("PIN_WHITELIST_ENTRY %d assert=%s loc=%s const=%s" % (n, assert_name, loc, const))

    # ---- 3. executor diff ----
    try:
        bp, ba, bd = line_diff(read_lines(a.base_exec), read_lines(a.wired_exec))
    except Exception as e:  # noqa: BLE001
        print("PIN_DIFF_READ_FAIL exec err=%r" % (e,))
        print("PIN_DIFF_WHITELIST=FAIL entries=4")
        return 20
    if ba or bd:
        fails += 1
        for x in ba[:5]:
            print("PIN_DIFF_VIOLATION exec ADDED %r" % (x,))
        for x in bd[:5]:
            print("PIN_DIFF_VIOLATION exec DELETED %r" % (x,))
    if not check_pair_set(bp, ALLOWED_EXEC, "exec"):
        fails += 1
    if len(bp) != len(ALLOWED_EXEC):
        fails += 1
        print("PIN_DIFF_COUNT_VIOLATION exec changed_lines=%d want=%d" % (len(bp), len(ALLOWED_EXEC)))

    # ---- 4. wrapper diff ----
    try:
        wp, wa, wd = line_diff(read_lines(a.base_wrapper), read_lines(a.wired_wrapper))
    except Exception as e:  # noqa: BLE001
        print("PIN_DIFF_READ_FAIL wrapper err=%r" % (e,))
        print("PIN_DIFF_WHITELIST=FAIL entries=4")
        return 20
    if wa or wd:
        fails += 1
        for x in wa[:5]:
            print("PIN_DIFF_VIOLATION wrapper ADDED %r" % (x,))
        for x in wd[:5]:
            print("PIN_DIFF_VIOLATION wrapper DELETED %r" % (x,))
    if not check_pair_set(wp, ALLOWED_WRAPPER, "wrapper"):
        fails += 1
    if len(wp) != len(ALLOWED_WRAPPER):
        fails += 1
        print("PIN_DIFF_COUNT_VIOLATION wrapper changed_lines=%d want=%d" % (len(wp), len(ALLOWED_WRAPPER)))

    if fails:
        print("PIN_DIFF_WHITELIST=FAIL entries=4 fails=%d" % fails)
        return 20
    print("PIN_DIFF_WHITELIST=PASS entries=4 exec_changed=%d wrapper_changed=%d" % (len(bp), len(wp)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
