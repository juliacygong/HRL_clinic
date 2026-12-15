package riscq.soc

import spinal.core._
import riscq.riscv.misc.DataMemBusParam
import riscq.soc.fabric.{DataCache, DataCacheParam}

/**
 * Emit standalone Verilog for [[DataCache]] at several geometries, for area/fmax estimation outside
 * SpinalHDL (Vivado `synth_design -mode out_of_context`, or a quick Yosys `synth_xilinx` sanity check).
 *
 *   ./runsim.sh runMain riscq.soc.GenDataCacheVerilog [outDir]
 *
 * Writes `DataCache_<sets>x<wordsPerLine>.v` per geometry (default outDir: `gen/dcache`).
 * Perf counters are disabled in these builds — they are debug instrumentation, not part of the design.
 */
object GenDataCacheVerilog extends App {
  val outDir = args.headOption.getOrElse("gen/dcache")
  val p = DataMemBusParam(addressWidth = 32, dataWidth = 32)
  val geometries = Seq((64, 1), (256, 1), (64, 4), (256, 4), (512, 1))

  for ((sets, wpl) <- geometries) {
    val cp = DataCacheParam(sets = sets, wordsPerLine = wpl, withPerfCounters = false)
    val name = s"DataCache_${sets}x$wpl"
    SpinalConfig(targetDirectory = outDir, netlistFileName = s"$name.v")
      .generateVerilog(DataCache(p, cp).setDefinitionName(name))
    println(s"[GenDataCacheVerilog] $outDir/$name.v  (${cp.capacityBytes} B data, ${sets} tags)")
  }
}
