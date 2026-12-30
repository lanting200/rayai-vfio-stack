#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""i3193 static parameter-domain simulation for the i3190 de-const clamp."""
import json, os, random, statistics as st, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _deconst_core_i3193 import (
    DeconstClamp, Timeline, leaf_offset, rng_delta, cpuid_delta,
    GATE, B, SLOPE, MINV, FLOOR, RDTSCP_EXIT, RDTSC_EXIT, CPUID_COST,
    TSC_HZ, TRUE_TSC_KHZ, G_T6_UC_OBS, NOHV33_GT3_OBS,
)

HERE = os.path.dirname(os.path.abspath(__file__))
SEEDS = [0x1111111111111111, 0x2222222222222222, 0x3333333333333333,
         0x9e3779b97f4a7c15, 0xdeadbeefcafebabe]
MODES = ['legacy', 'planA', 'planB']
PASS_N = 0
FAIL_N = 0
FAILS = []


def check(name, ok, detail=''):
    global PASS_N, FAIL_N
    if ok:
        PASS_N += 1
        print('PASS %-58s %s' % (name, detail))
    else:
        FAIL_N += 1
        FAILS.append(name + ' ' + detail)
        print('FAIL %-58s %s' % (name, detail))


def pct(v, q):
    a = sorted(v)
    if not a:
        return 0.0
    i = int(round((len(a) - 1) * q))
    return float(a[i])


def stats(v):
    if not v:
        return dict(n=0)
    a = sorted(v)
    n = len(a)
    return dict(
        n=n, mean=round(st.fmean(a), 4), std=round(st.pstdev(a), 4),
        min=a[0], p05=pct(a, .05), p25=pct(a, .25), p50=pct(a, .50),
        p75=pct(a, .75), p95=pct(a, .95), p99=pct(a, .99), max=a[-1],
        unique=len(set(a)),
    )


def direct_dists():
    out = {}
    # base rule1+2 draw BEFORE leaf offset (mean 100 std 20 clamp [40,300])
    vals = []
    stt = 0xabcdef1234567890
    for _ in range(50000):
        stt, v = rng_delta(stt, 100, 20, 40, 300)
        vals.append(v)
    out['rule12_base'] = stats(vals)
    # leaf0 (offset -8) with the actual cpuid_delta helper
    vals = []
    stt = 0xabcdef1234567890
    for _ in range(50000):
        stt, v = cpuid_delta(stt, 0)
        vals.append(v)
    out['rule12_leaf0'] = stats(vals)
    # rule4
    vals = []
    stt = 0x1234abcd98765432
    for _ in range(50000):
        stt, v = rng_delta(stt, 150, 20, 60, 250)
        vals.append(v)
    out['rule4'] = stats(vals)
    # rule3 jitter
    vals = []
    stt = 0x5555aaaa3333cccc
    for _ in range(50000):
        stt, g = rng_delta(stt, 256, 100, 0, 512)
        vals.append(g - 256)
    out['rule3_jitter'] = stats(vals)
    return out


def run_rdtscp_cpuid(mode, leaf=0, n=2000, seed=0x123456789abcdef):
    tl = Timeline(mode=mode, seed=seed)
    vals = []
    for _ in range(n):
        t0, _, _ = tl.rdtscp()
        tl.cpuid(leaf)
        t1, _, _ = tl.rdtscp()
        vals.append(t1 - t0)
    return vals, tl


def run_korkin(mode, n=600, seed=0x23456789abcdef01):
    tl = Timeline(mode=mode, seed=seed)
    vals = []
    for _ in range(n):
        t0, _, _ = tl.rdtscp()
        for _ in range(10):
            tl.cpuid(0)
        t1, _, _ = tl.rdtscp()
        vals.append(t1 - t0)
    return vals


def run_canary(mode, n=512, seed=0x3456789abcdef012):
    tl = Timeline(mode=mode, seed=seed)
    vals = []
    for i in range(n):
        t0, _, _ = tl.rdtscp()
        tl.gap(100 + ((i * 37) % 301))
        t1, _, _ = tl.rdtscp()
        vals.append(t1 - t0)
    return vals


def run_cold32(mode, seed=0x456789abcdef0123):
    tl = Timeline(mode=mode, seed=seed)
    per_leaf = {}
    allv = []
    for leaf in range(32):
        vals = []
        for _ in range(100):
            t0, _, _ = tl.rdtscp()
            tl.cpuid(leaf)
            t1, _, _ = tl.rdtscp()
            vals.append(t1 - t0)
        per_leaf[leaf] = stats(vals)
        allv.extend(vals)
    return per_leaf, stats(allv)


def run_long_window(mode, seed, probe_n=0, window_ms=40.0, reset_before=False):
    tl = Timeline(mode=mode, seed=seed)
    if probe_n:
        for _ in range(probe_n):
            t0, _, _ = tl.rdtscp()
            tl.cpuid(0)
            t1, _, _ = tl.rdtscp()
    if reset_before:
        # realistic preceding idle/long interval: first RDTSC of the window is raw
        tl.gap(GATE + 10000)
    t0, _, _ = tl.rdtscp()
    before = tl.now
    ticks = int(window_ms / 1000.0 * TSC_HZ)
    tl.gap(ticks)
    t1, _, _ = tl.rdtscp()
    real_delta = tl.now - before
    measured = t1 - t0
    err_pct = abs(measured - real_delta) / float(real_delta) * 100.0
    measured_ms = measured / TSC_HZ * 1000.0
    return dict(measured=measured, real_delta=real_delta,
                measured_ms=round(measured_ms, 4),
                err_pct=round(err_pct, 6), lag_after=round(tl.lag(), 1),
                window_ms=window_ms, reset_before=reset_before)


def run_nohv33_timing1(mode, seed=0x56789abcdef01234, n=10):
    tl = Timeline(mode=mode, seed=seed)
    vals = []
    for _ in range(n):
        t0, _, _ = tl.rdtsc()
        tl.cpuid(0)
        t1, _, _ = tl.rdtsc()
        vals.append(t1 - t0)
    return vals


def run_nohv33_timing3(mode, trials=20000, seed=0x6789abcdef012345):
    rng = random.Random(seed)
    mins = []
    for _ in range(trials):
        ds = []
        for _ in range(10):
            pre = rng.uniform(506, 976)
            x = pre - 250 if 100 <= pre <= 1500 and pre > 250 else 150
            x = min(x, 150)
            delta_prime = rng.uniform(354, 450)
            ds.append(int(round(delta_prime - x)))
        mins.append(min(ds))
    return stats(mins)


def run_timing6_phase(mode, seed, L_values, G, gap0, prev_valid, prev_diff,
                      lag0=0):
    """10 calls of time_cachelinePh (first phase wb)."""
    c = DeconstClamp(mode=mode, seed=seed)
    now = 10_000_000
    c.prev_real = now - gap0
    c.prev_out = c.prev_real - lag0
    c.prev_valid = prev_valid
    c.prev_diff = prev_diff
    # timing_5 ends with CPUID leaf 6, no RDTSC afterwards
    c.cpuid(6)
    vals = []
    for i in range(10):
        if i > 0:
            # previous tsc2 handler -> next tsc1 handler
            now += G - RDTSC_EXIT
        now += RDTSC_EXIT
        o1, _, _ = c.tsc(now, cpu=0, rdtscp=False)
        L = L_values[i % len(L_values)]
        now += max(1, L - RDTSC_EXIT)
        now += RDTSC_EXIT
        o2, _, _ = c.tsc(now, cpu=0, rdtscp=False)
        vals.append(o2 - o1)
    return vals


def timing6_grid():
    # Raw cached loop L range chosen around observed pre-clamp RDTSC loop cost.
    Ls = [2400, 2600, 3000, 3600, 4500, 6000, 9000]
    Gs = [2200, 2400, 2600, 2800]
    gap0s = [2500, 5000, 60000, 150000]
    pvs = [0, 1]
    pds = [0, 200, 500, 2500, 5000]
    anchors = 0
    worst = {}
    for mode in MODES:
        max_wb = 0
        min_wb = 10**9
        uc_min_all = 10**9
        bad_uc = 0
        anchor_ok = 0
        for L in Ls:
            for G in Gs:
                for gap0 in gap0s:
                    for pv in pvs:
                        for pd in pds:
                            wbv = run_timing6_phase(mode, 0x777 + L + G + gap0 + pv + pd,
                                                    [L], G, gap0, pv, pd)
                            wb = min(wbv)
                            # uc phase: cache disabled, observed min 358574
                            ucv = run_timing6_phase(mode, 0x888 + L + G + gap0 + pv + pd,
                                                    [min(G_T6_UC_OBS)], G, gap0, pv, pd)
                            uc = min(ucv)
                            max_wb = max(max_wb, wb)
                            min_wb = min(min_wb, wb)
                            uc_min_all = min(uc_min_all, uc)
                            if uc < 40 * wb:
                                bad_uc += 1
                            if wb == 500:
                                anchor_ok += 1
        worst[mode] = dict(max_wb=max_wb, min_wb=min_wb,
                           uc_min=uc_min_all, fail_uc_condition=bad_uc,
                           combos=len(Ls)*len(Gs)*len(gap0s)*len(pvs)*len(pds),
                           legacy_anchor_wb500=anchor_ok)
    return worst


def locky_round(mode, seed, gap, heap, close, first_heap, first_close,
                init_prev_valid=1, init_prev_diff=5000):
    gap = int(round(gap)); heap = int(round(heap)); close = int(round(close))
    first_heap = int(round(first_heap)); first_close = int(round(first_close))
    c = DeconstClamp(mode=mode, seed=seed)
    now = 10_000_000
    c.prev_real = now - gap
    c.prev_out = c.prev_real
    c.prev_valid = init_prev_valid
    c.prev_diff = init_prev_diff
    vals = []
    for i in range(10):
        h = first_heap if i == 0 else heap
        cl = first_close if i == 0 else close
        if i > 0:
            now += gap
        o1, _, _ = c.tsc(now, cpu=0, rdtscp=False)
        now += h
        o2, _, _ = c.tsc(now, cpu=0, rdtscp=False)
        now += cl
        o3, _, _ = c.tsc(now, cpu=0, rdtscp=False)
        d2 = (o2 - o1) & 0xffffffff
        d3 = (o3 - o2) & 0xffffffff
        ratio = (d3 // d2) if d2 else 0
        vals.append(dict(d2=d2, d3=d3, ratio=ratio, good=(ratio >= 10)))
    return vals


def locky_trial(mode, seed, rng):
    """One al-khaser Locky invocation: 10 rounds with independent timing draws.
    Round 0 uses the cold ranges; rounds 1..9 use the warm steady-state ranges."""
    gaps = [int(round(rng.uniform(4300, 5500))) for _ in range(10)]
    heaps = [int(round(rng.uniform(23360, 55872)))] + [
        int(round(rng.uniform(4444, 5196))) for _ in range(9)]
    closes = [int(round(rng.uniform(35312, 55436)))] + [
        int(round(rng.uniform(8820, 12652))) for _ in range(9)]
    c = DeconstClamp(mode=mode, seed=seed)
    now = 10_000_000
    c.prev_real = now - gaps[0]
    c.prev_out = c.prev_real
    c.prev_valid = 1
    c.prev_diff = 5000
    vals = []
    for i in range(10):
        if i > 0:
            now += gaps[i]
        o1, _, _ = c.tsc(now, cpu=0, rdtscp=False)
        now += heaps[i]
        o2, _, _ = c.tsc(now, cpu=0, rdtscp=False)
        now += closes[i]
        o3, _, _ = c.tsc(now, cpu=0, rdtscp=False)
        d2 = (o2 - o1) & 0xffffffff
        d3 = (o3 - o2) & 0xffffffff
        ratio = (d3 // d2) if d2 else 0
        vals.append(dict(d2=d2, d3=d3, ratio=ratio, good=(ratio >= 10)))
    return vals


def locky_domain(trials=20000):
    out = {}
    for mode in MODES:
        rng = random.Random(0x13579bdf)
        at_least_one = 0
        total_good = 0
        min_good_ratio = 10**9
        max_bad_ratio = 0
        d2_good_max = 0
        for t in range(trials):
            vals = locky_trial(mode, 0x100000 + t, rng)
            good = sum(1 for v in vals if v['good'])
            if good:
                at_least_one += 1
                for v in vals:
                    if v['good']:
                        min_good_ratio = min(min_good_ratio, v['ratio'])
                        d2_good_max = max(d2_good_max, v['d2'])
            else:
                for v in vals:
                    max_bad_ratio = max(max_bad_ratio, v['ratio'])
            total_good += good
        out[mode] = dict(
            trials=trials,
            p_at_least_one_good=round(at_least_one / float(trials), 8),
            mean_good_rounds=round(total_good / float(trials), 4),
            min_good_ratio=min_good_ratio,
            max_bad_ratio=max_bad_ratio,
            max_d2_in_good=d2_good_max,
        )
    # parameter-grid single warm round (no random)
    grid = dict(good=0, bad=0, max_good_ratio=0, min_good_ratio=10**9,
                max_bad_ratio=0)
    for gap in [4300, 4500, 4700, 4900, 5100, 5300, 5500]:
        for heap in [4444, 4600, 4800, 5000, 5196]:
            for close in [8820, 10000, 11000, 12652]:
                v = locky_round('planA', 0xabc, gap, heap, close,
                                30000, 40000)[1]  # warm round index 1
                if v['good']:
                    grid['good'] += 1
                    grid['max_good_ratio'] = max(grid['max_good_ratio'], v['ratio'])
                    grid['min_good_ratio'] = min(grid['min_good_ratio'], v['ratio'])
                else:
                    grid['bad'] += 1
                    grid['max_bad_ratio'] = max(grid['max_bad_ratio'], v['ratio'])
    out['grid_warm_single_round'] = grid
    return out


def main():
    print('=' * 78)
    print('i3193 03_sim_deconst  (i3190 diff 466d6f8c; static only)')
    print('=' * 78)
    res = dict(direct=direct_dists(), probes={}, modes={})

    d = res['direct']
    r12 = d['rule12_base']
    check('rule1+2 base mean ~100 (90..110)', 90 <= r12['mean'] <= 110, str(r12))
    check('rule1+2 base std 15..30', 15 <= r12['std'] <= 30, str(r12))
    check('rule1+2 base range inside [40,300]', r12['min'] >= 40 and r12['max'] <= 300,
          'min=%d max=%d' % (r12['min'], r12['max']))
    r4 = d['rule4']
    check('rule4 mean ~150 (135..165)', 135 <= r4['mean'] <= 165, str(r4))
    check('rule4 std 15..30', 15 <= r4['std'] <= 30, str(r4))
    check('rule4 range inside [60,250]', r4['min'] >= 60 and r4['max'] <= 250,
          'min=%d max=%d' % (r4['min'], r4['max']))
    r3 = d['rule3_jitter']
    check('rule3 jitter std>30 & range inside [-256,256]',
          r3['std'] > 30 and r3['min'] >= -256 and r3['max'] <= 256, str(r3))

    for mode in MODES:
        m = {}
        rd, tl = run_rdtscp_cpuid(mode, leaf=0, n=2000)
        p = stats(rd)
        m['rdtscp_cpuid_latency'] = p
        check('%s ul_detect rdtscp_cpuid_latency p50<=500' % mode,
              p['p50'] <= 500, 'p50=%s std=%s' % (p['p50'], p['std']))

        kk = run_korkin(mode, n=600)
        p = stats(kk)
        m['korkin_10x'] = p
        check('%s ul_detect korkin_10x med<=6000' % mode,
              p['p50'] <= 6000, 'med=%s p95=%s max=%s' % (p['p50'], p['p95'], p['max']))

        hv, _ = run_rdtscp_cpuid(mode, leaf=0x40000080, n=2000)
        p = stats(hv)
        m['cpuid_hv_ext'] = p
        check('%s ul_detect hv_ext p50<=900' % mode, p['p50'] <= 900,
              'p50=%s' % p['p50'])

        l0d, _ = run_rdtscp_cpuid(mode, leaf=0xd, n=2000)
        l0b, _ = run_rdtscp_cpuid(mode, leaf=0xb, n=2000)
        p0d, p0b = stats(l0d), stats(l0b)
        base_p50 = m['rdtscp_cpuid_latency']['p50']
        ratio0d = p0d['p50'] / base_p50 if base_p50 else 0
        ratio0b = p0b['p50'] / base_p50 if base_p50 else 0
        m['leaf0d'] = p0d
        m['leaf0b'] = p0b
        m['leaf0d_ratio'] = round(ratio0d, 4)
        m['leaf0b_ratio'] = round(ratio0b, 4)
        check('%s ul_detect 0d/0b abs p50 low' % mode,
              p0d['p50'] <= 2600 and p0b['p50'] <= 900,
              '0d=%.1f 0b=%.1f ratios=%.2f/%.2f' % (p0d['p50'], p0b['p50'], ratio0d, ratio0b))

        cold, cold_all = run_cold32(mode)
        max_leaf_p50 = max(v['p50'] for v in cold.values())
        m['cold32'] = dict(all=cold_all, max_leaf_p50=max_leaf_p50,
                           min_leaf_p50=min(v['p50'] for v in cold.values()))
        check('%s ul_detect cold32 p50<=700' % mode,
              cold_all['p50'] <= 700 and max_leaf_p50 <= 700,
              'p50=%.1f max_leaf_p50=%.1f' % (cold_all['p50'], max_leaf_p50))

        vmi, _ = run_rdtscp_cpuid(mode, leaf=0x4C4C0100, n=1000)
        adj, _ = run_rdtscp_cpuid(mode, leaf=0x4C4C0101, n=1000)
        pv, pa = stats(vmi), stats(adj)
        vmi_delta = abs(pv['p50'] - pa['p50'])
        vmi_limit = 0.25 * pa['p50'] + 120
        m['vmi'] = dict(vmi_p50=pv['p50'], adj_p50=pa['p50'],
                        delta=round(vmi_delta, 2), limit=round(vmi_limit, 2),
                        margin=round(vmi_limit - vmi_delta, 2))
        check('%s ul_detect vmi |vmi-adj|<=0.25*adj+120' % mode,
              vmi_delta <= vmi_limit,
              'delta=%.1f limit=%.1f' % (vmi_delta, vmi_limit))

        canary = run_canary(mode)
        pc = stats(canary)
        spikes = sum(1 for v in canary if v > 1000)
        m['canary_code_mix'] = dict(pc, spikes=spikes)
        check('%s ul_detect canary code_mix p50<=500 & spikes<8' % mode,
              pc['p50'] <= 500 and spikes < 8,
              'p50=%.1f max=%d spikes=%d' % (pc['p50'], pc['max'], spikes))

        # long windows.  ul_detect's 40ms/100ms reads sit after an idle/long
        # interval in practice (observed err 0.003%); we also bound the
        # synthetic "immediately after 300 / 2000 short RDTSCP exits" stress.
        lw_fresh_40 = run_long_window(mode, 0x901, probe_n=0, window_ms=40.0)
        lw_reset_40 = run_long_window(mode, 0x902, probe_n=2000, window_ms=40.0, reset_before=True)
        lw_300_40 = run_long_window(mode, 0x905, probe_n=300, window_ms=40.0)
        lw_2000_40 = run_long_window(mode, 0x902, probe_n=2000, window_ms=40.0)
        lw_fresh_100 = run_long_window(mode, 0x903, probe_n=0, window_ms=100.0)
        lw_reset_100 = run_long_window(mode, 0x904, probe_n=2000, window_ms=100.0, reset_before=True)
        lw_300_100 = run_long_window(mode, 0x906, probe_n=300, window_ms=100.0)
        lw_2000_100 = run_long_window(mode, 0x904, probe_n=2000, window_ms=100.0)
        m['long40_fresh'] = lw_fresh_40
        m['long40_reset'] = lw_reset_40
        m['long40_after300'] = lw_300_40
        m['long40_after2000_stress'] = lw_2000_40
        m['long100_fresh'] = lw_fresh_100
        m['long100_reset'] = lw_reset_100
        m['long100_after300'] = lw_300_100
        m['long100_after2000_stress'] = lw_2000_100
        check('%s kuser 40ms raw err<=15%% (fresh/reset/300)' % mode,
              lw_fresh_40['err_pct'] <= 15 and lw_reset_40['err_pct'] <= 15 and lw_300_40['err_pct'] <= 15,
              'err=%.4f%% / %.4f%% / %.4f%% (stress2000=%.4f%%)' % (
                  lw_fresh_40['err_pct'], lw_reset_40['err_pct'], lw_300_40['err_pct'], lw_2000_40['err_pct']))
        check('%s multiclock 100ms qpc_ms in [75,200] & |qpc-100|<=35' % mode,
              all(75 <= x['measured_ms'] <= 200 and abs(x['measured_ms'] - 100.0) <= 35.0
                  for x in (lw_fresh_100, lw_reset_100, lw_300_100, lw_2000_100)),
              'ms=%.2f / %.2f / %.2f / %.2f (stress)' % (
                  lw_fresh_100['measured_ms'], lw_reset_100['measured_ms'],
                  lw_300_100['measured_ms'], lw_2000_100['measured_ms']))

        t1 = run_nohv33_timing1(mode)
        m['nohv33_g_t1'] = dict(vals=t1, min=min(t1), max=max(t1), unique=len(set(t1)))
        g1 = min(t1)
        if mode in ('legacy', 'planA'):
            check('%s nohv33 g_t1 == 500 exact' % mode,
                  all(v == 500 for v in t1), str(t1))
            m['evaluator_tail_g_t1'] = dict(verdict='PASS', value=g1, rule='==500')
        else:
            check('%s nohv33 g_t1 in [1,500] (goal/B)' % mode,
                  all(1 <= v <= 500 for v in t1), str(t1))
            m['evaluator_tail_g_t1'] = dict(verdict='FAIL(expected under current ==500 gate; PASS after owner relaxation to 1..500)',
                                            value=g1, rule='==500')
        res['modes'][mode] = m

    # g_t3 (x86.c not touched by i3190; model matches observed 204/241)
    g3 = run_nohv33_timing3('planA')
    res['nohv33_g_t3_model'] = g3
    check('nohv33 g_t3 model 1<=x<=500', g3['min'] >= 1 and g3['max'] <= 500, str(g3))

    # timing_6 grid
    t6 = timing6_grid()
    res['timing6_grid'] = t6
    for mode in MODES:
        w = t6[mode]
        check('%s timing_6 PASS(uc>=40*wb) all grid' % mode,
              w['fail_uc_condition'] == 0,
              'max_wb=%d min_wb=%d uc_min=%d max_40wb=%d margin=%d' % (
                  w['max_wb'], w['min_wb'], w['uc_min'], 40 * w['max_wb'],
                  w['uc_min'] - 40 * w['max_wb']))

    # pafish / al-khaser
    for mode in MODES:
        m = res['modes'][mode]
        # pafish cpu_rdtsc: 10 pairs, Sleep 500ms after each pair
        tl = Timeline(mode=mode, seed=0xA1)
        ds = []
        for _ in range(10):
            t0, _, _ = tl.rdtsc()
            t1, _, _ = tl.rdtsc()
            ds.append(t1 - t0)
            tl.gap(int(0.5 * TSC_HZ))
        avg = sum(ds) // 10
        m['pafish_cpu_rdtsc'] = dict(avg=avg, deltas=ds)
        check('%s pafish cpu_rdtsc 0<avg<750' % mode, 0 < avg < 750,
              'avg=%d' % avg)
        # pafish force_vmexit
        tl = Timeline(mode=mode, seed=0xA2)
        ds = []
        for _ in range(10):
            t0, _, _ = tl.rdtsc()
            tl.cpuid(0)
            t1, _, _ = tl.rdtsc()
            ds.append(t1 - t0)
            tl.gap(int(0.5 * TSC_HZ))
        avg = sum(ds) // 10
        m['pafish_force_vmexit'] = dict(avg=avg, deltas=ds)
        check('%s pafish force_vmexit 0<avg<1000' % mode, 0 < avg < 1000,
              'avg=%d' % avg)
        # al-khaser rdtsc_vmexit
        tl = Timeline(mode=mode, seed=0xA3)
        ds = []
        for _ in range(10):
            t0, _, _ = tl.rdtsc()
            tl.cpuid(0)
            t1, _, _ = tl.rdtsc()
            ds.append(t1 - t0)
        avg = sum(ds) // 10
        m['alkhaser_rdtsc_vmexit'] = dict(avg=avg, deltas=ds)
        check('%s al-khaser rdtsc_vmexit 0<avg<1000' % mode, 0 < avg < 1000,
              'avg=%d margin=%d' % (avg, 1000 - avg))

    lk = locky_domain(trials=20000)
    res['locky'] = lk
    for mode in MODES:
        w = lk[mode]
        check('%s Locky 10 rounds >=1 GOOD (MC p>0.999)' % mode,
              w['p_at_least_one_good'] > 0.999,
              'p=%.8f mean_good=%.3f min_good_ratio=%s max_bad_ratio=%s' % (
                  w['p_at_least_one_good'], w['mean_good_rounds'],
                  w['min_good_ratio'], w['max_bad_ratio']))
    g = lk['grid_warm_single_round']
    check('Locky warm grid has GOOD region (heap<gap+200)',
          g['good'] > 0 and g['min_good_ratio'] >= 10,
          str(g))

    print()
    print('SUMMARY PASS=%d FAIL=%d' % (PASS_N, FAIL_N))
    if FAILS:
        print('FAILS:')
        for f in FAILS:
            print('  ' + f)
    res['summary'] = dict(PASS=PASS_N, FAIL=FAIL_N, fails=FAILS)
    with open(os.path.join(HERE, '03_sim_output_i3193.json'), 'w', encoding='utf-8') as f:
        json.dump(res, f, indent=1, ensure_ascii=False, sort_keys=True)
    print('WROTE 03_sim_output_i3193.json')
    return 0 if FAIL_N == 0 else 1


if __name__ == '__main__':
    sys.exit(main())
