package riscq.soc.qick.sim

import spinal.core._
import spinal.core.sim._
import spinal.lib.misc.Elf
import spinal.lib.sim.SparseMemory
import spinal.lib.bus.amba4.axi.sim.Axi4Master
import spinal.lib.bus.amba4.axilite.AxiLite4
import riscq.soc.PulseTableSoc
import riscq.soc.qick.QickGenParams

import java.io.{File, PrintWriter}
import java.nio.{ByteBuffer, ByteOrder}
import java.nio.file.Files

/**
 * [[QickCpuSim]] for a many-gen core (PulseTableSoc.qickGenNum) with the shared envelope stream (qickSharedEnv):
 * the RISC-V core runs the ELF, every gen goes through its own WaveWordBridge -> axis_cdcsync_v1 -> sg_translator
 * -> axis_signal_gen_v6 (EMULATOR = 1 models, as QickCpuSim), and every gen's samples are logged.
 *
 * Boot follows board-bringup/bringup.py with a shared FIFO: hold the core; per gen, START_ADDR = 0 and WE = 1 on
 * that gen only, stream its words into the one qickEnv_s0_axis, WE = 0; release.
 *
 * Env: RISCQ_ELF (program), RISCQ_OUT (output dir), RISCQ_GEN_NUM (drive gens, default 3), RISCQ_ENV_N (envelope
 *      table log2 depth, default 11), RISCQ_ENV_<k> (optional <prog>_gen<k>.env for gen channel k = 0, 1, 3 ..),
 *      RISCQ_CYCLES (dsp cycles to log after the release, default 4000), RISCQ_STATUS_ADDR (optional: the program's
 *      __rq_status, read back at the end; 0xD04E.... = done).
 * Output: dac_out_ch<k>.csv per gen channel k: cycle (genClk cycles since the release), valid (m_axis_tvalid: the gen
 *      is playing), then s0..s15 (m_axis_tdata, what the DAC is fed; gen_v6 drives 0 while idle), one row per genClk
 *      cycle for every gen, idle or not; status.txt: each gen's bridge flags (and the program status).
 * Run: cd risc-q && RISCQ_ELF=... RISCQ_OUT=... mill runMain riscq.soc.qick.sim.QickMultiGenSim
 */
object QickMultiGenSim extends App {
  val fw        = new File("../firmware/ip").getCanonicalPath
  val models    = new File("../emulator/models").getCanonicalPath
  val memOffset = 0x80000000L
  val elfFile   = new File(sys.env("RISCQ_ELF"))
  val outDir    = new File(sys.env("RISCQ_OUT"))
  val genNum    = sys.env.getOrElse("RISCQ_GEN_NUM", "3").toInt
  val envN      = sys.env.getOrElse("RISCQ_ENV_N", "11").toInt
  val postCycles = sys.env.getOrElse("RISCQ_CYCLES", "4000").toInt
  // gen channel of drive j (the demod keeps channel 2): 0, 1, 3, 4, ..
  val genCh     = List.tabulate(genNum)(j => if (j < 2) j else j + 1)
  val envFiles  = genCh.map(k => sys.env.get(s"RISCQ_ENV_$k").map(new File(_)))
  outDir.mkdirs()

  val rtl = Seq(
    s"$fw/axis_cdcsync_v1/src/axis_cdcsync_v1.sv", s"$fw/axis_cdcsync_v1/src/cdcsync.sv",
    s"$fw/axis_signal_gen_v6/src/axis_signal_gen_v6.v", s"$fw/axis_signal_gen_v6/src/signal_gen_top.v",
    s"$fw/axis_signal_gen_v6/src/signal_gen.v", s"$fw/axis_signal_gen_v6/src/ctrl_sg_v6.sv",
    s"$fw/axis_signal_gen_v6/src/latency_reg.v", s"$fw/axis_signal_gen_v6/src/verilog/axi_slv_sg_v6_sv.sv",
    s"$fw/axis_signal_gen_v6/src/verilog/data_writer_sv.sv", s"$fw/axis_signal_gen_v6/src/verilog/synchronizer_n_sv.sv",
    s"$fw/qick_sg_translator/src/sg_translator.v",
    s"$models/bram_dp/bram_dp_behav.sv", s"$models/fifo/fifo_behav.sv", s"$models/dds_model/src/dds_behavioral_model.sv"
  ) ++ new File(s"$fw/axis_dyn_readout_v1/src/fifo/verilog").listFiles.map(_.getPath).filter(_.endsWith(".sv"))

  // Verilator: --x-initial 0 as QickCpuSim (under Vivado xsim, X-initialised state keeps the gens silent)
  val cfg = rtl.foldLeft(SimConfig.addSimulatorFlag("-Wno-fatal").addSimulatorFlag("-Wno-MULTIDRIVEN")
    .addSimulatorFlag("--x-initial 0").addSimulatorFlag("-Wno-lint"))((c, f) => c.addRtl(f))

  cfg.compile {
    val dacs = List(14, 1, 0, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 15)
    val soc = PulseTableSoc(1, List.tabulate(genNum)(j => (0, j) -> dacs(j)).toMap, Map(0 -> 8),
      qickGen = Some(QickGenParams(emulator = true, envN = envN)), qickGenNum = genNum, qickSharedEnv = true)
    soc
  }.doSim("qickMultiGen", seed = 42) { dut =>
    val hostCd = dut.clockDomain
    val dspCd  = dut.dspCd
    val genCd  = dut.genCd
    val env    = dut.qickEnvPort.port
    dut.io.axi.ar.valid #= false; dut.io.axi.aw.valid #= false; dut.io.axi.w.valid #= false
    dut.io.axi.r.ready #= false;  dut.io.axi.b.ready #= false
    for (a <- dut.io.adc) { a.valid #= true; a.payload #= 0 }
    for (d <- dut.io.dac) d.ready #= true
    for (p <- dut.qickRegPorts) {
      p.aw.valid #= false; p.w.valid #= false; p.ar.valid #= false
      p.b.ready #= true;   p.r.ready #= true
      p.aw.payload.addr #= 0; p.aw.payload.prot #= 0
      p.ar.payload.addr #= 0; p.ar.payload.prot #= 0
      p.w.payload.data #= 0;  p.w.payload.strb #= 0xF
    }
    env.valid #= false; env.payload #= 0
    for (s <- dut.qickSamplePorts) s.ready #= true
    hostCd.forkStimulus(10000)      // 100 MHz
    dspCd.forkStimulus(2000)        // 500 MHz
    genCd.forkStimulus(2000)        // 500 MHz, asynchronous to dsp as on the board (RFDC clk_dac0)
    SimTimeout(sys.env.getOrElse("RISCQ_TIMEOUT_PS", "80000000000").toLong)

    def genWrite(p: AxiLite4, addr: Int, data: Long): Unit = {
      p.aw.payload.addr #= addr; p.w.payload.data #= data
      p.aw.valid #= true; p.w.valid #= true
      var awDone, wDone, bDone = false
      while (!(awDone && wDone && bDone)) {
        hostCd.waitSampling()
        if (p.aw.valid.toBoolean && p.aw.ready.toBoolean) { awDone = true; p.aw.valid #= false }
        if (p.w.valid.toBoolean && p.w.ready.toBoolean)   { wDone = true;  p.w.valid #= false }
        if (p.b.valid.toBoolean) bDone = true
      }
    }
    // the shared stream: WE on this gen only, so only it takes the words
    def loadEnvelope(j: Int, f: File): Unit = {
      val p = dut.qickRegPorts(j)
      val b = ByteBuffer.wrap(Files.readAllBytes(f.toPath)).order(ByteOrder.LITTLE_ENDIAN).asIntBuffer
      genWrite(p, 0x00, 0)          // START_ADDR
      genWrite(p, 0x04, 1)          // WE
      hostCd.waitSampling(20)
      for (i <- 0 until b.limit()) {
        env.payload #= b.get(i).toLong & 0xFFFFFFFFL
        env.valid #= true
        hostCd.waitSamplingWhere(env.ready.toBoolean)
      }
      env.valid #= false
      hostCd.waitSampling(20)
      genWrite(p, 0x04, 0)
      println(s"[QickMultiGenSim] ${b.limit()} envelope words from ${f.getName} into gen channel ${genCh(j)}")
    }

    var genCyc = 0L
    var logging = false
    val logs = genCh.map(k => new PrintWriter(new File(outDir, s"dac_out_ch$k.csv")))
    logs.foreach(_.println("cycle,valid," + (0 until 16).map(k => s"s$k").mkString(",")))
    genCd.onSamplings {
      if (logging) {
        genCyc += 1
        for ((s, j) <- dut.qickSamplePorts.zipWithIndex) {
          val v = s.payload.toBigInt
          val lanes = (0 until 16).map { k => val x = ((v >> (16 * k)) & 0xFFFF).toInt; if (x >= 32768) x - 65536 else x }
          logs(j).println(s"$genCyc,${if (s.valid.toBoolean) 1 else 0}," + lanes.mkString(","))
        }
      }
    }

    // the QICK IP resets synchronously: hold reset over running clocks, as proc_sys_reset does on the board
    hostCd.waitSampling(4)
    hostCd.assertReset(); genCd.assertReset()
    hostCd.waitRisingEdge(16)
    hostCd.deassertReset(); genCd.deassertReset()

    val image = SparseMemory(seed = 0)
    new Elf(elfFile, 32).load(image, 0)
    hostCd.waitSampling(40)
    val axi = Axi4Master(dut.io.axi, hostCd)
    def leBytes(v: Long): List[Byte] = List.tabulate(4)(i => ((v >> (8 * i)) & 0xFF).toByte)
    def hostRead(off: Int): Long =
      axi.read(BigInt(dut.map.hostCtrlBase) + off, 4).zipWithIndex.map { case (b, i) => (b.toLong & 0xFF) << (8 * i) }.sum
    def hostReset(on: Boolean): Unit = axi.write(BigInt(dut.map.hostCtrlBase), leBytes(if (on) 1 else 0))
    hostReset(true)
    for ((f, j) <- envFiles.zipWithIndex; file <- f) loadEnvelope(j, file)
    val progWords = (Files.size(elfFile.toPath.resolveSibling(elfFile.getName.stripSuffix(".elf") + ".bin")) + 3) / 4
    for (i <- 0L until progWords)
      axi.write(BigInt(dut.map.coreMemOffset(0)) + i * 4, leBytes(image.readInt(memOffset + 4 * i).toLong & 0xFFFFFFFFL))
    logging = true
    hostReset(false)
    dspCd.waitSampling(postCycles)
    logs.foreach { l => l.flush(); l.close() }
    // bridge sticky flags: 10 gens per host word (0x48, 0x50), bit 0 dropOut, 1 dropSched, 2 late
    val st = hostRead(0x48) | (hostRead(0x50) << 30)
    val out = new PrintWriter(new File(outDir, "status.txt"))
    for ((k, j) <- genCh.zipWithIndex) {
      val f = (st >> (3 * j)) & 7
      val line = f"gen channel $k: dropOut=${f & 1} dropSched=${(f >> 1) & 1} late=${(f >> 2) & 1}"
      println(s"[QickMultiGenSim] $line"); out.println(line)
    }
    // the program's status word (RISCQ_STATUS_ADDR = its __rq_status, from the ELF): 0xD04E.... once it is done
    for (a <- sys.env.get("RISCQ_STATUS_ADDR")) {
      val off = java.lang.Long.parseLong(a.stripPrefix("0x"), 16) - memOffset
      val v = axi.read(BigInt(dut.map.coreMemOffset(0)) + off, 4).zipWithIndex.map { case (b, i) => (b.toLong & 0xFF) << (8 * i) }.sum
      val l = f"program status 0x$v%08x"
      println(s"[QickMultiGenSim] $l"); out.println(l)
    }
    out.close()
    println(s"[QickMultiGenSim] logged $genCyc gen cycles to ${outDir.getPath}")
    simSuccess()
  }
}
