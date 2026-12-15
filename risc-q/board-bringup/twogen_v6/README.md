# Two generators on the board: RISC-Q vs QICK tProc v2 (both on `axis_signal_gen_v6`)

The two-generator `MultiPulseProgram` (from `emulator/notebooks/00_intro_emu_2sg.ipynb`) runs on both designs on
the same ZCU216. Both designs play through QICK's `axis_signal_gen_v6`, so the only difference is the processor:
RISC-Q (compiled with the RISC-V compiler) or QICK tProc v2.

## Runs

| Script | Cabling | RISC-Q build | Data |
|---|---|---|---|
| `run_v6.sh` | one cable: DAC 1_228 → ADC 0_226 (JHC7); one generator per run (`train0`, `train1`) | `riscvsoc-bd-qick-2gen-explore` (WNS +0.061 ns); `BUILD=<dir>` picks another | `data/`, `data_run1/`, `data_mr6/` (`qick_v6_mr.py` also records QICK's full-rate multi-rate buffer) |
| `run_2loop.sh` | two cables, both gens in every run: gen 0 (100 MHz) DAC 3_228 → ADC 2_226, gen 1 (200 MHz) DAC 1_228 → ADC 0_226 | `software/configs/zcu216-qick-1q-2loop.json` | `data_2loop/` |
| `qick_v6_2loop.py` with `MR_CH=1` | as `run_2loop.sh` | — | `data_jitter/` (QICK run-to-run jitter) |

`run_2loop.sh` can also run the QICK-clock build (`zcu216-qick-1q-2loop-qickclk.json`); the header of the script
has the command. It needs a program compiled for those clocks (`programs/train1_qickclk`), which isn't committed,
and no QICK-clock results are committed.

## Results (`data_2loop/summary.txt`, 40 runs per ADC)

- **Timing, width, amplitude and phase match.** For every pulse, width is within 1.1 ns (most within 0.2 ns) and
  amplitude within 2% of QICK. The 90° flat-top measures +89.92° on RISC-Q and +90.03° on QICK.
- **RISC-Q has less run-to-run jitter.** RISC-Q pulse times spread 0.01–0.19 ns between runs; QICK's spread
  0.98–1.33 ns. QICK's pulse commands and capture trigger cross clock domains (tProc 430.08 MHz → gen 599.04 MHz
  → ADC buffer 307.2 MHz). `plot_jitter.py` compares the measured spread with that clock-crossing model
  (`../results/qick_vs_riscq_jitter_histogram.png`).
- **Gap between the two generators.** The requested gap is 150 ns. RISC-Q measures −1.00 ± 0.03 ns off it over
  40 runs, and QICK −0.52 ± 0.80 ns over 80 runs.
- **Capture delay.** From requested time to capture: RISC-Q 132.26 ns, QICK 178.07 ns (each design's own capture
  window).

## Figures

Each plot script takes its output path as an argument; `run_v6.sh` and `run_2loop.sh` write to `../results/`:

| Script | Figure |
|---|---|
| `plot_v6.py` | `twogen_board_v6_riscq_vs_tprocv2.png`: full two-train figure + timing table |
| `plot_v6_4panel.py` | `twogen_board_v6_4panel_tprocv2_vs_riscq.png` |
| `plot_v6_overlay.py`, `plot_v6_overlay_avg.py`, `plot_v6_overlay_mr.py` | `twogen_board_v6_overlay*_riscq_vs_tprocv2.png` |
| `plot_2loop.py` | `twogen_board_2loop_overlay*_riscq_vs_tprocv2.png` |
| `plot_jitter.py` | `qick_vs_riscq_jitter_histogram.png` |

## Files

- `programs/compile_board.py`, `programs/train{0,1}/`: the RISC-Q programs (`.s`, `.elf`, `_gen<N>.env`).
- `qick_v6.py`, `qick_v6_mr.py`, `qick_v6_2loop.py`: the same program on QICK tProc v2 (run on the board).
- `data*/`: run metadata (`*_meta.json`) and `summary.txt`. The raw captures (CSV) aren't committed; rerun the
  scripts to regenerate them.
