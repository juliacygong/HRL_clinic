#!/usr/bin/env python3
"""Plot a QickMultiGenSim run (dac_out_ch<k>.csv per gen channel, every genClk cycle): each played gen's DAC samples
and envelope over the whole run, a zoom on each pulse's first 50 ns, and the gens the program did not play as flat
lines (their DAC samples over the same window).

    plot_multigen_sim.py <sim out dir> --gens 0,1,3,9,16 [--freqs 100,150,200,250,300] [--out multigen_sim] [--show]
"""
import argparse
import sys
from pathlib import Path

import numpy as np
import matplotlib
if "--show" not in sys.argv:
    matplotlib.use("Agg")
import matplotlib.pyplot as plt

FS = 8000.0          # MS/s: 16 samples per 500 MHz gen cycle
FULL = 32766


def load(path):
    a = np.genfromtxt(path, delimiter=",", names=True)
    if a.size < 2:
        return None
    cyc = a["cycle"].astype(int) - int(a["cycle"].min())
    x = np.zeros((cyc.max() + 1) * 16)
    for k in range(16):
        x[cyc * 16 + k] = a[f"s{k}"]
    return x


def envelope(x, f_mhz):
    """|baseband|: mix down, then average over a whole number of carrier periods (>= 8 ns), which also cancels the
    2f mixing image"""
    per = FS / f_mhz
    n = int(round(per * max(1, round(64 / per))))
    t = np.arange(len(x)) / FS
    return 2 * np.abs(np.convolve(x * np.exp(-2j * np.pi * f_mhz * t), np.ones(n) / n, mode="same"))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dir")
    ap.add_argument("--gens", default="0,1,3,9,16")
    ap.add_argument("--freqs", help="carrier per played gen, MHz (default 100 + 50 i)")
    ap.add_argument("--out", default="multigen_sim")
    ap.add_argument("--show", action="store_true")
    a = ap.parse_args()
    d = Path(a.dir)
    gens = [int(g) for g in a.gens.split(",")]
    freqs = [float(f) for f in a.freqs.split(",")] if a.freqs else [100 + 50 * i for i in range(len(gens))]
    data = {g: load(d / f"dac_out_ch{g}.csv") for g in gens}
    idle = sorted(int(p.stem.removeprefix("dac_out_ch")) for p in d.glob("dac_out_ch*.csv"))
    idle = [g for g in idle if g not in gens]
    idata = {g: load(d / f"dac_out_ch{g}.csv") for g in idle}
    n = max(len(x) for x in list(data.values()) + list(idata.values()) if x is not None)
    t = np.arange(n) / FS
    on = np.flatnonzero(np.any([np.pad(np.abs(x), (0, n - len(x))) > 0 for x in data.values() if x is not None], axis=0))
    t_lo, t_hi = t[on[0]] - 0.05, t[on[-1]] + 0.05

    rows = len(gens) + bool(idle)
    h = 2.0 if len(gens) <= 6 else 1.05
    fig, ax = plt.subplots(rows, 2, figsize=(13, h * len(gens) + (1.6 if idle else 0) + 0.8),
                           gridspec_kw={"width_ratios": [2.2, 1], "height_ratios": [1] * len(gens) + ([1.6 / h] if idle else [])},
                           squeeze=False)
    for r in range(1, rows):
        ax[r, 0].sharex(ax[0, 0])
    for r, (g, f) in enumerate(zip(gens, freqs)):
        x = data[g]
        if x is None:
            ax[r, 0].text(0.5, 0.5, "no samples", transform=ax[r, 0].transAxes, ha="center")
            continue
        x = np.pad(x, (0, n - len(x)))
        e = envelope(x, f)
        ax[r, 0].plot(t, x / FULL, lw=0.3, color="C0")
        ax[r, 0].plot(t, e / FULL, lw=1.2, color="C3", label="envelope")
        ax[r, 0].set_ylabel(f"gen ch {g}\n{f:g} MHz", fontsize=8 if len(gens) > 6 else 10)
        ax[r, 0].set_ylim(-0.4, 0.4)
        ax[r, 0].grid(alpha=0.3)
        # zoom: 50 ns from just before the pulse starts
        i0 = np.flatnonzero(np.abs(x) > 0)[0]
        z = slice(max(0, i0 - 40), i0 + 360)
        ax[r, 1].plot(t[z] * 1e3, x[z] / FULL, ".-", ms=2, lw=0.6, color="C0")
        ax[r, 1].plot(t[z] * 1e3, e[z] / FULL, lw=1.2, color="C3")
        ax[r, 1].set_ylim(-0.4, 0.4)
        ax[r, 1].grid(alpha=0.3)
    ax[0, 0].set_xlim(t_lo, t_hi)
    ax[0, 0].set_title("DAC samples (fraction of full scale) and demodulated envelope")
    ax[0, 1].set_title("zoom: first 50 ns of each pulse (8 GS/s samples)")
    ax[0, 0].legend(loc="upper right", fontsize=8)
    if idle:
        # the gens the program did not play: their DAC samples, one flat line per gen (offset for readability)
        ai = ax[-1, 0]
        for k, g in enumerate(idle):
            x = idata[g]
            x = np.zeros(n) if x is None else np.pad(x, (0, n - len(x)))
            ai.plot(t, x / FULL - 0.1 * k, lw=1.0)
        ai.set_yticks([-0.1 * k for k in range(len(idle))], [f"ch {g}" for g in idle], fontsize=7)
        ai.set_ylim(-0.1 * len(idle), 0.1)
        ai.set_ylabel("not played\n(DAC samples)", fontsize=8)
        ai.grid(alpha=0.3)
        peak = max(np.abs(x).max() if x is not None else 0 for x in idata.values())
        ax[-1, 1].axis("off")
        ax[-1, 1].text(0.02, 0.5, f"{len(idle)} gens not played by the program:\nchannels {', '.join(map(str, idle))}\n"
                       f"largest DAC sample over the run: {peak:.0f}", fontsize=9, va="center")
    ax[-1, 0].set_xlabel("time since core release (µs)")
    ax[len(gens) - 1, 1].set_xlabel("time since core release (ns)")
    fig.suptitle(f"QickMultiGenSim: one program, {len(gens)} of {len(gens) + len(idle)} gens ({d.name})")
    fig.tight_layout(rect=(0, 0, 1, 0.985))
    fig.savefig(f"{a.out}.png", dpi=130)
    print(f"wrote {a.out}.png")
    if a.show:
        plt.show()


if __name__ == "__main__":
    main()
