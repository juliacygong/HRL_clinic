# Xcom — board-to-board link, its CPU register block, and the accelerator socket

**Sources:** `src/riscq/soc/comm/{Xcom,XcomMemMap,AccelLink,GenCommStats}.scala` · `firmware/ip/xcom/` ·
**Package:** `riscq.soc.comm` · **Types:** `BlackBox` (`Xcom`), `Area` (`XcomMemMap`, `AccelResultSink`)

The **comm module**: everything that lets one RISC-Q board exchange messages and a shared sense of time
with another, plus the generic socket an accelerator uses to hand a result back to a core. `Xcom` is a
blackbox over QICK's XCOM IP; `XcomMemMap` is the CPU-facing register interface to it; `AccelResultSink`
is an unrelated-but-adjacent blocking result register that shares the same freshness design.

This doc is the *how it works* reference. For building a bitstream with the link in it and testing it on
hardware, see [XcomBringup](XcomBringup.md); for resource and timing numbers,
[VivadoSynthesisNotes](VivadoSynthesisNotes.md).

> **Read the wiring status first.** The pieces here are at different stages. `AccelResultSink` is wired
> into [RiscvSoc](RiscvSoc.md) behind a flag. `Xcom` is instantiated in the block design and reachable
> from the PS. **`XcomMemMap` is not instantiated in any production SoC** — it is simulated and
> synthesized standalone, but no build connects it to a core yet. See
> [Wiring status](#wiring-status--what-is-actually-connected).

## Role in the system

```
  ┌─ chip ─────────────────────────────────────────────────┐
  │                                                        │
  │  PS ──AXI-Lite(0x9000_0000, 6-bit)──▶ xcom  ──o_xcom_{clk,data}──▶ ┐
  │                                        │                          │ fanout
  │  core ──Put──▶ XcomMemMap ──i_core_*──▶│ ◀─i_xcom_{clk,data}[NCH]─ ┘  hub
  │       ◀─block─           ◀─o_core_*────│                        (or in-fabric
  │         (NOT WIRED YET)                │                         loopback)
  │                                        └──o_time_update ──▶ timeOffset
  │  accelerator ──Flow(AccelResult)──▶ AccelResultSink        (H3, not wired)
  │  core ──Get(0x4300)──▶ blocks until fresh ──▶ core         │
  └────────────────────────────────────────────────────────────┘
```

`Xcom` sits **beside** the SoC in the block design rather than inside it — there is one XCOM per chip but
potentially many qubit cores, so which core owns it (or whether the PS does) is a team decision the RTL
deliberately does not make. `XcomMemMap` is written to work wherever that instance lands: it is an `Area`
contributed to a core-local [MemMapFiber](MemMapFiber.md), not a `Component` with fixed ports.

## The link: `Xcom`

A `BlackBox` over `firmware/ip/xcom/src/xcom.sv`, QICK's full-mesh synchronization and message bus
(Martin et al., *XCOM: Full Mesh Network Synchronization and Low-Latency Communication for QICK*,
arXiv:2603.18977). It supersedes the older PMOD-based `QickCom`, and three differences drive that choice:

1. **It is entirely SystemVerilog**, AXI-Lite slave included, so the whole IP simulates under Verilator.
   `QickCom`'s AXI wrapper is VHDL, which forced wrapping only its protocol core.
2. **It exposes the time counter directly.** `o_time_update` + `o_time_update_data` load an absolute-time
   value and `o_time_rst` zeroes it — exactly the `timeOffset` register behind `time = refTime +
   timeOffset` that every [TimedQueue](../dsp/TimedQueue.md) compares against. `QickCom` offered only
   "restart the processor", which has no RISC-V analogue.
3. **Full mesh.** Each board drives one Tx pair and listens on `NCH` Rx pairs — one per board including
   its own loopback through the fanout hub. Boards carry a 4-bit network ID (`o_xcom_id`); one is
   designated master and broadcasts clock-alignment commands.

Per the paper, network synchronization happens **once**, at configuration or when a node joins — not
during a running experiment. That removes the "is a mid-run resync safe?" question the older link posed.

### Command interface (`i_core_clk`)

Raise `i_core_en` with an opcode on `i_core_op` and operands on `i_core_data1`/`i_core_data2`;
`o_core_ready` falls while the command is in flight. For network sends `data1` is the destination board
id and `data2` the payload. Opcodes are 5 bits — **bit 4 selects a local command** (configure this board)
over a network command, bits 3:0 are the operation (`Xcom.Op`):

| Network (bit 4 clear) | | Local (bit 4 set) | |
|---|---|---|---|
| `0x00` `clearFlag` | clear peer's flag | `0x10` `setId` | set this board's network id |
| `0x01` `setFlag` | set peer's flag | `0x11` `writeFlag` | write flag register |
| `0x02`/`0x03` `send8Dt1/2` | 8-bit payload → peer `dt1`/`dt2` | `0x12` `writeReg` | write register |
| `0x04`/`0x05` `send16Dt1/2` | 16-bit | `0x13` `writeMem` | write memory |
| `0x06`/`0x07` `send32Dt1/2` | 32-bit | `0x1f` `reset` | reset the IP |
| `0x08` `qrstSync` | broadcast: align every board's time counter | | |
| `0x09` `autoId` | automatic id assignment | | |
| `0x0a`/`0x0c`/`0x0e` `updateDt8/16/32` | update + load time | | |
| `0x0b` `qctrl` | control/trigger command | | |

### Clock domains

Three, and the IP spends about a third of its flip-flops on the CDC synchronizers between them:

| Port | Carries | In the ZCU216 block design |
|---|---|---|
| `i_ps_clk` | AXI-Lite slave | `hostClk`, 100 MHz |
| `i_core_clk` | protocol + command interface | `dspClk`, 500 MHz |
| `i_time_clk` | the absolute-time counter | `dspClk`, 500 MHz |

**All three resets are active-low** (`i_*_rstn`). Driving them from Vivado's active-high `peripheral_reset`
nets instead of `peripheral_aresetn` holds the IP in reset forever and every register reads back 0 — a
documented trap in [XcomBringup](XcomBringup.md). `Xcom.driveClocksFrom(cd)` wires all three pairs from one
SpinalHDL domain with the inversion applied, which is what the sims use; `Xcom.idleAxi()` ties off the
AXI-Lite slave for builds that drive the IP from the core port instead.

`Xcom.rtlSources` lists the SystemVerilog files **in dependency order** — `fxp_pkg` must precede
`qick_pkg`, or elaboration fails on an unknown type.

## The register block: `XcomMemMap`

Contribute `mapping` to a core-local [MemMapFiber](MemMapFiber.md) and wire its plain signals to an `Xcom`
instance in the parent. Default addresses (core-local control window):

| Addr | Dir | Register |
|---|---|---|
| `0x4400` | W | `ctrl` — issue a command: `(op << 1) \| 1` |
| `0x4404` | W | `dt1` — operand 1 (destination board id for network sends) |
| `0x4408` | W | `dt2` — operand 2 (payload) |
| `0x440c` | R | `rx1` — received data 1; **blocks** until fresh, then **consumes** |
| `0x4410` | R | `rx2` — received data 2, non-blocking |
| `0x4414` | R | `flag` — the peer-settable flag bit |
| `0x4418` | R | `status` — bit 0 = a fresh packet is waiting, bit 1 = link ready |

### Behaviour & contracts

- **Command encoding is shared with XCOM's own AXI path** (`ctrl = (op << 1) | 1`, bit 0 triggers, bits
  5:1 are the opcode), so there is one convention across the Python driver, `xcom_cmd.sv`'s `i_ps_ctrl`,
  and this block — not two.
- **`i_core_en` is pulsed for exactly one cycle.** The trigger is a one-shot whose AXI twin self-clears in
  `xcom_axil_slv.sv:339`; holding it high re-issues the command.
- **The opcode write is address-gated, not `nonStopWrite`.** A non-stop write would latch the opcode out
  of *every* bus write, so writing `dt1`/`dt2` would clobber it.
- **`o_core_valid` is a level, not a per-packet pulse.** It stays high from a board's previous command, so
  waiting on it directly returns a half-shifted word. This block edge-detects it into a sticky `fresh`
  bit; `rx1` then blocks until a genuinely new packet has arrived and consumes it on read, and `status` is
  the non-blocking poll for code that cannot stall.

## The accelerator socket: `AccelResultSink`

A core-side result register carrying an accelerator's answer upstream on a narrow posted `Flow`, mirroring
[ReadoutResultLink](ReadoutResultLink.md). `AccelResult.data` is deliberately generic — a QEC correction, a
classification, a schedule index; the socket does not care, which is the point. Wired into
[RiscvSoc](RiscvSoc.md) behind `withAccel` (default **off**), at `0x4300` for the blocking read and
`0x4304` for the non-blocking poll.

The CPU reads one address and **the load blocks in hardware** until a result is available: no polling
loop, no interrupt, no timer. That is the same mechanism `ReadoutResultSink` uses, which is why it is
worth reusing rather than reinventing.

**One deliberate difference from `ReadoutResultSink`: this sink consumes rather than being idempotent.**
Re-reading `ReadoutResultSink` returns the same value and freshness is a software timing contract. That is
wrong for an accelerator in a feedback loop — reading too early would silently return the *previous*
round's answer, and in QEC that is a wrong correction applied to a real qubit, presenting as decoder
inaccuracy rather than as a timing bug. So a read clears `valid` and the next read blocks until a fresh
result arrives: **a premature read stalls instead of lying.** The cost is that the read is no longer
idempotent, so software must latch the value rather than re-read it.

Building the socket before its tenant is scoped is intentional: every candidate accelerator attaches the
same way, so a tenant-agnostic socket retires the integration risk — address decode, memory map, link
pipelining, bus halting — while the compute is still a placeholder.

## Wiring status — what is actually connected

Worth stating precisely, because the three pieces are at three different stages.

| Piece | In simulation | In the ZCU216 bitstream |
|---|---|---|
| `Xcom` IP | ✅ 2-node mesh, `XcomSim` | ✅ instantiated, AXI-Lite on the SmartConnect at `0x9000_0000` |
| `XcomMemMap` | ✅ `XcomMemMapSim` | ❌ **not instantiated** — no core drives XCOM |
| `AccelResultSink` | ✅ `AccelLinkSim`, `AccelInSocSim` | ⚙️ available behind `RiscvSoc(withAccel = true)`, default off |
| `o_time_update` → `timeOffset` | ⚠️ checked at XCOM's output pin only | ❌ not connected — milestone H3 |

Two consequences for anyone reading the built design:

- **The core command port is tied off in hardware.** `bd-build.tcl` drives `i_core_en`, `i_core_op`,
  `i_core_data1`, `i_core_data2` and `i_sync` from `xlconstant` zeros, so in the current bitstream XCOM is
  driven **only from the PS over AXI-Lite**. `XcomMemMap` is the designed path for core-driven commands,
  not yet the built one.
- **Wiring `o_time_update` to `timeOffset` is a subtract, not an assign.** The target is `time = refTime +
  timeOffset` in `PulseTableSoc.scala:145`; XCOM hands over an absolute time, so the offset is that value
  minus the current `refTime`. See [XcomBringup](XcomBringup.md) for the H3 milestone.

By default the link is also **looped back in fabric** (`o_xcom_{clk,data}` tied to `i_xcom_{clk,data}`,
which requires `NCH = 1`) rather than brought out to PMOD pins — no pins, no cable, no signal integrity in
the loop.

## Configuration

| Knob | Default | Meaning |
|---|---|---|
| `Xcom(nch)` | 2 | receive channels — one per board in the mesh; 1 for point-to-point or loopback |
| `RISCQ_WITH_XCOM` | see note | instantiate XCOM beside the SoC |
| `RISCQ_XCOM_LOOPBACK` | 1 | tie Tx back to Rx in fabric; 0 brings the link out to PMOD pins |
| `RISCQ_XCOM_NCH` | 1 | receive channels in the block design |
| `RISCQ_XCOM_BASEADDR` | `0x9000_0000` | AXI-Lite base on the SmartConnect |
| `RiscvSoc(withAccel)` | `false` | add the accelerator socket and its `accelIn` port |

> **Note on the XCOM default.** `inc/config.tcl` currently sets `WITH_XCOM 1`, which contradicts the
> OFF-by-default intent stated two lines above it in the same file. See the review note on the open PR.

The `SYNC` and `DEBUG` generics are pinned to 1 in both the blackbox and the block design.

## Latency

Not characterized on hardware. In `XcomSim`, with both boards on one simulation clock, a 32-bit network
send arrived intact in **91 core clocks** (40 strobe edges). That is a single-clock-domain figure and says
nothing about a real cable.

## Verification

Everything proven so far is proven **in simulation**, plus standalone synthesis. Two caveats that are easy
to over-read, both carried from [XcomBringup](XcomBringup.md):

- **Both simulated "boards" share one clock.** `XcomSim`'s mesh drives all three of each instance's clock
  domains from the same simulation clock and wires the two instances together inside it. The zero-skew
  `QRST_SYNC` result is real, but it is a zero-skew measurement between two things on the same clock.
  Nothing about independent clock domains, pins, cables or signal integrity has been tested.
- **The time-counter commit is verified at XCOM's output pin, not inside RISC-Q.** `XcomSim` checks that
  `o_time_update` pulses with the right data; that signal is not connected to `PulseTableSoc`'s
  `timeOffset`.

```bash
mill runMain riscq.soc.sim.XcomSim          # 2-node mesh: send, QRST_SYNC skew, QCTRL time_update
mill runMain riscq.soc.sim.XcomMemMapSim    # CPU A -> CPU B across the link, over MMIO
mill runMain riscq.soc.sim.AccelLinkSim     # the socket standalone: blocking read, consume-on-read
mill runMain riscq.soc.sim.AccelInSocSim    # the socket inside a core control block
mill runMain riscq.soc.sim.QickComSim       # the superseded PMOD link, kept for comparison
```

`riscq.soc.comm.GenCommStats` emits three standalone control blocks for out-of-context resource and timing
runs — `CtrlBase` (time registers only), `CtrlAccel`, and `CtrlXcom` (XCOM's command port lifted to
top-level IO, since the IP is measured separately). Subtracting `CtrlBase` isolates each contributor:

```bash
mill runMain riscq.soc.comm.GenCommStats build/comm-stats/rtl
```

Post-route, out-of-context, 500 MHz core clock: the XCOM IP is **566 LUT / 1,495 FF** with +0.341 ns
setup slack; `XcomMemMap` adds **+29 LUT / +72 FF** and `AccelResultSink` **+4 LUT / +33 FF**. Comm module
total is 595 LUT / 1,567 FF — about 0.14% / 0.18% of the ZCU216 device.

## Related

- [XcomBringup](XcomBringup.md) — build a bitstream with the link, test it on the board, known traps.
- [VivadoSynthesisNotes](VivadoSynthesisNotes.md) — the first real Vivado run, per-submodule numbers.
- [RiscvSoc](RiscvSoc.md) — instantiates `AccelResultSink` behind `withAccel`.
- [MemMapFiber](MemMapFiber.md) — the register-block fabric `XcomMemMap` contributes to.
- [ReadoutResultLink](ReadoutResultLink.md) — the idempotent readout sink this socket deliberately diverges from.
- [ControlMemMaps](ControlMemMaps.md) — the core-local control window these addresses live in.
- [PulseTableSoc](PulseTableSoc.md) — owner of the `timeOffset` register XCOM's time update targets.
