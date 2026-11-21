# Running the RISC-Q sims natively on macOS (Apple Silicon)

`docs/TESTING.md` assumes WSL2 Ubuntu. The same testbenches run unmodified on an Apple-Silicon Mac
with a Homebrew toolchain; this page records only the deltas.

## Install

```bash
brew install openjdk@21 verilator mill lz4 riscv64-elf-gcc
```

`openjdk@21` is keg-only, so the sims are launched through `risc-q/runsim.sh`, which puts the JDK
and a Verilator shim on `PATH` and then execs `mill`:

```bash
./runsim.sh runMain riscq.riscv.sim.RvTestSim
```

## External checkouts (none of them auto-init)

| Path | What | Commit |
|---|---|---|
| `risc-q/ext/SpinalHDL` | SpinalHDL source | pinned in `risc-q/.gitmodules` (v1.14.2) |
| `risc-q/ext/rvls` | RVLS/Spike lock-step reference | pinned in `risc-q/.gitmodules` |
| `risc-q/ext/VexiiRiscv/ext/NaxSoftware` | the prebuilt `rv32ui/rv32um` ISA-test ELFs that `RvTestSim` and `RamOnFabricSim` load | `git clone --depth 1 https://github.com/SpinalHDL/NaxSoftware` |

The third one is not in `.gitmodules` at all — the sims look for ELFs under
`ext/VexiiRiscv/ext/NaxSoftware/riscv-tests/`, which is where a VexiiRiscv checkout would have put
them. Without it every ISA test reports "ELF not found" and the suite fails.

## Two Verilator-version deltas

Homebrew ships Verilator 5.054, which is newer than the version SpinalHDL 1.14.2 targets:

1. **`UNOPTPUBLIC` is now an error.** Every SpinalHDL `simPublic()` signal trips it. Handled by
   `risc-q/.toolbin/verilator`, a shim that adds `-Wno-fatal` (and the `lz4` include/lib paths the
   brew build's FST writer needs). `runsim.sh` puts `.toolbin` first on `PATH`.
2. **The legacy `WData` typedef is gone**; wide signals are now `VlWide<N>` objects. SpinalHDL's
   generated `V<Top>__spinalWrapper.cpp` still declares `WData *` and casts `(WData*)signal`, which
   no longer compiles (`cannot cast from type 'VlWide<8>' to pointer type 'uint32_t *'`) — it bites
   any DUT with a >64-bit public signal, e.g. the 256-bit DAC buses in `PulseTableSocCpuSim`.
   Patched in the local `ext/SpinalHDL` checkout
   (`sim/src/main/scala/spinal/sim/VerilatorBackend.scala`): `WData` → `uint32_t`, and wide signals
   bind through `(uint32_t*)(signal).data()`. The original is kept beside it as
   `VerilatorBackend.scala.orig`.

   Alternative if you would rather not patch SpinalHDL: install Verilator ≤ 5.03x instead. Building
   5.030 from source on macOS fails out of the box (its pregenerated lexer wants flex 2.7.3 headers
   while brew's flex is 2.6.4), so the patch above was the cheaper path.

## Status

With the above, on macOS 15 / M-series:

| Test | Result |
|---|---|
| `riscq.riscv.sim.FetchSim` | PASS |
| `riscq.riscv.sim.RvTestSim` | 43/43 |
| `riscq.soc.sim.RamOnFabricSim` | 25/25 |
| `riscq.soc.sim.PulseTableSocCpuSim` | PASS |

## Benchmark firmware

`src/riscq/soc/sim/sw/bench/build.sh` rebuilds the `DCacheBenchSim` kernels; it needs
`brew install riscv64-elf-gcc` (bottled, no source build). The ELFs are checked in, so the benchmark
runs without it.
