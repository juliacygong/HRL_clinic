# DataCache — optional L1 data cache on the core's DataMemBus

**Source:** [`src/riscq/soc/fabric/DataCache.scala`](../../src/riscq/soc/fabric/DataCache.scala) ·
**Package:** `riscq.soc.fabric` · **Type:** `Component` (+ `DataCacheParam`) · **Status:** experiment,
off by default

Direct-mapped, write-through L1 data cache spliced between [`LsuPlugin`](../riscv/LsuPlugin.md) and the
[`PostedStoreShim`](PostedStoreShim.md):

```
  LSU ──DataMemBus──▶ DataCache ──▶ PostedStoreShim ──▶ DataMemBusToTilelink ──▶ fabric ──▶ RAM
```

Enabled per-core by passing `dcache = Some(DataCacheParam(...))` down
[`PulseTableSoc`](PulseTableSoc.md) → [`RiscqRfWithPulseTableFiber`](RiscqRfWithPulseTableFiber.md) →
[`RiscvSoc`](RiscvSoc.md) → [`RiscqFiber`](RiscqFiber.md). `None` (the default) reproduces the previous
wiring bit-for-bit.

**Board results:** see [DataCache-results](DataCache-results.md). The board build (`dc256p`) uses
`registeredHit = true` (2-cycle hit) with `speculativeRefill = true` (4-cycle miss, the same as with no
cache). A store hit no longer stalls the next access. It matches the cacheless core cycle for cycle on
all 13 QICK demos and runs the `rb` benchmark 1.34× faster.

## Why

The LSU is blocking and single-outstanding — it halts `executeAt` until memory answers — and the load
path to the CPU RAM is **4 cycles** measured at the LSU bus (fabric `StreamPipe.FULL` a/d stages +
the BRAM/URAM read latency). Every load pays that round trip even for a word read moments earlier. A
hit answers in **1 cycle** without leaving the core.

## Policy

| | |
|---|---|
| Organisation | direct-mapped, `sets` × `wordsPerLine`; 1-cycle lookup, no way mux |
| Writes | **write-through, no-write-allocate, update-on-hit** |
| Store latency | **unchanged** — a store is forwarded downstream in its arrival cycle and still acks locally from the shim one cycle later; the cached word is patched a cycle behind, if resident |
| MMIO | only `[cacheableBase, +cacheableSize)` (the CPU RAM) is cached. Anything else — the RF window, the control block, `time`/`timeCmp`, the readout sink — is wired combinationally straight through, same cycle, same latency as before |
| Refill | critical-word-first; the request is issued in the tag-compare cycle itself, and the CPU is answered on the first returned word |
| Invalidate | on reset, or a pulse of `io.invalidate` (raise only while the core is halted) |

Write-through is what keeps the **uncached instruction fetch coherent**: main memory is never stale, so
`fence_i`, host readback and self-modifying code behave exactly as before. It also means no dirty bits,
no writeback path, no eviction logic.

## Line size: why the default is **1 word**

The usual intuition (long lines amortise a slow DRAM burst) does not transfer here. The backing store
is on-chip RAM a few cycles away and the downstream `DataMemBus` is **word-granular and
single-outstanding** — an N-word line fill is N separate round trips, not one burst. Measured on this
SoC: baseline load 4.0 cycles, hit 1.0, miss 5.0. A long line only pays off at a high hit rate, and
until the refill can burst, `wordsPerLine > 1` mostly buys prefetch for sequential code while blocking
the CPU for the whole fill.

## Measured results

`riscq.soc.sim.DCacheBenchSim` (core + fabric + real RTL RAM, `fetchLatency = 4` as in
[`PulseTableSoc`](PulseTableSoc.md)), cycles between `_kstart` and `_done`:

| kernel | cacheless | 64×1 (256 B) | 256×1 (1 KiB) | 64×4 (1 KiB) | 256×4 (4 KiB) |
|---|---|---|---|---|---|
| **rb** — randomized-benchmarking sequence gen | 16388 | 14961 (1.10×) | 13785 (1.19×) | **13074 (1.25×)** | 13074 (1.25×) |
| **stream** — sequential 4 KiB sum | 8235 | 9259 (0.89×) | 9259 (0.89×) | 9258 (0.89×) | 9258 (0.89×) |
| **chase** — shuffled pointer chase | 11307 | 12331 (0.92×) | 12331 (0.92×) | 19292 (0.59×) | 11589 (0.98×) |

Memory stall per access (same measurement point in every configuration): cacheless **4.0**, hit
**1.0**, miss **5.0**. So the cache wins exactly when

```
    hit rate  >  1 / (baseline − hit + 1)  ≈  1/4
```

…and the RB kernel sits at **93 %** with a 1 KiB cache (its hot structure is the 576-byte Clifford
composition table). Workloads with no reuse lose the one lookup cycle per miss — `stream` and `chase`
are there to keep that honest, not because they are representative of pulse-sequencer code.

## Area (indicative)

Yosys `synth_xilinx -family xcup`, `withPerfCounters = false`, counters relative to the same flow run
on the bare `Riscq` core (1683 FF / 1780 LUT):

| geometry | FF | LUT | memory | vs core |
|---|---|---|---|---|
| 64×1 (256 B) | 195 | 313 | 12 LUTRAM | +12 % FF, +18 % LUT |
| 64×4 (1 KiB) | 201 | 392 | 36 LUTRAM | +12 % FF, +22 % LUT |
| 256×1 (1 KiB) | 363 | 804 | 33 LUTRAM | +22 % FF, +45 % LUT |
| 256×4 (4 KiB) | 339 | 826 | 5 RAMB18E2 | +20 % FF, +46 % LUT |

**These are Yosys numbers, not Vivado** — treat them as ratios, not absolutes (Vivado infers block RAM
differently and the valid-bit file is `sets` flip-flops either way). Generate the netlists with
`runMain riscq.soc.GenDataCacheVerilog` and put them through
[`riscq.bench.VivadoBench`](../bench/VivadoBench.md) for real numbers.

**fmax is the open question.** The cache adds two combinational paths that did not exist: the
cacheable-window compare on `up.cmd.address` → `down.cmd.valid` (the MMIO straight-through path), and
the tag-compare → refill-request path in the lookup cycle. On a core closing at ~484 MHz in the full
SoC this must be measured before the cache can be called free.

## Verification

| test | what it covers |
|---|---|
| `RISCQ_DCACHE=1 runMain riscq.soc.sim.RamOnFabricSim` | the 25-test `rv32ui-p-*` suite through the cache (incl. store→load RAW, `lb/lh/lw/sb/sh/sw`, `fence_i`). Also run at `64x2`, `64x4`, `16x4` — 25/25 at every geometry |
| `RISCQ_DCACHE=1 runMain riscq.soc.sim.PulseTableSocCpuSim` | end-to-end on the real SoC: the CPU program schedules a gate pulse through the **RF/MMIO window** and it reaches DAC 8 — the check that the cache leaves the posted-write path alone |
| `runMain riscq.soc.sim.DCacheBenchSim` | cycle counts + a checksum of each kernel's whole output region, asserted identical across all five configurations |
| built-in sim asserts | upstream single-outstanding; never answering in the command's own cycle (the ≥1-cycle `rsp` contract [`LsuPlugin`](../riscv/LsuPlugin.md)'s registered load-shift depends on) |

## Limits / next steps

- **No coherence with the host image-load port** (`RiscvSoc.iLoad`) or the sim test tap — both write
  the RAM behind the cache. Benign today (the image loads while the core is in reset); a *runtime*
  reload needs an `io.invalidate` pulse.
- **The refill blocks the upstream bus** until the line is complete. This is what makes `64×4` lose on
  `chase`. Hit-under-fill would fix it.
- **Bursting the refill** (a Tilelink `Get` of `size > word`, or a second RAM port) is the thing that
  would make `wordsPerLine > 1` genuinely pay.
- **Speculative refill** is implemented (`speculativeRefill`, on by default with `registeredHit`).
  A hit drops the speculative read's response, and any access that needs the bus waits until that
  response has come back. On the board this costs nothing measurable on the QICK demos.
- **Direct-mapped** — two hot lines aliasing on one set thrash (visible in `chase` at 64×4).
- The **instruction** side is the other half of the story: these kernels run at IPC 0.47–0.59 with a
  perfect-world D-side, so an I-cache (or more `fetchLatency`) is a separate, probably larger, lever.

## Related

[PostedStoreShim](PostedStoreShim.md) · [RiscqFiber](RiscqFiber.md) · [RiscvSoc](RiscvSoc.md) ·
[LsuPlugin](../riscv/LsuPlugin.md) · [MemBus](../riscv/MemBus.md) · [ARCH](ARCH.md)
