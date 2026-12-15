# HRL Clinic — RISC-V Signal Processor for QICK

Clinic team repository. **Goal:** replace the custom QICK `tprocv2` timed processor
with a RISC-V–compatible processor (the **RISC-Q** core), while retaining the rest
of QICK's digital logic — signal generators, readouts, and DSP.

## Repository layout

This repo is a monorepo assembled from two upstreams (full history preserved):

| Path        | Source                                                                 | Role |
|-------------|------------------------------------------------------------------------|------|
| repo root   | [QICK](https://github.com/openquantumhardware/qick) `main`             | Base system: signal generators, readouts, DSP, firmware, `qick` Python lib. We modify this. |
| `risc-q/`   | [RISC-Q](https://github.com/Wu-Quantum-Application-System-Group/RISC-Q) `refactor` (git subtree) | RISC-V core to integrate in place of `tprocv2`. |

- QICK's original README is preserved as [`README_QICK.md`](README_QICK.md).
- `risc-q/` was added with `git subtree`, so it is a normal part of the tree. Its dependencies (SpinalHDL,
  rvls) and the emulator's (Verilator, PULP AXI) are git submodules, so clone with `--recursive` or run
  `git submodule update --init --recursive`.

## Where things are (Fall 2026)

| Path | What | README |
|---|---|---|
| `risc-q/src/riscq/` | The RISC-Q SoC in SpinalHDL, including the QICK integration: WaveWordBridge → `axis_cdcsync_v1` → `sg_translator` → QICK `axis_signal_gen_v6`, PulseParamBuffer slot tables, XCOM, optional L1 data cache | [`risc-q/docs/`](risc-q/docs/README.md), [testing guide](risc-q/docs/TESTING.md) |
| `risc-q/software/` | Host-side Python (`riscq.map` address map, board drivers) and the SoC configs | [README](risc-q/software/README.md) |
| `risc-q/software/configs/` | SoC configurations, one JSON per design (2 or 16 QICK generators; 500 MHz or QICK clocks) | [design table](risc-q/vivado-scripts/riscvsoc-bd/README.md#qick-designs-riscq_qick1) |
| `risc-q/vivado-scripts/riscvsoc-bd/` | ZCU216 bitstream flow (Vivado 2024.1): `RISCQ_QICK=1` for the QICK designs, `RISCQ_WITH_XCOM=1` for the board link | [README](risc-q/vivado-scripts/riscvsoc-bd/README.md) |
| `risc-q/board-bringup/` | Flashing, running and measuring on the ZCU216 against QICK tProc v2: loopback, two generators, slot tables, phase reset, 16 generators, site-visit demo | [README](risc-q/board-bringup/README.md) |
| `qick_lib/qick/asm_riscv.py`, `asm_v2_riscv.py` | RISC-V compiler: QICK v2 Python API → RISC-V assembly for RISC-Q (slot tables, computed sweeps, post-pass optimizer) | — |
| `qick_riscv_demos/` | QICK demo notebooks adapted to compile for RISC-Q | [README](qick_riscv_demos/README.md) |
| `emulator/` | QICKEmu: Verilator simulation of the QICK firmware for running programs without the board | [README](emulator/README.md) |
| `verification/` | RISC-Q vs tProc v2: timing contract, control signals, compiler end to end, WaveWordBridge formal | [README](verification/README.md) |
| `firmware/formal/` | Formal verification of `axis_signal_gen_v6` and tProc v2 → sg_v6 | [README](firmware/formal/README.md) |
| `docs/qick_demos/` | QICK's original tProc demo notebooks (moved from `qick_demos/`) | [README](docs/qick_demos/README.md) |

### Status

- **On the board (ZCU216):** RISC-Q drives QICK's `axis_signal_gen_v6` and matches tProc v2 in pulse timing,
  width, shape, amplitude and phase, for one and two generators, with less run-to-run jitter. With slot tables
  it issues pulses faster than tProc v2.
- **16 generators on one core:** passes in simulation and places in Vivado, but timing doesn't close yet and it
  hasn't run on the board ([details](risc-q/board-bringup/results/qick16/README.md)).
- **Optional L1 data cache** (`RISCQ_DCACHE=<sets>x<words>`, off by default): runs code that reuses RAM 1.34×
  faster on the board, with all 13 QICK demos cycle-identical to the cacheless core
  ([results](risc-q/docs/soc/DataCache-results.md)).
- **XCOM board link:** verified in simulation and builds through Vivado synthesis; opt-in, not yet tested on
  the board
  ([`risc-q/docs/soc/XcomBringup.md`](risc-q/docs/soc/XcomBringup.md)).

Most raw measurement and simulation data isn't committed (figures, summaries and the scripts are). The
exceptions are the small data sets that plot scripts or demos read: `risc-q/board-bringup/slot_tables/data/`,
the site-visit demo cache and a few CSVs in `risc-q/board-bringup/results/`.

## Working with the code

```bash
git clone --recursive https://github.com/juliacygong/HRL_clinic.git
cd HRL_clinic
```

The QICK `tprocv2` processor lives under `firmware/` (Verilog/HLS) and its Python
driver under `qick_lib/`. RISC-Q's HDL and toolchain live under `risc-q/src` and
`risc-q/software`. Integration work replaces the `tprocv2` compute core with the
RISC-Q core and adapts the surrounding signal-generator / readout / DSP interfaces.

## Pulling upstream updates

```bash
# QICK (root)
git pull https://github.com/openquantumhardware/qick.git main

# RISC-Q (subtree)
git subtree pull --prefix=risc-q \
  https://github.com/Wu-Quantum-Application-System-Group/RISC-Q.git refactor
```
