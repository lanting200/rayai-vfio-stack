#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
i3193 (non-applied, zero-window static simulation core).

Bit-faithful Python model of the i3190 candidate:
  tasks/11/i3190/02_cand_deconst_nohv_clamp_i3190.diff
  diff sha256 466d6f8c68336677dd13b0585eae224343f2954820c41ffc88292746d3f33967
  base vmx.c 630a0b639286b84829efbb7391035e90451f2e7288ff4231767c13110074db6b
  base vmx.h e6f0f01dd4d27f7af39420da3fdfbf166495dfaa4f3338d5289a8e81c648c90a

No kernel tree is read or written by this module.  It only models the branch
machine in nohv_clamp_tsc()/nohv_handle_cpuid().

Modes
  legacy : nohv_deconst=0               (constants 500 / 200 / diff-B)
  planA  : nohv_deconst=1, rdtsc_single=0 (i3190 evaluator-safe default)
  planB  : nohv_deconst=1, rdtsc_single=1 (goal-literal full variant)
"""
MASK64 = (1 << 64) - 1
GATE = 120000
CAP_BASE = 500
CAP_MAX = 5000
RULE4_LEGACY = 200
B, SLOPE, MINV, FLOOR = 3000, 200, 2300, 5000
RNG_STD_SCALE = 2365

# observed host facts (i2958 / i3164 / i2977 / i3046 logs)
TSC_HZ = 2.294566e9
TRUE_TSC_KHZ = 2294566
RDTSCP_EXIT = 2350          # observed pre-clamp no-CPUID RDTSCP pair ~2352
RDTSC_EXIT = 2100           # observed RDTSC exit cost order
CPUID_COST = 2428           # makes RDTSCP..CPUID..RDTSCP raw diff = 4778
G_T6_UC_OBS = (319854, 358574, 372581, 381561, 406470)  # i3067/i3119/i2977/i3046/i3078 tails
NOHV33_GT3_OBS = (204, 241)                     # i3119 / i3046 tails


def _u64(x):
    return x & MASK64


def leaf_offset(leaf):
    """nohv_leaf_offset(): exact 32-bit arithmetic from the i3190 diff."""
    h = (leaf ^ (leaf >> 16)) & 0xffffffff
    h = (h * 0x45d9f3b) & 0xffffffff
    h ^= h >> 16
    return int(h % 17) - 8


def rng_next(state):
    """nohv_rng_next(): splitmix64; returns (new_state, output)."""
    z = _u64(state + 0x9e3779b97f4a7c15)
    new_state = z
    z = _u64((z ^ (z >> 30)) * 0xbf58476d1ce4e5b9)
    z = _u64((z ^ (z >> 27)) * 0x94d049bb133111eb)
    return new_state, _u64(z ^ (z >> 31))


def rng_u4(state):
    """nohv_rng_u4(): sum of four 12-bit slices; returns (new_state, u4)."""
    state, r = rng_next(state)
    u4 = ((r & 0xfff) + ((r >> 16) & 0xfff) +
          ((r >> 32) & 0xfff) + ((r >> 48) & 0xfff))
    return state, u4


def rng_delta(state, mean, std, lo, hi):
    """nohv_rng_delta(): C truncation toward zero + clamp."""
    state, u4 = rng_u4(state)
    off = (u4 - 8190) * std
    # C signed integer division truncates toward zero
    if off >= 0:
        off //= RNG_STD_SCALE
    else:
        off = -((-off) // RNG_STD_SCALE)
    v = mean + off
    if v < lo:
        v = lo
    if v > hi:
        v = hi
    return state, int(v)


def cpuid_delta(state, leaf):
    """nohv_cpuid_delta(): one CPUID's rule1+2 draw + leaf offset."""
    state, d = rng_delta(state, 100, 20, 40, 300)
    d += leaf_offset(leaf)
    if d < 40:
        d = 40
    if d > 300:
        d = 300
    return state, int(d)


class DeconstClamp:
    """Exact branch model of nohv_clamp_tsc() after the i3190 diff."""

    def __init__(self, mode='planA', seed=0x123456789abcdef):
        if mode not in ('legacy', 'planA', 'planB'):
            raise ValueError(mode)
        self.mode = mode
        self.deconst = (mode in ('planA', 'planB'))
        self.deconst_rdtsc_single = (mode == 'planB')
        self.prev_real = 0
        self.prev_out = 0          # vcpu->arch.nohv_last_pmu_val
        self.cseen = 0             # vcpu->arch.nohv_cpuid_seen
        self.ccnt = 0              # vmx->nohv_cpuid_cnt
        self.clamp_cpu = 0
        self.prev_diff = 0
        self.prev_valid = 0
        self.rng_state = seed & MASK64
        self.cpuid_leaf = 0
        self.cpuid_budget = 0

    def cpuid(self, leaf=0):
        self.cseen = 1
        if self.ccnt < 0xffff:
            self.ccnt += 1
        if self.deconst:
            # nohv_rng_seed(): state is already non-zero in the model
            self.cpuid_leaf = leaf & 0xffffffff
            self.rng_state, d = cpuid_delta(self.rng_state, self.cpuid_leaf)
            self.cpuid_budget += d
            if self.cpuid_budget > CAP_MAX:
                self.cpuid_budget = CAP_MAX

    def tsc(self, real, cpu=0, rdtscp=False):
        prev_real = self.prev_real
        diff = _u64(real - prev_real)
        cseen = self.cseen
        ccnt = self.ccnt
        budget = self.cpuid_budget
        self.cseen = 0
        self.ccnt = 0
        self.cpuid_budget = 0
        skip = False
        if rdtscp:
            if ccnt >= 16:
                skip = True
            if prev_real and cpu != self.clamp_cpu:
                skip = True
        self.clamp_cpu = cpu

        if prev_real and real > prev_real and diff < GATE and not skip:
            if cseen or not self.prev_valid:
                # nohv (i3190) rule1+2 de-const branch
                rdt_single = (not rdtscp) and cseen and (ccnt == 1)
                if self.deconst and not (rdt_single and not self.deconst_rdtsc_single):
                    if cseen and ccnt and budget:
                        cap = budget
                    else:
                        leaf = self.cpuid_leaf if cseen else 0
                        self.rng_state, cap = cpuid_delta(self.rng_state, leaf)
                else:
                    cap = CAP_BASE * (ccnt if (cseen and ccnt) else 1)
                if cap > CAP_MAX:
                    cap = CAP_MAX
                step = diff if diff <= cap else cap
            elif (not rdtscp) and diff >= self.prev_diff + SLOPE and diff >= MINV:
                # rule 3: RDTSC only
                step = diff - B if diff > B else 1
                if self.deconst:
                    self.rng_state, g = rng_delta(self.rng_state, 256, 100, 0, 512)
                    j = g - 256
                    if step + j > 0:
                        step = step + j
                if step < FLOOR:
                    step = FLOOR
                if step > diff:
                    step = diff
            else:
                # rule 4
                if self.deconst:
                    self.rng_state, step = rng_delta(self.rng_state, 150, 20, 60, 250)
                else:
                    step = RULE4_LEGACY
                if step > diff:
                    step = diff
            out = self.prev_out + step
            self.prev_diff = diff
            self.prev_valid = 1
        else:
            out = real
            self.prev_diff = 0
            self.prev_valid = 0
        self.prev_out = out
        self.prev_real = real
        return out, diff, step if self.prev_valid else 0


class Timeline:
    """Monotonic real TSC timeline around the clamp model."""

    def __init__(self, mode='planA', seed=0x123456789abcdef, cpu=0,
                 start_now=10_000_000):
        self.clamp = DeconstClamp(mode=mode, seed=seed)
        self.now = int(start_now)
        self.cpu = cpu

    def rdtscp(self, cost=RDTSCP_EXIT):
        self.now += int(cost)
        return self.clamp.tsc(self.now, cpu=self.cpu, rdtscp=True)

    def rdtsc(self, cost=RDTSC_EXIT):
        self.now += int(cost)
        return self.clamp.tsc(self.now, cpu=self.cpu, rdtscp=False)

    def cpuid(self, leaf=0, cost=CPUID_COST):
        self.now += int(cost)
        self.clamp.cpuid(leaf)

    def gap(self, ticks):
        self.now += int(ticks)

    def lag(self):
        return self.now - self.clamp.prev_out
