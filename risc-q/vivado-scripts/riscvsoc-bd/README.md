# `riscvsoc-bd/` — block-design implementation of the floorplan

This is the **block-design counterpart** of the out-of-context bench in [`../riscvsoc`](../riscvsoc).
Same SoC (`PulseTableSoc`, 14 cores), same **floorplan** (cores → X0 Y3–Y7 bands 3/row, datapath →
`X1Y0:X5Y7`), same recipe (`keepCoreHierarchy`, retiming, `df`+`1h`, `place ExtraNetDelay_high` /
`route AggressiveExplore`) — but built in a **real device context**: `PulseTableSoc` packaged as a user
IP in a Vivado block design alongside the **Zynq UltraScale+ PS + RF Data Converter + AXI SmartConnect**,
with real **ClockInterface BUFG** clocking from the board LVDS clocks and the real host-released reset.

**Purpose — evaluate the difference.** The OOC bench (`../riscvsoc`) reports `dspClk` WNS ≈ **−0.156 ns**
for the SoC *in isolation* with synthetic port clocks. This flow puts the identical SoC + floorplan into
the full ZCU216 image. The gap between the two WNS numbers is the **block-design / real-device penalty**:
the PS + RFDC sharing the die, BUFG clock insertion, the SmartConnect routing, and the fact that the SoC
synthesises **out-of-context as an IP child run** while place+route happen globally at the wrapper.

## How it differs from the OOC bench (what the comparison measures)

| | `../riscvsoc` (OOC) | `riscvsoc-bd` (this) |
|---|---|---|
| RTL | `GenPulseTableSocOoc` — `vivado=false`, plain `dspClk`/`clk` ports | `GenPulseTableSocJson <cfg> <dir> vivado` — `vivado=true`, `hostClk` + `X_INTERFACE`, `ClockInterface.v` |
| context | SoC alone, OOC | SoC IP + Zynq PS + RFDC + SmartConnect in a BD |
| clocks | `create_clock` on raw ports, async-grouped | board LVDS → `ClockInterface` BUFG → real clock tree |
| synth | one `synth_design -mode out_of_context -retiming` | BD wrapper `synth_1` + the SoC as an OOC IP child run (retiming pushed onto it via `RISCQ_IP_RETIMING`) |
| P&R | non-project `place_design`→`route_design` | project `impl_1` (`Performance_NetDelay_high` + post-route phys_opt) |
| floorplan | `../riscvsoc/pblocks-riscvsoc.tcl` (top-level names) | `pblocks-bd.tcl` (same floorplan, BD prefix `riscq_bd_i/top/inst/…` + PS/RFDC guard) |
| reset | synthetic | real host-released reset network |

Everything that *can* be held identical is — the divergences above are exactly the BD-context effects
being measured.

## Run

```bash
cd vivado-scripts/riscvsoc-bd
./build-riscvsoc-bd.sh                       # 14q, floorplan, synth + impl in the block design
RISCQ_QUBITS=3 ./build-riscvsoc-bd.sh    # smaller config (faster)
```

Outputs land in `<repo>/build/riscvsoc-bd/` (git-ignored): the generated RTL, `timing_impl.rpt` /
`util_impl.rpt` (the headline WNS/TNS + per-pblock utilisation), the BD, the `*.runs/` and `vivado.log`.
The driver echoes the impl WNS/TNS at the end. Compare that WNS to the `../riscvsoc` OOC number. Set
`RISCQ_PROJ_NAME=<name>` to build into `<repo>/build/<name>` instead (parallel designs).

## QICK designs (`RISCQ_QICK=1`)

With `RISCQ_QICK=1` the same flow builds the **QICK variant**: each core's pulses go through WaveWordBridge →
`axis_cdcsync_v1` → `sg_translator` → QICK's `axis_signal_gen_v6`, with the QICK IP taken from
`<clinic>/firmware`. There's no floorplan (the 14q one doesn't apply), and each gen's envelope stream gets an
`axi_fifo_mm_s` that the PS fills. The design is chosen by the JSON config:

| Config (`software/configs/`) | Gens | Clocks | Use | Status (bitstream project used) |
|---|---|---|---|---|
| `zcu216-qick-1q.json` | 2 (gate → DAC 0, readout → DAC 1; ADC 0) | 500 MHz gens, native 8 GS/s DACs | first smoke-test build | built, booted on the board (`riscvsoc-bd-qick`) |
| `zcu216-qick-1q-loopback.json` | 2 (gate → DAC 14, ADC 8) | 500 MHz | single-cable loopback measurement | built, measured (`riscvsoc-bd-qick-lb`, [board-bringup](../../board-bringup/README.md)) |
| `zcu216-qick-1q-2loop.json` | 2 (gate → DAC 3, readout → DAC 1; ADC 8, capture ADC 10) | 500 MHz | two-cable comparison against tProc v2 | built, measured ([twogen_v6](../../board-bringup/twogen_v6/README.md)) |
| `zcu216-qick-1q-2loop-s32.json` | 2, 32 pulse slots per gen | 500 MHz | slot tables; the site-visit demo's build | built, measured (`riscvsoc-bd-qick-2loop-s32st-spread`, place directive `AltSpreadLogic_high`; [slot_tables](../../board-bringup/slot_tables/README.md)) |
| `zcu216-qick-1q-2loop-qickclk.json` | 2 | stock QICK rates: DACs 9584.64 MS/s (599.04 MHz gens), ADCs 2457.6 MS/s on a 307.2 MHz dspClk | the same clocks as tProc v2 | no committed measurements; needs `board-bringup/LMK04828_qickclk_307.2.txt` |
| `zcu216-qick-1q-2loop-qickclk491.json` | 2 | 599.04 MHz gens, 491.52 MHz dspClk | QICK-clock variant | no committed measurements; needs `board-bringup/LMK04828_qickclk_491.52.txt` |
| `zcu216-qick-16g.json` | **16** on one core, one shared envelope FIFO, 2048-sample tables | 500 MHz | many-generator build | simulation passes, places, **timing not closed**, not run on the board ([qick16](../../board-bringup/results/qick16/README.md)) |

```bash
RISCQ_QICK=1 RISCQ_PROJ_NAME=riscvsoc-bd-qick-16g \
  RISCQ_CONFIG=software/configs/zcu216-qick-16g.json ./build-riscvsoc-bd.sh
```

A relative `RISCQ_CONFIG` is found from the current directory or from the `risc-q/` root. Other bitstream projects
named in the run scripts: `riscvsoc-bd-qick-2gen-explore` (`twogen_v6/run_v6.sh`'s default, WNS +0.061 ns) and
`riscvsoc-bd-qick-2loop-fast-explore` (`slot_tables/plot_board.py`). Their exact config and directive aren't
recorded in the repo.

Notes:

- The config's `dsp_freq_hz`, `adc_batch` and `gen_freq_hz` set the converter rates. `RISCQ_GEN_FREQ=599040000`
  forces QICK's DAC rate on any config, and the board's `dac_clk` must then be QICK's 245.76 MHz reference.
- With more than 16 AXI ports (the 16-gen build), the gens' registers go on a second SmartConnect
  (`qick_smartconnect`) behind one port of the first.
- **Data cache:** `RISCQ_DCACHE=<sets>x<wordsPerLine>` (e.g. `256x1`) adds the optional L1 data cache to every core
  during RTL generation; unset gives the cacheless design. See [`docs/soc/DataCache.md`](../../docs/soc/DataCache.md).
- **XCOM** (QICK's board-to-board link) is opt-in: `RISCQ_WITH_XCOM=1` adds it beside the SoC, looped back in
  fabric by default. `RISCQ_XCOM_LOOPBACK=0` brings the link out to the PMOD pins. See
  [`docs/soc/Xcom.md`](../../docs/soc/Xcom.md) and [`docs/soc/XcomBringup.md`](../../docs/soc/XcomBringup.md).

## Files

This flow is **self-contained** — everything it needs lives in this directory:

| File | Role |
|---|---|
| `build-riscvsoc-bd.sh` | driver: generate BD RTL into the build dir, then launch Vivado on `flow-bd.tcl` with the floorplan + IP retiming |
| `flow-bd.tcl` | proc-free driver: sets config vars, then `source`s the `inc/*.tcl` steps |
| `inc/{config,create-project,package-ip,bd-build,bd-finalize,rfdc-config,rfdc-connect,run}.tcl` | the BD assembly: project, IP packaging, PS + RFDC + SmartConnect, synth + impl |
| `constraints-zcu216.xdc` | ZCU216 pin/clock constraints (added to the BD wrapper) |
| `constraints-xcom.xdc`, `constraints-xcom-pins-zcu216.xdc` | XCOM timing, and its PMOD pins when `RISCQ_XCOM_LOOPBACK=0` (only with `RISCQ_WITH_XCOM=1`) |
| `pblocks-bd.tcl` | the floorplan ported into the block-design hierarchy |

The driver selects the floorplan + core retiming through two `inc/run.tcl` hooks:

- **`RISCQ_PBLOCK_TCL`** — the pre-place floorplan file (→ `pblocks-bd.tcl`).
- **`RISCQ_IP_RETIMING`** — set `GLOBAL_RETIMING on` for the SoC's OOC IP synth run (the BD wrapper's
  `synth_1` never reaches the cores), so the cores are synthesised with retiming like the OOC bench.

## Env knobs

Handled by `build-riscvsoc-bd.sh`: `RISCQ_VIVADO_BIN`, `RISCQ_QUBITS` (14), `RISCQ_SKIP_GEN`,
`RISCQ_PROJ_NAME` (`riscvsoc-bd`), `RISCQ_PLACE_DIRECTIVE` (`ExtraNetDelay_high`).

QICK and XCOM: `RISCQ_QICK` (0), `RISCQ_CONFIG`, `RISCQ_GEN_FREQ`, `RISCQ_QICK_FW`, `RISCQ_RUN_BITSTREAM` (1),
`RISCQ_WITH_XCOM` (0), `RISCQ_XCOM_LOOPBACK` (1), `RISCQ_XCOM_NCH` (1), `RISCQ_XCOM_BASEADDR` (`0x90000000`).

Read by `pblocks-bd.tcl`: `RISCQ_ROW` (3), `RISCQ_PERROW` (3), `RISCQ_CONFINE`
(`global`|`region`|`none`, default `global`), `RISCQ_BD_BASE` (`riscq_bd_i/top/inst`).

> RTL-level levers (`replicateTime`, `df`, `1h`, `linkPipe`, the unconditional `KEEP_HIERARCHY` on each
> core) are baked into the BD RTL by `GenPulseTableSocJson` (the `PulseTableSoc` defaults = the floorplan
> stack), as in the OOC flow. The qubit count and DAC/ADC maps come from the JSON config it reads.

## Caveats

- This needs the full ZCU216 BD IP set (Zynq PS, RF Data Converter, SmartConnect) — it is a heavier,
  longer run than the OOC bench, and produces a real `impl_1`.
- The impl strategy is `Performance_NetDelay_high` + **post-route** phys_opt (`inc/run.tcl`'s), vs the OOC
  bench's `place → phys_opt → route → phys_opt`. Close, not byte-identical — noted because it is one of
  the BD-vs-OOC differences, not a controlled variable.
