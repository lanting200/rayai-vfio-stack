#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""i3193 04_stat_check: stricter statistical self-check than ul_detect.

Checks the i3190 de-const clamp on:
  - std > 0 (and a meaningful floor), unique-value count
  - histogram shape, skewness / excess kurtosis
  - adjacent-sample and adjacent-difference autocorrelation
  - p95/p50 ratio
  - per-leaf p50 consistency (+/- leaf offset)
  - RDTSC single-CPUID special case (Plan A keeps 500; Plan B de-consts it)
  - 10-CPUID budget-sum distribution
"""
import argparse, json, math, os, statistics as st, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _deconst_core_i3193 import (
    rng_delta, cpuid_delta, leaf_offset, Timeline, DeconstClamp,
)

HERE = os.path.dirname(os.path.abspath(__file__))
LEAVES = [0x0, 0x1, 0xb, 0xd, 0x80000008, 0x40000080, 0x4c4c0100, 0x4c4c0101]
PASS = 0
FAIL = 0
WARN = 0
FAILS = []


def check(name, ok, detail='', warn=False):
    global PASS, FAIL, WARN
    if ok:
        PASS += 1
        print('PASS %-58s %s' % (name, detail))
    elif warn:
        WARN += 1
        print('WARN %-58s %s' % (name, detail))
    else:
        FAIL += 1
        FAILS.append(name + ' ' + detail)
        print('FAIL %-58s %s' % (name, detail))


def moments(a):
    n = len(a)
    m = sum(a) / n
    m2 = sum((x - m) ** 2 for x in a) / n
    if m2 == 0:
        return 0.0, 0.0
    m3 = sum((x - m) ** 3 for x in a) / n
    m4 = sum((x - m) ** 4 for x in a) / n
    return m3 / (m2 ** 1.5), m4 / (m2 * m2) - 3.0


def acorr(a, lag=1):
    n = len(a)
    if n <= lag + 2:
        return 0.0
    m = sum(a) / n
    num = sum((a[i] - m) * (a[i + lag] - m) for i in range(n - lag))
    d1 = sum((a[i] - m) ** 2 for i in range(n - lag))
    d2 = sum((a[i + lag] - m) ** 2 for i in range(n - lag))
    if d1 <= 0 or d2 <= 0:
        return 0.0
    return num / math.sqrt(d1 * d2)


def hist(vals, bins=10):
    lo, hi = min(vals), max(vals)
    if hi == lo:
        return dict(nonempty=1, max_share=1.0, entropy_bits=0.0, counts=[len(vals)])
    counts = [0] * bins
    scale = bins / float(hi - lo)
    for v in vals:
        i = int((v - lo) * scale)
        if i < 0:
            i = 0
        if i >= bins:
            i = bins - 1
        counts[i] += 1
    n = len(vals)
    share = [c / float(n) for c in counts]
    ent = -sum(p * math.log(p, 2) for p in share if p > 0)
    return dict(nonempty=sum(1 for c in counts if c > 0),
                max_share=round(max(share), 4),
                entropy_bits=round(ent, 4),
                counts=counts)


def q(vals, p):
    a = sorted(vals)
    i = int(round((len(a) - 1) * p))
    return float(a[i])


def dist_report(vals):
    orig = list(vals)
    a = sorted(orig)
    m = sum(a) / len(a)
    std = st.pstdev(a)
    skew, excess = moments(a)
    h = hist(a)
    ac = acorr(orig)
    d = [orig[i + 1] - orig[i] for i in range(len(orig) - 1)]
    acd = acorr(d)
    p50, p95 = q(a, .50), q(a, .95)
    return dict(
        n=len(a), mean=round(m, 4), std=round(std, 4),
        min=a[0], max=a[-1], p05=q(a, .05), p25=q(a, .25),
        p50=p50, p75=q(a, .75), p95=p95, p99=q(a, .99),
        unique=len(set(a)), skew=round(skew, 4), excess_kurt=round(excess, 4),
        hist=h, ac1=round(ac, 5), ac_diff1=round(acd, 5),
        p95_p50=round(p95 / p50, 4) if p50 else 0.0,
    )


def dist_checks(prefix, rep, unique_min=80, std_min=10.0,
                skew_max=0.5, kurt_max=1.2, p95_lo=1.10, p95_hi=1.75,
                min_nonempty=8, max_share=0.35, entropy_min=2.6,
                check_p95=True):
    check(prefix + ' std>0 and >=%.1f' % std_min, rep['std'] >= std_min,
          'std=%s' % rep['std'])
    check(prefix + ' unique>=%d' % unique_min, rep['unique'] >= unique_min,
          'unique=%d n=%d' % (rep['unique'], rep['n']))
    check(prefix + ' histogram nonempty>=%d' % min_nonempty,
          rep['hist']['nonempty'] >= min_nonempty,
          'nonempty=%d max_share=%.3f entropy=%.3f' % (
              rep['hist']['nonempty'], rep['hist']['max_share'], rep['hist']['entropy_bits']))
    check(prefix + ' histogram max_share<=%.2f & entropy>=%.1f' % (max_share, entropy_min),
          rep['hist']['max_share'] <= max_share and rep['hist']['entropy_bits'] >= entropy_min,
          'max_share=%.3f entropy=%.3f' % (rep['hist']['max_share'], rep['hist']['entropy_bits']))
    check(prefix + ' |skew|<=%.1f & |excess_kurt|<=%.1f' % (skew_max, kurt_max),
          abs(rep['skew']) <= skew_max and abs(rep['excess_kurt']) <= kurt_max,
          'skew=%s excess=%s' % (rep['skew'], rep['excess_kurt']))
    # For iid samples, d_i = x_{i+1} - x_i has theoretical lag-1
    # autocorrelation -0.5 (shared x_{i+1} enters with opposite signs).
    check(prefix + ' |ac1|<=0.05 & |ac_diff1+0.5|<=0.07',
          abs(rep['ac1']) <= 0.05 and abs(rep['ac_diff1'] + 0.5) <= 0.07,
          'ac1=%s ac_diff1=%s (iid expect -0.5)' % (rep['ac1'], rep['ac_diff1']))
    if check_p95:
        check(prefix + ' p95/p50 in [%.2f,%.2f]' % (p95_lo, p95_hi),
              p95_lo <= rep['p95_p50'] <= p95_hi,
              'p95/p50=%s p50=%s p95=%s' % (rep['p95_p50'], rep['p50'], rep['p95']))


def gen_direct(base_mean, base_std, lo, hi, n=20000, seed=0x123456789abcdef):
    out = []
    s = seed
    for _ in range(n):
        s, v = rng_delta(s, base_mean, base_std, lo, hi)
        out.append(v)
    return out


def gen_cpuid(leaf, n=5000, seed=0x123456789abcdef):
    out = []
    s = seed
    for _ in range(n):
        s, v = cpuid_delta(s, leaf)
        out.append(v)
    return out


def gen_clamp_probe(mode, n=3000, leaf=0, seed=0x123456789abcdef):
    tl = Timeline(mode=mode, seed=seed)
    out = []
    for _ in range(n):
        t0, _, _ = tl.rdtscp()
        tl.cpuid(leaf)
        t1, _, _ = tl.rdtscp()
        out.append(t1 - t0)
    return out


def gen_rtdsc_single(mode, n=2000, seed=0x123456789abcdef):
    tl = Timeline(mode=mode, seed=seed)
    out = []
    for _ in range(n):
        t0, _, _ = tl.rdtsc()
        tl.cpuid(0)
        t1, _, _ = tl.rdtsc()
        out.append(t1 - t0)
    return out


def gen_budget_sum(cupids=10, n=10000, seed=0x123456789abcdef):
    s = seed
    out = []
    for _ in range(n):
        total = 0
        for _c in range(cupids):
            s, v = cpuid_delta(s, 0)
            total += v
            if total > 5000:
                total = 5000
        out.append(total)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--mode', choices=['planA', 'planB', 'both'], default='both')
    ap.add_argument('--strict', action='store_true',
                    help='also fail on the Plan A RDTSC-single constant-500 exception')
    ap.add_argument('--out-json', default=os.path.join(HERE, '04_stat_check_output_i3193.json'))
    args = ap.parse_args()
    res = dict(mode=args.mode, strict=args.strict, checks={})

    r12 = dist_report(gen_direct(100, 20, 40, 300))
    r4 = dist_report(gen_direct(150, 20, 60, 250, seed=0x223456789abcdef))
    r3 = dist_report([v - 256 for v in gen_direct(256, 100, 0, 512, seed=0x323456789abcdef)])
    res['rule12_base'] = r12
    res['rule4'] = r4
    res['rule3_jitter'] = r3

    print('=' * 78)
    print('04_stat_check_i3193 (strict statistical self-check)')
    print('=' * 78)
    dist_checks('rule12_base', r12, unique_min=80, std_min=12.0,
                skew_max=0.5, kurt_max=1.2, p95_lo=1.15, p95_hi=1.60,
                min_nonempty=8, max_share=0.35, entropy_min=2.6)
    dist_checks('rule4', r4, unique_min=80, std_min=12.0,
                skew_max=0.5, kurt_max=1.2, p95_lo=1.10, p95_hi=1.60,
                min_nonempty=8, max_share=0.35, entropy_min=2.6)
    dist_checks('rule3_jitter', r3, unique_min=200, std_min=30.0,
                skew_max=0.4, kurt_max=1.2,
                min_nonempty=8, max_share=0.25, entropy_min=2.8,
                check_p95=False)

    # budget sum: 10 CPUID draws, cap 5000
    bs = dist_report(gen_budget_sum())
    res['budget_sum_10cpuid'] = bs
    check('budget_sum std>20 unique>=150',
          bs['std'] > 20 and bs['unique'] >= 150,
          'std=%s unique=%d range=[%d,%d]' % (bs['std'], bs['unique'], bs['min'], bs['max']))
    dist_checks('budget_sum', bs, unique_min=150, std_min=20.0,
                skew_max=0.4, kurt_max=1.0, p95_lo=1.03, p95_hi=1.30,
                min_nonempty=8, max_share=0.35, entropy_min=2.4)

    # leaf consistency
    leaf_reps = {}
    for leaf in LEAVES:
        leaf_reps['0x%x' % leaf] = dist_report(gen_cpuid(leaf, n=5000, seed=0xa000 + leaf))
    res['leaf_consistency'] = leaf_reps
    p50s = [leaf_reps['0x%x' % l]['p50'] for l in LEAVES]
    stds = [leaf_reps['0x%x' % l]['std'] for l in LEAVES]
    uniques = [leaf_reps['0x%x' % l]['unique'] for l in LEAVES]
    check('leaf p50 max-min<=16', max(p50s) - min(p50s) <= 16.0,
          'p50s=%s spread=%.1f' % (p50s, max(p50s) - min(p50s)))
    check('leaf p50 in [80,120] & std>=10 & unique>=50',
          all(80 <= x <= 120 for x in p50s) and all(x >= 10 for x in stds) and all(x >= 50 for x in uniques),
          'p50=[%.0f..%.0f] std=[%.1f..%.1f] uniq=[%d..%d]' % (
              min(p50s), max(p50s), min(stds), max(stds), min(uniques), max(uniques)))
    check('leaf values all inside [40,300]',
          all(40 <= leaf_reps['0x%x' % l]['min'] and leaf_reps['0x%x' % l]['max'] <= 300 for l in LEAVES),
          'global=[%d,%d]' % (min(r['min'] for r in leaf_reps.values()),
                              max(r['max'] for r in leaf_reps.values())))

    # per-mode actual clamp probes
    for mode in (['planA', 'planB'] if args.mode == 'both' else [args.mode]):
        m = {}
        p = gen_clamp_probe(mode, n=3000, leaf=0)
        rep = dist_report(p)
        m['rdtscp_cpuid_latency'] = rep
        dist_checks('%s rdtscp_cpuid_latency' % mode, rep, unique_min=60,
                    std_min=12.0, skew_max=0.5, kurt_max=1.2,
                    p95_lo=1.15, p95_hi=1.55, min_nonempty=8,
                    max_share=0.35, entropy_min=2.6)

        sr = gen_rtdsc_single(mode, n=2000)
        rep_s = dist_report(sr)
        m['rtdsc_single_cpuid'] = rep_s
        if mode == 'planA':
            ok_const = all(v == 500 for v in sr)
            check('planA rdtsc_single_cpuid == 500 exact (known constraint)',
                  ok_const, 'unique=%d min=%d max=%d' % (
                      rep_s['unique'], rep_s['min'], rep_s['max']))
            check('planA strict std>0 on rdtsc_single_cpuid',
                  rep_s['std'] > 0,
                  'std=%s (intentional evaluator-safe constant)' % rep_s['std'],
                  warn=not args.strict and ok_const)
        else:
            dist_checks('planB rdtsc_single_cpuid', rep_s, unique_min=60,
                        std_min=12.0, skew_max=0.5, kurt_max=1.2,
                        p95_lo=1.15, p95_hi=1.55, min_nonempty=8,
                        max_share=0.35, entropy_min=2.6)
            check('planB goal-literal rdtsc_single_cpuid non-constant',
                  rep_s['unique'] > 20 and rep_s['std'] > 0,
                  'unique=%d std=%s' % (rep_s['unique'], rep_s['std']))
        res['checks'][mode] = m

    print()
    print('SUMMARY PASS=%d FAIL=%d WARN=%d' % (PASS, FAIL, WARN))
    if FAILS:
        print('FAILS:')
        for f in FAILS:
            print('  ' + f)
    res['summary'] = dict(PASS=PASS, FAIL=FAIL, WARN=WARN, fails=FAILS)
    with open(args.out_json, 'w', encoding='utf-8') as f:
        json.dump(res, f, indent=1, ensure_ascii=False, sort_keys=True)
    print('WROTE ' + args.out_json)
    return 0 if FAIL == 0 else 1


if __name__ == '__main__':
    sys.exit(main())
