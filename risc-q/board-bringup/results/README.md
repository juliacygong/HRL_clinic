# Board results: index

Figures and small data files from the ZCU216 measurements, grouped by experiment. The write-up for each
experiment is in the README linked in its section. Raw captures (CSV) aren't committed, except the few listed
below that the plot scripts read. Some figures (marked below) have no committed script; they were made from
the raw captures at the time.

## Single-generator loopback (Oct 2026): [`../README.md` §7](../README.md#7-results)

- `compare_env_aligned.png`, `compare_noenv_aligned.png` (+ `_iq.csv`): RISC-Q vs QICK baseline, with and without
  envelopes loaded.
- `qick_baseline.{csv,png}`, `qick_baseline_meta.json`: QICK tProc v2 reference capture.
- `riscq_{noenv,env,A_noenv_after,B_env_again}.csv`: RISC-Q captures, 10 runs each.
- `riscq_vs_tprocv2_{mean,normalized,IQ_I_Q}.png`, `riscq_runs_over_tprocv2.png`, `compare_riscq_vs_tprocv2.png`
  (no committed script).

## Phase reset

The `MultiPulseProgram_phrst{,_ro}` programs (`../programs/`), with QICK's run as reference
(`qick_phrst_meta.json`: gen 14, 500 MHz, gain 0.1, from a board notebook `nb_phrst.ipynb` that isn't in the
repo). The phase-reset figures have no committed plot script.

- `riscq_phrst_10runs.png`, `phrst_vs_control.png`: 10 runs with phase reset, against a control run without it.
- `compare_phrst_aligned.png`, `compare_phrst_rawmean.png`: aligned and raw-mean comparison with QICK.
- `qick_phrst.png`: the QICK reference.
- `../csv2vcd.py` turns these captures into one VCD for GTKWave.

## 10-run rerun on DAC 3_228 → ADC 2_226: `rerun_10run/`

`../rerun_10run/plot_rerun.py` plots a rerun of the single-generator, phase-reset comparison (`riscq_vs_tprocv2_mean.png`) with
both designs on QICK gen 3 (`axis_signal_gen_v6`), averaging 10 runs or using 1 run. The `_rotated` versions rotate
RISC-Q's IQ onto QICK's by one angle measured on the const pulse. It reads raw captures (`riscq_adc2.csv`,
`qick_v6.csv`) that aren't committed.

## Two generators: [`../twogen_v6/README.md`](../twogen_v6/README.md)

- `twogen_board_v6_*`: v6-vs-v6 runs on one cable (`run_v6.sh`).
- `twogen_board_2loop_*`: both generators cabled, one run plays both (`run_2loop.sh`).
- `twogen_board_riscq_vs_tprocv2.png`, `twogen_board_gen0_riscq_vs_tprocv2.png`: the earlier two-generator board
  test (`../twogen_board/`).
- `qick_vs_riscq_jitter_histogram.png`: run-to-run timing spread.
- `twogen_board/qick_r1_meta.json`: metadata of the earlier two-generator board test. Its scripts are in
  [`../twogen_board/`](../twogen_board/): compile scripts, the `mp2_ro` and `sw_ro` programs, the QICK runs
  (`qick_v6.py`, `qick_2sg_r1.py`) and the analysis scripts (`cmp0.py`, `cmp2.py`, `an_q.py`), which read the
  captures from the current directory.
- `twogen_*` (no `board`): the same two-generator program in simulation.

## Slot tables: [`../slot_tables/README.md`](../slot_tables/README.md)

- `s32/`: board figures for the 32-slot build (`zcu216-qick-1q-2loop-s32.json`): 1 µs head start before/after,
  two-gen stress test, and `board_vs_tproc_issue_rate.png` (`../slot_tables/plot_board.py`, `plot_vs.py`).
- `board_1us_pulseupdate_before_after*.png`, `board_stress_two_gens*.png`: earlier outputs of `plot_board.py`.
- `sim_vs_tproc_issue_rate.png`, `sim_waveforms_demos.png`: simulation (`../slot_tables/plot_sim.py`).

## 16 signal generators: [`qick16/README.md`](qick16/README.md)

## Simulation figures and diagrams

- `riscq_qick_demos_sim.png`, `riscq_pulseupdate2_sim.png`: simulated waveforms.
- `riscq_top_level_block_diagram.png`, `qick_tprocv2_top_level_block_diagram.png`, `riscq_schematic.png`,
  `riscq_block_tproc_style.png`, `riscq_block.circuitpaint{.json,_preview.png}`: block diagrams for slides.
