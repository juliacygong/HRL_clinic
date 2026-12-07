# WaveWordBridge — RfCmd register writes → QICK's 168-bit wave word, released on time

**Source:** `src/riscq/soc/rf/WaveWordBridge.scala` · **Package:** `riscq.soc.rf` · **Type:** `Component`

The adapter that lets a RISC-V core drive a **QICK `axis_signal_gen_v6`** generator. It collects pulse
fields from the posted [RfCmd](RfLink.md) write stream, packs them into QICK's 168-bit signal-generator
command word, and releases that word at the scheduled cycle through a
[TimedQueue](../dsp/TimedQueue.md) — so the CPU schedules by absolute time and the hardware hits the
cycle. It also carries an independent 1-bit readout trigger on the same timing discipline.

This is the bridge between RISC-Q's own control path and QICK's generator IP; it is what makes
"RISC-Q driving QICK DSP" possible without reimplementing `sg_translator`.

## Role in the system

```
  CPU sw ──▶ RfLinkBridge ──Flow(RfCmd)── linkPipe ──▶ demux ──▶ WaveWordBridge
                                                                      │
   mode A (default): cmd registers ──┐                                │
   mode B (withParamPort):           ├─▶ pack 168 bits ─▶ TimedQueue ─┤ release at
     PulseParamBuffer ─Flow(WaveFields)┘      + conf      (lead)      │ startTime − lead
                                                                      ▼
                                                            StreamFifo (waveBufDepth)
                                                                      │
                                                   Stream(168b) ──▶ sg_translator ──▶ SGv6 ──▶ DAC
                                                                      │
                                      independent TimedQueue ──▶ io.trig (held `width` cycles)
```

It sits at the DSP end of the posted link, in the same position
[PulseParamBuffer](PulseParamBuffer.md) occupies for RISC-Q's native generators —
`riscq.soc.qick.QickGen` instantiates it (`QickGen.scala:210`) to drive the QICK gen instead.

## Two input modes

The bridge can take its pulse fields from either side, which is the main thing to understand about it.

**Mode A — cmd registers (default).** Each field has its own byte address in the RF window; a write
latches it, and a write to `fireAddr` enqueues the currently-latched set at the latched `startTime`.
Order matters and is guaranteed by the single posted path: write the fields, then fire.

| Addr | Field | Width |
|---|---|---|
| `0x00` | `freq` | 32 |
| `0x04` | `phase` | 32 |
| `0x08` | `env` (envelope address) | 24 |
| `0x0c` | `gain` | 32 |
| `0x10` | `nsamp` (length) | 32 |
| `0x14` | `conf` | 16 |
| `0x18` | `startTime` | `timeWidth` |
| `0x1c` | **fire** — enqueue the latched fields | — |
| `0x20` | `trigTime` | `timeWidth` |
| `0x24` | `width` (trigger hold) | `widthBits` |
| `0x28` | **fireTrig** — enqueue a trigger | — |

**Mode B — `withParamPort`.** The pulse fields arrive already decoded on `io.params`, a
`Flow(WaveFields)` driven by an upstream register file — in practice a
[PulseParamBuffer](PulseParamBuffer.md)'s fire. Each beat is packed with the current `conf` and queued at
its own `startTime`, and **the cmd-side fire is disabled**: `io.cmd` then only writes `conf` and the two
trigger registers. This is the mode that lets the existing pulse-table machinery feed a QICK generator
without duplicating the table.

## The 168-bit word

Packed identically in both modes — `conf` always comes from the register, never from `io.params`:

```
  [167:152] conf (16)  │ [151:120] length/nsamp (32) │ [119:88] gain (32)
  [ 87: 64] env  (24)  │ [  63: 32] phase        (32) │ [ 31: 0] freq (32)
```

## Behaviour & contracts

- **Timed release, not immediate.** A fired word leaves the `TimedQueue` when `time == startTime −
  leadTime`, so the generator's own pipeline delay is absorbed and the pulse starts at `startTime`. The
  trigger has its own queue and its own `leadTrig`.
- **Released words wait rather than vanish.** A `StreamFifo(waveBufDepth, latency = 0)` sits between the
  queue and `io.wave`, so a word released while the generator is busy (`io.wave.ready` low) queues
  instead of being lost. **Latency is zero when the buffer is empty** — if `ready` is high the word passes
  straight through on its release cycle, so on-time pulses are still exactly on time.
- **Three sticky flags report what can still go wrong.** Each stays set until its `io.clear` bit is
  pulsed, and an event in the same cycle as a clear wins, so no event is ever missed:

  | Flag | `clear` bit | Meaning |
  |---|---|---|
  | `dropOut` | 0 | a released word was lost — the output buffer was full |
  | `dropSched` | 1 | a fire was lost — the `TimedQueue` was full (too many pulses scheduled) |
  | `late` | 2 | a word could not leave on its release cycle, and went out late |

- **The trigger is a counter, not a queue entry.** On release, `trig` rises and loads `width`; the counter
  decrements each cycle and `trig` falls when it reaches 1 — so a trigger is held `width` cycles.
- **No back-pressure upstream.** `io.cmd` and `io.params` are `Flow`s. Over-scheduling is reported through
  `dropSched`, not prevented.

## Latency

Release is `leadTime` cycles before `startTime` (parameter default **8**; `WaveWordBridgeGen` and the
formal runs use **32**, the `gen_v6` accept → first `m_axis_tvalid` latency). Scheduling capacity is
`depth + 1` pulses — the FIFO plus the registered head stage — so the default `depth = 8` holds 9.

## Configuration

`WaveWordBridgeParams`:

| Knob | Default | Meaning |
|---|---|---|
| `addrWidth` | 16 | `RfCmd` address width |
| `timeWidth` | 32 | batch time-counter width |
| `depth` | 8 | `TimedQueue` depth — holds `depth + 1` scheduled pulses |
| `waveBufDepth` | 4 | output buffer depth (released words awaiting `ready`) |
| `leadTime` | 8 | cycles a pulse is released early |
| `leadTrig` | 8 | cycles a trigger is released early |
| `widthBits` | 16 | trigger hold counter — max hold `2^widthBits − 1` cycles |
| `withParamPort` | `false` | take pulse fields from `io.params` instead of the cmd registers |
| `confInit` | 0 | reset value of `conf` |

Field and trigger byte addresses are parameters too (see the table above for defaults).

## Verification

Two independent efforts, and **they cover different versions of the bridge** — worth knowing before
reading the formal results as current.

### Simulation (current RTL)

```bash
mill runMain riscq.soc.rf.sim.WaveWordBridgeSim      # the bridge standalone
mill runMain riscq.soc.rf.sim.WaveWordBridgeGenSim   # bridge + QICK gen_v6
```

### Formal — SymbiYosys (`verification/bridge_formal/`)

A 204-line write-up with solver-written evidence and rendered waveforms; see
[its README](../../../verification/bridge_formal/README.md). Run at `leadTime = 32`, against Verilog
emitted by `riscq.soc.rf.WaveWordBridgeGen`.

> ⚠️ **The formal suite ran against the pre-buffer bridge.** `verification/bridge_formal/WaveWordBridge.v`
> has no `io_dropOut` / `io_dropSched` / `io_late` / `io_clear` ports — it predates the output buffer and
> sticky flags added in `a6ebd303`. Its **P7 FAIL is precisely what that buffer addresses**, and P6's
> "silently dropped" is now reported through `dropSched`. The suite has **not** been re-run against the
> current RTL, so treat P7/P6 as the motivation for the buffer rather than as open defects — and treat
> the buffer as sim-verified, not formally verified.

**Proven (all PASS):** each word released exactly at `startTime − 32`, never early or late (P1); every
word out exactly once, in fire order, all 168 bits unchanged (P5); reset with words pending leaves nothing
stale (P8); and end-to-end through `sg_translator`, SGv6 decodes exactly the CPU's values with reserved
bits zero (TR).

**Measured limits** — the obligations this places on software:

| Must be guaranteed by the user | Measured consequence of breaking it |
|---|---|
| fire **≥ 35 cycles (70 ns)** before `startTime` | margin 2/1/0 → 1/2/3 cycles late (P2) |
| `startTime`s in **increasing order** | later-fired-but-due-earlier word blocks head-of-line (P3) |
| `startTime`s **≥ 2 cycles apart** | gap 1 → 2 late; gap 0 → 3–4 late (P4) |
| at most **9 words** pending | 10th fire dropped — now flagged via `dropSched` (P6) |
| `3 ≤ nsamp < 2^16`, env address `< 2^16`, gain signed 16-bit | silently truncated to SGv6's field widths; `nsamp = 0` plays ~65536 cycles (B4, TR-trunc) |

**Still open, and not fixed by the buffer:** out-of-range field values are truncated with no error
raised — `nsamp = 65536` becomes 0, which SGv6 plays as ~65536 cycles. Clamping, rejecting or flagging
these is listed as an item for the controller team.

## Related

- [RfLink](RfLink.md) — the `RfCmd` bundle, the pipe, and the address demux feeding `io.cmd`.
- [RfLinkBridge](RfLinkBridge.md) — the core-side head of the posted path.
- [PulseParamBuffer](PulseParamBuffer.md) — drives `io.params` in `withParamPort` mode.
- [TimedQueue](../dsp/TimedQueue.md) — the lead-time scheduled release both queues use.
- [ARCH](ARCH.md) — the posted-link architecture and the lead-time contract that makes it sound.
- [XcomBringup](XcomBringup.md) · [Xcom](Xcom.md) — the comm module this branch pairs the bridge with.
- `verification/bridge_formal/README.md` — the full formal write-up, evidence and waveforms.
