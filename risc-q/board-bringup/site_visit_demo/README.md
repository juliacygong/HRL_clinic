# RISC-Q multi-pulse demo (site visit)

`multipulse_demo.ipynb` compiles QICK programs (the normal `AveragerProgramV2` API) to RISC-V, runs them on the
RISC-Q core on the ZCU216 and plots the loopback captures with a scheduled-vs-measured table per pulse:

1. `MultiPulseProgram` from QICK's tProc v2 intro notebook, unchanged (flat-top, Gaussian, constant, 90° flat-top)
2. `PulseUpdateProgram`: virtual Z between pulses (phases 0 / 90 / 90 / 180°), 1 µs head start
3. Two generators from one program: gain ramp + 45° phase steps every 50 ns, carrier hops every 100 ns
4. A pulse train you can edit live

Run it on the lab server with the `~/.local/opt/qickrv-venv` Python as the kernel, from this folder (the notebook
imports `riscq_demo.py` from here). It uses the compiler in this repo (or `~/HRL_clinic_compiler` if this repo has none) and the bitstream
`risc-q/build/riscvsoc-bd-qick-2loop-s32st-spread`; override with `RISCQ_COMPILER` / `RISCQ_BUILD`.

Board: the first run copies the bitstream and programs the FPGA and clocks (about 30 s); later runs take a few
seconds. The password is read from `$BOARD_PW` or asked for once (getpass) and never written anywhere.

Cabling: gen 0 DAC 3_228 -> ADC 2_226, gen 1 DAC 1_228 -> ADC 0_226.

Offline: set `OFFLINE = True` to show saved captures from `cache/` (also used automatically if the board can't be
reached). Every live run refreshes `cache/`, so run the whole notebook once with the board connected before
presenting. Programs 2 and 3 ship with captures from the Nov 9 board run (same programs, same bitstream).

## `riscq_chain.ipynb`: one pulse train, block by block (AVIPE-notebook layout)

Edit the **Inputs** cell (number of pulses, spacing, shape, length, carrier and step, phase step, gains), then Run All:

1. setup and main numbers: clocks, resolutions, and the register words for every pulse slot
2. model of the pulse train the DAC should play
3. compile to RISC-V, and read the words back out of the assembly to check them (✓ / ✗)
4. timing: when the core writes each pulse against when it plays
5. run on the board, with the model drawn over the measured envelope, plus the per-pulse table
6. summary

Each set of inputs gets its own cache name, so with `OFFLINE = True` a saved capture is shown only for inputs that
have already been run on the board.
