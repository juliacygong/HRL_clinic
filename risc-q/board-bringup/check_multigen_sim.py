#!/usr/bin/env python3
"""Check a QickMultiGenSim run of a program where gen i of --gens plays one flat-top: carrier 100 + 50 i MHz, starting
0.1 i us after the first gen, its Gaussian ramp from <env dir>/<prog>_gen<k>.env (a different width per gen). For every
gen: the first valid sample is on time, the carrier is the right frequency, the flat top is at --flat of full scale,
and its envelope matches its own envelope file better than any other gen's (which is what a shared-FIFO or address
mix-up would break). Gens of the build not in --gens must stay idle (valid never set, every sample 0).

    check_multigen_sim.py <sim out dir> <env dir> --gens 0,1,3,...,16 [--prog MultiGen] [--flat 0.25] [--csv out.csv]
"""
import argparse
import sys
from pathlib import Path

import numpy as np

FS = 8000.0          # MS/s: 16 samples per 500 MHz gen cycle
FULL = 32766


def load(path):
    a = np.genfromtxt(path, delimiter=",", names=True)
    cyc = a["cycle"].astype(int) - int(a["cycle"].min())
    x = np.zeros((cyc.max() + 1) * 16)
    v = np.zeros_like(x, dtype=bool)
    for k in range(16):
        x[cyc * 16 + k] = a[f"s{k}"]
        v[cyc * 16 + k] = a["valid"] > 0
    return x, v


def envelope(x, f_mhz):
    per = FS / f_mhz
    n = int(round(per * max(1, round(64 / per))))
    t = np.arange(len(x)) / FS
    return 2 * np.abs(np.convolve(x * np.exp(-2j * np.pi * f_mhz * t), np.ones(n) / n, mode="same"))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dir")
    ap.add_argument("envdir")
    ap.add_argument("--gens", required=True)
    ap.add_argument("--prog", default="MultiGen")
    ap.add_argument("--flat", type=float, default=0.25, help="expected flat-top level, fraction of full scale")
    ap.add_argument("--csv")
    a = ap.parse_args()
    d, e = Path(a.dir), Path(a.envdir)
    gens = [int(g) for g in a.gens.split(",")]
    # each gen's expected rising ramp: the first half of its Gaussian table (I), normalised
    ramps = {}
    for g in gens:
        tab = np.fromfile(e / f"{a.prog}_gen{g}.env", dtype=np.int16).reshape(-1, 2)[:, 0].astype(float)
        r = np.abs(tab[:len(tab) // 2])
        ramps[g] = r / r.max()
    ok, rows, t_first = True, [], None
    for i, g in enumerate(gens):
        x, v = load(d / f"dac_out_ch{g}.csv")
        f = 100 + 50 * i
        if not v.any():
            print(f"ch{g}: never valid  FAIL"); ok = False; continue
        i0 = np.flatnonzero(v)[0]
        t0 = i0 / FS
        if t_first is None:
            t_first = t0
        dt = (t0 - t_first) * 1e3
        seg = x[v]
        spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), 1 << 18))
        f_meas = np.argmax(spec) * FS / (1 << 18)
        env = envelope(x, f) / FULL
        flat = np.median(env[v][len(env[v]) // 2 - 100: len(env[v]) // 2 + 100])
        # match the measured rising edge (normalised) against every gen's ramp
        n = len(ramps[g])
        meas = env[i0:i0 + n] / flat
        err = {h: np.sqrt(np.mean((meas[:len(r)] - r[:len(meas)]) ** 2)) for h, r in ramps.items()}
        best = min(err, key=err.get)
        checks = [abs(dt - 100 * i) < 3, abs(f_meas - f) < 2, abs(flat - a.flat) < 0.01, best == g]
        good = all(checks)
        ok &= good
        rows.append((g, f, f_meas, dt, 100 * i, flat, err[g], best, good))
        print(f"ch{g:>2}: start +{dt:6.1f} ns (expected {100 * i:5d})  carrier {f_meas:6.1f} MHz (expected {f})  "
              f"flat {flat:.3f}  envelope rms err vs own file {err[g]:.3f}, best match gen {best}  "
              f"{'OK' if good else 'FAIL ' + str(checks)}")
    idle = sorted(int(p.stem.removeprefix("dac_out_ch")) for p in d.glob("dac_out_ch*.csv"))
    for g in (g for g in idle if g not in gens):
        x, v = load(d / f"dac_out_ch{g}.csv")
        good = not v.any() and not x.any()
        ok &= good
        print(f"ch{g:>2}: idle, {'valid never set, all samples 0  OK' if good else 'NOT idle  FAIL'}")
    if a.csv:
        with open(a.csv, "w") as fh:
            fh.write("gen_ch,freq_mhz,freq_meas_mhz,start_ns,start_expected_ns,flat_fs,env_rms_err,best_match,ok\n")
            for r in rows:
                fh.write(",".join(f"{x:.4g}" if isinstance(x, float) else str(x) for x in r) + "\n")
    print("PASS" if ok else "FAIL")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
