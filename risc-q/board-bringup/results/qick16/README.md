# 16 signal generators on one RISC-Q core: simulation test (2026-12-04)

Build config `software/configs/zcu216-qick-16g.json`: one RISC-V core drives 16 QICK `axis_signal_gen_v6`
generators, each with its own WaveWordBridge and DAC, loaded through **one shared envelope FIFO**
(`qick_shared_env`), with 2048-sample envelope tables (`qick_env_n` 11).

## What was run

The RTL of the whole SoC (RISC-V core, bridges, clock crossings, QICK translator and generator, with QICK's
`EMULATOR = 1` models) was simulated with Verilator 5.042 (`riscq.soc.qick.sim.QickMultiGenSim`). The simulation
boots the core like `bringup.py`: hold the core, load each generator's envelope through the shared FIFO, load the
program, release.

The test program is `programs/multigen.py`, a tProc v2 program compiled by the RISC-V compiler. Generator i of
the program plays one flat-top pulse with gain 0.5 and a 0.1 µs flat, with its own:

- carrier: 100 + 50 i MHz;
- start time: 0.1 i µs after the first generator;
- Gaussian ramp: a different width per generator.

Because every generator has a different envelope, a mix-up in the shared FIFO or in the register addresses would
show up as the wrong envelope on the wrong DAC.

The program numbers generators by channel: 0, 1, 3 … 16. Channel 2 is the readout demodulator.

| Program channel | 0 | 1 | 3 | 4–15 | 16 |
|---|---|---|---|---|---|
| DAC | 14 | 1 | 0 | 2–13 | 15 |

`check_multigen_sim.py` checks each generator's DAC output:

- its first sample is on time;
- the carrier frequency is right;
- the flat top is at 0.25 of full scale (QICK plays a flat-top's flat part at half the gain);
- its envelope matches its own envelope file better than any other generator's.

It also checks that generators the program doesn't play stay at 0 for the whole run.

## Results

**All 16 generators playing** (`multigen_simall.png`, numbers in `multigen_simall_check.csv`): **PASS**.

| Program channel | Carrier, expected / measured (MHz) | Start, expected / measured (ns) | Flat top (of full scale) | Envelope error vs its own file | Closest envelope file |
|---|---|---|---|---|---|
| 0 | 100 / 100 | 0 / 0 | 0.250 | 0.015 | 0 |
| 1 | 150 / 150 | 100 / 100 | 0.250 | 0.008 | 1 |
| 3 | 200 / 200 | 200 / 200 | 0.250 | 0.007 | 3 |
| 4 | 250 / 250 | 300 / 300 | 0.250 | 0.004 | 4 |
| 5 | 300 / 300 | 400 / 400 | 0.250 | 0.004 | 5 |
| 6 | 350 / 350 | 500 / 500 | 0.250 | 0.004 | 6 |
| 7 | 400 / 400 | 600 / 600 | 0.250 | 0.002 | 7 |
| 8 | 450 / 450 | 700 / 700 | 0.250 | 0.002 | 8 |
| 9 | 500 / 500 | 800 / 800 | 0.250 | 0.002 | 9 |
| 10 | 550 / 550 | 900 / 900 | 0.250 | 0.002 | 10 |
| 11 | 600 / 600 | 1000 / 1000 | 0.250 | 0.003 | 11 |
| 12 | 650 / 650 | 1100 / 1100 | 0.250 | 0.005 | 12 |
| 13 | 700 / 700 | 1200 / 1200 | 0.250 | 0.006 | 13 |
| 14 | 750 / 750 | 1300 / 1300 | 0.250 | 0.007 | 14 |
| 15 | 800 / 800 | 1400 / 1400 | 0.249 | 0.008 | 15 |
| 16 | 850 / 850 | 1500 / 1500 | 0.250 | 0.011 | 16 |

The envelope error is rms, as a fraction of the flat-top level. In this run, no generator flagged a late or
dropped pulse, and the program ran to completion (status `0xD04E0000`).

![all 16 generators](multigen_simall.png)

**5 of 16 generators playing** (`multigen_sim16.png`, program channels 0, 1, 3, 9 and 16): **PASS**.

- The five played generators are correct, including channel 16 at the top of the core's register window.
- The 11 generators the program doesn't play (channels 4–8 and 10–15) never start. Every sample they send their
  DAC is 0, shown as the flat lines at the bottom.
- No late or dropped pulses, and the program ran to completion.

![5 of 16 generators](multigen_sim16.png)

**3-generator build** (`multigen_sim3.png`, `qick_gen_num` 3, program channels 0, 1 and 3): **PASS**.

- The two generators it shares with the existing 2-generator design match that design's simulation: peaks 9743
  vs 9739 and 9226 vs 9225, a difference of 0.05% or less.

![3 generators](multigen_sim3.png)

## Hardware fit (Vivado 2024.1)

Post-synthesis utilization of the RISC-Q design block (`riscq_bd_top_0`; the PS, RF data converter, SmartConnects and
envelope FIFO add about 17k LUTs and 10 block RAMs more):

| Resource (available) | 2-gen loopback build | 16 gens, first build | 16 gens, block-RAM fix |
|---|---|---|---|
| LUTs (425,280) | 19,849 (4.7%) | 492,556 (115.8%) | 115,889 (27.3%) |
| … used as memory (213,600) | 4,401 (2.1%) | 327,990 (153.6%) | 32,950 (15.4%) |
| Flip-flops (850,560) | 32,919 (3.9%) | 200,464 (23.6%) | 185,081 (21.8%) |
| Block RAM, 36 Kb (1,080) | 197 (18.2%) | 568 (52.6%) | 1,029 (95.3%) |
| DSP blocks (4,272) | 207 (4.8%) | 1,369 (32.0%) | 1,369 (32.0%) |
| UltraRAM (80) | 1 | 1 | 1 |

One generator channel:

| Part | 2-gen build (4096-sample tables) | 16-gen build, fix (2048-sample tables) |
|---|---|---|
| Whole channel | 6,620 LUT, 10,740 FF, 96 BRAM, 83 DSP | 6,806 LUT, 10,859 FF, 64 BRAM, 83 DSP |
| QICK generator | 5,839 LUT, 9,653 FF, 96 BRAM | 5,834 LUT, 9,649 FF, 64 BRAM |
| WaveWordBridge | 371 LUT, 203 FF | 440 LUT, 259 FF |
| Clock-crossing FIFO | 175 LUT, 457 FF | 176 LUT, 457 FF |

**The block-RAM fix.** In the first build, the envelope tables of each generator did not fit in block RAM.
QICK's memory wrapper (`firmware/hdl/bram_dp_xpm.sv`) left the memory type to Vivado (`MEMORY_PRIMITIVE "auto"`).
Vivado put a 4096-deep table in block RAM but a 2048-deep one in LUTs, about 26,000 LUTs per generator, which
overflowed the chip. The wrapper now has a `MEMORY_PRIMITIVE` parameter, which defaults to `"auto"`, so nothing
else changes. The generator (`firmware/ip/axis_signal_gen_v6/src/signal_gen_top.v`) sets it to `"block"` for its
envelope tables.

**Placement and timing.** The design places: global and detail placement complete with the block RAM at 95%. But
timing does not close yet. Vivado's estimate after placement is WNS −1.398 ns and TNS −2842 ns against the 2 ns
clock. The 2-gen loopback build estimated −0.2 ns at the same stage and closed. Post-placement optimization was
still running when this was written.

## Not covered yet

- **Timing closure** of the 16-gen build (see above).
- **Board test.** Nothing has run on the board yet.
- **Vivado's simulator (xsim).** It doesn't work for this check: under xsim the generators never put out samples,
  for Gabe's unmodified 2-generator design too. Use Verilator.

## Rerun

```bash
C=~/HRL_clinic_16gen; B=$C/risc-q/board-bringup; G=0,1,$(seq -s, 3 16)
export PATH=$HOME/.local/opt/riscv-llvm/riscv/bin:$PATH PYTHONPATH=$C/qick_lib:$C/risc-q/software
~/.local/opt/qickrv-venv/bin/python $B/programs/multigen.py $C/risc-q/software/configs/zcu216-qick-16g.json \
    /tmp/all16 --gens $G --sigma0 0.01 --sigma-step 0.003     # 5-gen run: default --gens, sigmas
cd $C/risc-q && env RISCQ_ELF=/tmp/all16/MultiGen.elf RISCQ_OUT=/tmp/simall RISCQ_GEN_NUM=16 RISCQ_ENV_N=11 \
    RISCQ_CYCLES=3500 $(for k in ${G//,/ }; do printf "RISCQ_ENV_$k=/tmp/all16/MultiGen_gen$k.env "; done) \
    mill runMain riscq.soc.qick.sim.QickMultiGenSim          # needs verilator 5.042 on PATH
~/.local/opt/qickrv-venv/bin/python $B/check_multigen_sim.py /tmp/simall /tmp/all16 --gens $G
~/.local/opt/qickrv-venv/bin/python $B/plot_multigen_sim.py /tmp/simall --gens $G --out multigen_simall
```

The test programs that were simulated are in `prog_all16/` and `prog_5of16/`. The raw simulator output, about
4 MB of CSV, isn't committed; rerun the simulation to regenerate it.
