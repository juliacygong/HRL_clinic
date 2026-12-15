#!/usr/bin/env python3
"""Run the D-cache benchmark ELFs on core 0 of an already-flashed overlay and print cycle counts.

Runs ON THE BOARD after `bringup.py --bit <bit>` has programmed clocks, PL and RFDC:
    sudo -E /usr/local/share/pynq-venv/bin/python3 dcache_bench/bench_board.py --label dc256 --out res.json
Needs bringup.py one directory up (its Window / load_elf / run_core).
"""
import argparse, json, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import bringup as B  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("--label", required=True)
ap.add_argument("--out")
ap.add_argument("--reps", type=int, default=5, help="reload + rerun each ELF this many times")
a = ap.parse_args()

win = B.Window()
res = {"label": a.label, "kernels": {}}
for name in ("rb", "stream", "chase"):
    _, image, syms = B.load_elf(HERE / f"{name}.elf")
    rd = lambda s, i=0: win.read32(B.CORE_RAM + syms[s][0] - B.MEM_BASE + 4 * i)
    runs = []
    for _ in range(a.reps):
        B.run_core(win, image, syms, True, 5.0)
        runs.append({"cycles": [rd("bench_cycles", i) for i in range(4)],
                     "overhead": rd("bench_overhead"), "checksum": rd("bench_checksum")})
    win.write32(B.HOST_CTRL + B.HOST_RESET, 1)          # leave the core held
    res["kernels"][name] = runs
    c = runs[-1]
    print(f"{a.label:8s} {name:6s} cold {c['cycles'][0]:6d}  warm {c['cycles'][1:]}  "
          f"overhead {c['overhead']}  checksum {c['checksum']:#010x}  "
          f"(all reps identical: {all(r == runs[0] for r in runs)})")
if a.out:
    Path(a.out).write_text(json.dumps(res, indent=1))
