package riscq.soc.sim

import spinal.core._
import spinal.core.sim._
import spinal.lib.misc.Elf
import spinal.lib.sim.SparseMemory
import riscq.riscv.RiscqParam
import riscq.riscv.execute.LsuPlugin
import riscq.riscv.test.RiscqProbe
import riscq.soc.fabric.DataCacheParam

import java.io.File
import scala.collection.mutable

/**
 * Cycle-count benchmark for the optional L1 [[riscq.soc.fabric.DataCache]]: runs the same firmware
 * kernels on the fabric-wired core ([[RamOnFabricDut]] — core + `tilelink.fabric` + a real RTL RAM at
 * `0x80000000`) with the cache off and at several geometries, and prints a comparison table.
 *
 * Firmware: `src/riscq/soc/sim/sw/bench/{rb,stream,chase}.elf` (sources + `build.sh` beside them).
 * The measurement window is the commit of `_kstart` to the commit of `_done`, so image load, `.bss`
 * zeroing and per-kernel setup are excluded — only the kernel itself is timed.
 *
 *   rb      randomized-benchmarking sequence generation (the stretch-goal workload): LFSR → random
 *           Clifford → compose through the 24×24 group table → emit. Small hot table, random index.
 *   stream  sequential sum over 4 KiB — spatial locality, no reuse.
 *   chase   pointer chase over a shuffled 1024-word permutation — no locality (the adversarial case).
 *
 * Usage:
 *   ./runsim.sh runMain riscq.soc.sim.DCacheBenchSim              # all kernels, all geometries
 *   ./runsim.sh runMain riscq.soc.sim.DCacheBenchSim rb           # just one kernel
 */
object DCacheBenchSim extends App {
  val swDir     = "src/riscq/soc/sim/sw/bench"
  val memBase   = 0x80000000L
  val memDepth  = 16384              // 64 KiB — matches bench.ld (stack top at +64 KiB)
  val memOutReg = true
  val timeout   = 2000000

  val allKernels = Seq("rb", "stream", "chase", "patch")
  val kernels    = if (args.nonEmpty) args.toSeq else allKernels

  /** (label, geometry) — `None` is the current cacheless design. */
  val configs: Seq[(String, Option[DataCacheParam])] = Seq(
    "cacheless"      -> None,
    // "1c" = 1-cycle hit (registeredHit = false, fails timing at 500 MHz); "2c" = registered hit (board build)
    "256x1-1c (1 KiB)" -> Some(DataCacheParam(sets = 256, wordsPerLine = 1, cacheableBase = memBase, cacheableSize = memDepth * 4L, registeredHit = false)),
    "256x1-2c (1 KiB)" -> Some(DataCacheParam(sets = 256, wordsPerLine = 1, cacheableBase = memBase, cacheableSize = memDepth * 4L, speculativeRefill = false)),
    // "2s" = registered hit + speculative refill (miss issued at accept, in parallel with the lookup)
    "256x1-2s (1 KiB)" -> Some(DataCacheParam(sets = 256, wordsPerLine = 1, cacheableBase = memBase, cacheableSize = memDepth * 4L)),
    "64x4-2s (1 KiB)"  -> Some(DataCacheParam(sets = 64,  wordsPerLine = 4, cacheableBase = memBase, cacheableSize = memDepth * 4L)),
    "256x4-2s (4 KiB)" -> Some(DataCacheParam(sets = 256, wordsPerLine = 4, cacheableBase = memBase, cacheableSize = memDepth * 4L))
  ).filter { case (l, _) => sys.env.get("RISCQ_BENCH_CFG").forall(f => f.split(",").exists(x => l.startsWith(x))) }

  // Match the deployed core: PulseTableSoc builds its cores with `fetchLatency = 4` (the fetch must
  // cover the fabric+RAM read latency to sustain IPC 1). The RiscqParam default of 1 leaves the core
  // fetch-starved, which masks any data-side effect — the first version of this bench measured that
  // instead of the cache.
  val param = RiscqParam(fetchLatency = 4)

  case class Result(cycles: Long, instrs: Long, hits: BigInt, misses: BigInt,
                    bypasses: BigInt, fillWords: BigInt, busy: BigInt, accesses: BigInt,
                    lsuStall: Long, lsuAccesses: Long, checksum: BigInt)
  val results = mutable.LinkedHashMap[(String, String), Result]()

  for ((label, cfg) <- configs) {
    println(s"\n[DCacheBenchSim] compiling DUT: $label")
    val compiled = RamOnFabricSim.simConfig
      .compile(RamOnFabricDut(param.plugins(), memDepth, memOutReg, cfg))

    for (k <- kernels) {
      val elfFile = new File(s"$swDir/$k.elf")
      require(elfFile.exists(), s"missing $elfFile — run $swDir/build.sh")
      compiled.doSim(s"$k-${label.takeWhile(_ != ' ')}", seed = 42) { dut =>
        dut.clockDomain.forkStimulus(10)

        val image = SparseMemory(seed = 0)
        val elf   = new Elf(elfFile, param.xlen)
        elf.load(image, 0)
        for (i <- 0 until memDepth) {
          dut.ram.mem.setBigInt(i, BigInt(image.readInt(memBase + 4L * i).toLong & 0xFFFFFFFFL))
        }

        val mask    = 0xFFFFFFFFL
        val kstart  = elf.getELFSymbol("_kstart").st_value & mask
        val doneSym = elf.getELFSymbol("_done").st_value & mask
        val bssLo   = elf.getELFSymbol("_bss_start").st_value & mask
        val bssHi   = elf.getELFSymbol("_bss_end").st_value & mask
        // Everything a kernel produces lives in .bss; its checksum must be identical in every
        // configuration — a cache that returns one wrong word shows up here.
        def outputChecksum(): BigInt = {
          var sum = BigInt(0)
          var a   = bssLo
          while (a < bssHi) { sum = (sum + dut.ram.mem.getBigInt(((a - memBase) / 4).toInt)) & ((BigInt(1) << 64) - 1); a += 4 }
          sum
        }

        // Measure the CPU-visible memory stall at the LSU's own bus — the identical point in both
        // the cached and cacheless DUTs, so the two are directly comparable. `dBus` is simPublic.
        val dBus = dut.riscqFiber.riscq.host[LsuPlugin].logic.dBus
        var cycles      = 0L
        var lsuStall    = 0L      // cycles with an access outstanding (cmd accepted, rsp not back)
        var lsuAccesses = 0L
        var outstanding = false
        dut.clockDomain.onSamplings {
          cycles += 1
          val v    = dBus.cmd.valid.toBoolean
          val r    = dBus.cmd.ready.toBoolean
          // A cycle counts as a memory stall if an access is in flight OR the LSU is presenting a
          // command the slave will not take yet — the latter is real CPU time too (the posted-store
          // shim holds reads until its buffer drains; the cache holds commands during a line fill),
          // and leaving it out makes a slower design look faster.
          if (outstanding || (v && !r)) lsuStall += 1
          if (dBus.rsp.valid.toBoolean) outstanding = false
          if (v && r) { outstanding = true; lsuAccesses += 1 }
        }

        // counters are free-running from reset (crt0's .bss zeroing and setup() run first), so the
        // measurement window subtracts a snapshot taken at _kstart
        val c = dut.riscqFiber.dataCache
        def snap(): Seq[BigInt] = c.map(d => Seq(d.perf.hits, d.perf.misses, d.perf.bypasses,
          d.perf.fillWords, d.perf.busyCycles, d.perf.accesses).map(_.toBigInt)).getOrElse(Seq.fill(6)(BigInt(0)))

        var startCycle = -1L
        var startInstr = 0L
        var instrs     = 0L
        var startStall = 0L
        var startAcc   = 0L
        var base       = Seq.fill(6)(BigInt(0))
        val probe = new RiscqProbe(dut.riscqFiber.riscq, param, kb = None)
        probe.commitsCallbacks += { (_, pc) =>
          instrs += 1
          if (pc == kstart && startCycle < 0) { startCycle = cycles; startInstr = instrs; base = snap(); startStall = lsuStall; startAcc = lsuAccesses }
          if (pc == doneSym && startCycle >= 0) {
            val d = snap().zip(base).map { case (now, b) => now - b }
            results((k, label)) = Result(
              cycles  = cycles - startCycle,
              instrs  = instrs - startInstr,
              hits = d(0), misses = d(1), bypasses = d(2), fillWords = d(3), busy = d(4), accesses = d(5),
              lsuStall = lsuStall - startStall, lsuAccesses = lsuAccesses - startAcc, checksum = 0)
            // let the last posted stores drain into the RAM before checksumming it
            delayed(400) {
              results((k, label)) = results((k, label)).copy(checksum = outputChecksum())
              simSuccess()
            }
          }
        }

        dut.clockDomain.waitSampling(timeout)
        simFailure(s"timeout: $k never reached _done")
      }
    }
  }

  // ── report ──
  println("\n" + "=" * 96)
  println("[DCacheBenchSim] kernel cycles (_kstart → _done), lower is better")
  println("=" * 96)
  for (k <- kernels) {
    val base = results.get((k, "cacheless")).map(_.cycles)
    println("\n  " + "%-8s   %-16s %9s %9s %6s %9s %7s %7s %10s %9s %9s".format(
      k, "config", "cycles", "vs base", "IPC", "hit rate", "hits", "misses", "LSU access", "mem stall", "cyc/acc"))
    for ((label, _) <- configs) {
      results.get((k, label)).foreach { r =>
        val speed   = base.map(b => f"${b.toDouble / r.cycles}%.2fx").getOrElse("-")
        val ipc     = f"${r.instrs.toDouble / r.cycles}%.3f"
        val lookups = r.hits + r.misses
        val hitPct  = if (lookups > 0) f"${r.hits.toDouble * 100 / lookups.toDouble}%.1f%%" else "-"
        val perAcc = if (r.lsuAccesses > 0) f"${r.lsuStall.toDouble / r.lsuAccesses}%.2f" else "-"
        println(f"           $label%-16s ${r.cycles}%9d ${speed}%9s ${ipc}%6s ${hitPct}%9s " +
                f"${r.hits}%7d ${r.misses}%7d ${r.lsuAccesses}%10d ${r.lsuStall}%9d ${perAcc}%9s")
      }
    }
  }
  // ── correctness: every configuration must produce byte-identical kernel output ──
  println()
  var mismatches = 0
  for (k <- kernels) {
    val golden = results.get((k, "cacheless")).map(_.checksum)
    for ((label, _) <- configs; r <- results.get((k, label))) {
      golden.foreach { g =>
        if (r.checksum != g) {
          mismatches += 1
          println(f"[DCacheBenchSim] OUTPUT MISMATCH  $k%-8s $label%-16s checksum ${r.checksum}%x != cacheless ${g}%x")
        }
      }
    }
    println(f"[DCacheBenchSim] $k%-8s output checksum 0x${golden.getOrElse(BigInt(0))}%x — identical in all ${configs.size} configurations" +
      (if (mismatches == 0) "" else "  <-- SEE MISMATCHES ABOVE"))
  }
  println("=" * 96)
  if (mismatches > 0) sys.exit(1)
}
