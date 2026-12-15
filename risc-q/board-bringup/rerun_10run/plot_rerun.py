"""Last week's plot (riscq_vs_tprocv2_mean.png, single-generator MultiPulseProgram, 500 MHz, phase reset, gain 0.1),
rerun on DAC 3_228 -> ADC 2_226 for both designs (QICK gen 3 = axis_signal_gen_v6, readout 1). Same processing as
last week's: RISC-Q runs downconverted with plot_compare.downconvert and averaged; QICK's acquire_decimated
average of 10 runs; both normalized to the const pulse. The time shift is measured (|IQ| cross-correlation)."""
import sys; from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import json
import numpy as np, matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
from plot_compare import read_riscq, read_qick, downconvert
R = Path(__file__).resolve().parents[1] / 'results' / 'rerun_10run'   # captures in, figures out
QF, NR, OUT = (sys.argv[1:4] + [None] * 3)[:3]
ROT = 'rot' in sys.argv[4:]   # rotate RISC-Q's IQ by one angle (measured on the const pulse) onto QICK's
QF, NR, OUT = QF or 'qick_v6.csv', int(NR or 10), OUT or 'riscq_vs_tprocv2_10run_rerun.png'
meta, t_ns, adc, runs = read_riscq(R / 'riscq_adc2.csv'); runs = runs[:NR]
q = read_qick(R / QF); nq = json.load(open(R / QF.replace('.csv', '_meta.json'))).get('rounds', 10 if QF == 'qick_v6.csv' else 1); tq = q[0] - q[0][0]; zq = q[1] + 1j * q[2]
fs = 1 / np.median(np.diff(q[0]))
zr = np.mean([downconvert(t_ns, x, 500.0, fs)[1] for x in runs], axis=0)   # phrst: runs share one carrier phase
tr0 = downconvert(t_ns, runs[0], 500.0, fs)[0]
# shift: align RISC-Q's |IQ| onto QICK's
g = np.arange(0, 2.0, 1e-4); a = np.interp(g, tq, np.abs(zq)); lags = np.arange(-0.6, 0.6, 1e-4)
b = lambda s: np.interp(g, tr0 + s, np.abs(zr), left=0, right=0)
sh = lags[np.argmax([np.dot(a, b(s)) for s in lags])]
tr = tr0 + sh
cq = (tq >= 1.28) & (tq <= 1.40); cr = (tr >= 1.28) & (tr <= 1.40)
zq /= np.abs(zq[cq]).mean(); zr /= np.abs(zr[cr]).mean()
rot = np.angle(np.mean(zq[cq])) - np.angle(np.mean(zr[cr]))
if ROT: zr = zr * np.exp(1j * rot)
fig, ax = plt.subplots(2, 1, figsize=(10, 7), sharex=True)
ax[0].plot(tr, np.abs(zr), label='RISC-Q (1 run)' if len(runs) == 1 else f'RISC-Q (average of {len(runs)} runs)'); ax[0].plot(tq, np.abs(zq), label='QICK tProc v2 (1 run)' if nq == 1 else f'QICK tProc v2 (average of {nq} runs)')
ax[0].set_ylabel('|IQ| (normalized)'); ax[0].legend(); ax[0].grid(True)
ax[0].set_title('MultiPulseProgram, 500 MHz, DAC 3_228 -> ADC 2_226 (both on axis_signal_gen_v6)', loc='left', fontsize=11)
ax[1].plot(tr, zr.real, 'C0-', label='RISC-Q I'); ax[1].plot(tr, zr.imag, 'C0--', label='RISC-Q Q')
ax[1].plot(tq, zq.real, 'C1-', label='QICK I'); ax[1].plot(tq, zq.imag, 'C1--', label='QICK Q')
ax[1].set_ylabel('I, Q (normalized)'); ax[1].set_xlabel(f'time (us), RISC-Q shifted {sh:+.3f} us' + (f' and rotated {np.degrees(rot) % 360:.1f} deg (one angle, from the const pulse)' if ROT else '')); ax[1].legend(ncol=2); ax[1].grid(True)
ax[1].set_xlim(0, 2.0); fig.tight_layout(); fig.savefig(R / OUT, dpi=130)
print(f'shift {sh*1000:+.1f} ns; carrier phase QICK minus RISC-Q on the const pulse {np.degrees(rot):+.1f} deg')
for nm, lo, hi in (('flat-top', .5, .65), ('Gaussian peak', .9, .97), ('flat-top 90', 1.7, 1.85)):
    w = (tq > lo) & (tq < hi); v = (tr > lo) & (tr < hi)
    f = np.median if 'flat' in nm else np.max
    print(f'{nm:14s} |IQ| RISC-Q {f(np.abs(zr[v])):.3f} QICK {f(np.abs(zq[w])):.3f}')
