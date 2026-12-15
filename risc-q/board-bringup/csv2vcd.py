#!/usr/bin/env python3
"""Turn the loopback captures into one VCD (real-valued signals) for GTKWave.

    csv2vcd.py out.vcd  new_phrst.csv ctl_nophrst.csv  --qick qick_phrst.csv --mean compare_phrst_aligned_iq.csv

Per RISC-Q capture CSV: adc_run0..N-1 (raw ADC counts, 2 GS/s, from the readout-window start).
--qick: QICK's decimated I, Q, |IQ| (t_us,I,Q CSV).  --mean: plot_compare.py's coherent RISC-Q I, Q, |IQ|
(already shifted onto QICK's grid).  All times are from each trace's own window start; 1 ps timescale.
"""
import argparse, os
import numpy as np

ap = argparse.ArgumentParser()
ap.add_argument("out"); ap.add_argument("riscq", nargs="*")
ap.add_argument("--qick"); ap.add_argument("--mean")
a = ap.parse_args()

sigs = []          # (scope, name, times_ps int array, values array)
def add(scope, name, t_ps, v): sigs.append((scope, name, np.asarray(t_ps, np.int64), np.asarray(v, float)))

for p in a.riscq:
    rows = np.array([l.strip().split(",") for l in open(p) if not l.startswith(("#", "sample"))], float)
    t_ps = np.rint(rows[:, 1] * 1e3).astype(np.int64)              # t_ns -> ps
    for r in range(3, rows.shape[1]):
        add("riscq_" + os.path.splitext(os.path.basename(p))[0], f"adc_run{r-3}", t_ps, rows[:, r])
def iq(scope, p):
    d = np.loadtxt(p, delimiter=",", skiprows=1); t = np.rint((d[:, 0] - d[0, 0]) * 1e6).astype(np.int64)
    add(scope, "I", t, d[:, 1]); add(scope, "Q", t, d[:, 2]); add(scope, "mag", t, np.hypot(d[:, 1], d[:, 2]))
if a.qick: iq("qick_tprocv2", a.qick)
if a.mean: iq("riscq_coherent_mean_aligned", a.mean)

ids = {}
def ident(i):
    s = ""; i += 1
    while i: i, r = divmod(i - 1, 94); s = chr(33 + r) + s
    return s
with open(a.out, "w") as f:
    f.write("$timescale 1ps $end\n")
    scopes = {}
    for k, (sc, nm, _, _) in enumerate(sigs): scopes.setdefault(sc, []).append((nm, ident(k), k))
    for sc, items in scopes.items():
        f.write(f"$scope module {sc} $end\n")
        for nm, i, _ in items: f.write(f"$var real 64 {i} {nm} $end\n")
        f.write("$upscope $end\n")
    f.write("$enddefinitions $end\n")
    ev = [(int(t), k, v) for k, (_, _, ts, vs) in enumerate(sigs) for t, v in zip(ts, vs)]
    ev.sort(key=lambda e: (e[0], e[1]))
    cur = None
    for t, k, v in ev:
        if t != cur: f.write(f"#{t}\n"); cur = t
        f.write(f"r{v:.6g} {ident(k)}\n")
print(f"wrote {a.out}: {len(sigs)} signals, {len(ev)} value changes")
