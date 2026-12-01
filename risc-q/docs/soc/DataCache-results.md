# DataCache — board results (ZCU216, Dec 2026)

Results for the optional L1 data cache ([DataCache](DataCache.md)). It was built into the full QICK
board design (`zcu216-qick-1q-2loop-s32`, dspClk 500 MHz, Vivado 2024.1) and run on a ZCU216 against
the same design built without the cache.

**Summary:** the current cache (256 sets × 1 word, 1 KiB) runs code that reuses RAM 1.34× faster. Code
with no reuse runs at the cacheless speed. All 13 QICK demo programs issue their pulses in exactly the
same number of cycles as without the cache. The DAC output is unchanged, and no pulse was late or
dropped.

## Builds

All four builds use the same design and config. They differ only in the cache.

| build | cache | hit | miss | store hit | dspClk WNS |
|---|---|---|---|---|---|
| `base` | none | — | 4 cyc (every load) | — | +0.015 ns |
| `dc256d` | 256×1, registered hit | 2 cyc | 6 cyc | holds the next access 1 cyc | +0.003 ns |
| `dc256s` | + speculative refill | 2 cyc | 4 cyc | holds the next access 1 cyc | +0.014 ns |
| **`dc256p`** (current) | + no store-hit hold, patch-byte forwarding | 2 cyc | 4 cyc | no hold | +0.002 ns |

All builds meet timing on every clock. dc256p has the thinnest dspClk margin.

- **Speculative refill** (`speculativeRefill = true`, the default): each cacheable load is sent to
  memory as soon as the cache accepts it, in parallel with the tag check. A miss takes over that read
  as its fill, so a miss costs the same 4 cycles as with no cache. A hit drops the read's response.
- **No store-hit hold** (dc256p): after a store hit, the cache updates its copy one cycle later. It no
  longer stalls the next access for that cycle. A load that reads the same word in that cycle gets the
  new bytes forwarded in (`staleRead` in the source).

## Benchmarks (board, core cycles, warm)

| kernel | what it does | base | dc256d | dc256s | **dc256p** | dc256p vs base |
|---|---|---|---|---|---|---|
| `rb` | randomized-benchmarking Clifford table lookups (reuse) | 19 967 | 14 864 | 14 867 | **14 867** | **1.34× faster** |
| `stream` | one pass over an array (no reuse) | 9 273 | 11 321 | 9 273 | **9 273** | same |
| `chase` | pointer chase (no reuse) | 13 368 | 15 416 | 13 368 | **13 368** | same |

Checksums are identical across all four builds, and every repeated run gave the same cycle count.

The `patch` kernel is sim only. It does read-modify-writes on cached words, each followed by a store
to scratch. In sim it takes 16 734 cycles with no cache, 9 324 on dc256s and 8 558 on dc256p.

## QICK demo programs (board, core cycles)

Each cell is **setup + issue**. Setup is program entry → timing origin. Issue is origin → last pulse
queued. 1 cycle = 2 ns.

| demo | base | dc256d | dc256s | **dc256p** |
|---|---|---|---|---|
| big | 284 + 2515 | 286 + 2517 | 284 + 2515 | **284 + 2515** |
| delay_s1 | 82 + 111 | 84 + 113 | 82 + 111 | **82 + 111** |
| delay_s3 | 87 + 126 | 89 + 130 | 87 + 126 | **87 + 126** |
| long | 307 + 116 | 309 + 118 | 307 + 116 | **307 + 116** |
| mpp_early | 284 + 112 | 286 + 114 | 284 + 112 | **284 + 112** |
| pulseupdate (1, 1.5, 2, 2.5, 3 µs) | 181 + 152 | 189 + 160 | 181 + 158 | **181 + 152** |
| pulseupdate 6 µs | 181 + 156 | 189 + 164 | 181 + 162 | **181 + 156** |
| waittest_delay | 89 + 91 | 91 + 93 | 89 + 91 | **89 + 91** |
| waittest_wait | 96 + 81 | 98 + 85 | 96 + 81 | **96 + 81** |

dc256p matches the cacheless build cycle for cycle in every program. Each demo ran 10 times per
build, and every run gave the same counts.

- **dc256d** was 2–8 cycles slower. The few RAM loads in these programs all miss, and a miss cost 6
  cycles instead of 4.
- **dc256s** fixed the misses. PulseUpdate stayed 6 cycles slow because it writes a virtual-Z phase
  back to a cached `__qick_wmem` word 6 times, and each store hit stalled the next access (a
  pulse-register store) by 1 cycle.
- **dc256p** removes that stall.

These programs don't speed up, because they hardly reuse RAM. Their pulse-register writes go around
the cache.

## Pulse output

- **Pulse status:** 0 of 130 runs (13 demos × 10) flagged a late or dropped pulse on each of dc256d,
  dc256s and dc256p.
- **DAC captures vs cacheless:** pulse start is within one 3.3 ns comparison sample, and |IQ|
  correlation is ≥ 0.9995 for every demo that has a pulse. The match to the QICK tProc v2 reference
  captures is unchanged, including the two known outliers. `waittest_wait` is noise only in every
  build. For dc256p, cross-correlation of the raw captures against cacheless gives a lag within
  ±1.5 ns for every demo.

## Sim verification (dc256p)

- `rv32ui-p-*` ISA suite through the cache: 25/25 at 256×1, 64×4 and 16×4, and at 256×1 with
  `RISCQ_DCACHE_NOSPEC=1` (speculation off).
- `PulseTableSocCpuSim` with the cache: PASS. The gate pulse reaches the DAC through the MMIO window.
- `DCacheBenchSim` (`rb`, `stream`, `chase`, `patch`): checksums are identical across every
  configuration. Turning off the patch-byte forwarding makes `patch` fail its checksum, so the test
  does exercise that path.

## Reproducing

| step | command |
|---|---|
| sim benchmarks | `mill runMain riscq.soc.sim.DCacheBenchSim [rb stream chase patch]`, with configs picked by `RISCQ_BENCH_CFG` (e.g. `cacheless,256x1-2s`) |
| ISA suite | `RISCQ_DCACHE=256x1 mill runMain riscq.soc.sim.RamOnFabricSim`. Add `RISCQ_DCACHE_NOSPEC=1` to turn off speculative refill |
| standalone netlists | `mill runMain riscq.soc.GenDataCacheVerilog` writes `gen/dcache/DataCache_<sets>x<wpl>.v` |
| board bitstream | the usual `vivado-scripts/riscvsoc-bd` flow with `RISCQ_DCACHE=256x1` set (read by `GenPulseTableSocJson`). Leave it unset for the cacheless design |
| board benchmarks | on the board, after `bringup.py --bit <bit>`: `python3 board-bringup/dcache_bench/bench_board.py --label <name> --out <name>.json` |
