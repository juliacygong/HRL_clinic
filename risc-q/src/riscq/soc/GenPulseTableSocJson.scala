package riscq.soc

import spinal.core._
import riscq.riscv.RiscqParam

/**
 * Generate `PulseTableSoc.v` from a per-build `SocParams` JSON (under `software/configs/`) — the file
 * the python `riscq.map.SocParams` also loads, so hardware and software derive their address maps from
 * one parameter set.
 *
 * Defaults to the plain-port (`vivado = false`) form the co-sim / OOC flows use. Pass `vivado` as a third
 * arg for the IP-packager / block-design form (the old `GenPulseTableSocVivado`): the
 * `X_INTERFACE_INFO`/`FREQ_HZ` attrs, the `hostClk`/`hostRst` rename, `LutInputs = 6`, plus the companion
 * `ClockInterface.v` clock-buffer wrapper.
 *
 *   mill runMain riscq.soc.GenPulseTableSocJson software/configs/sim-2q.json software/build/sim-2q/rtl
 *   mill runMain riscq.soc.GenPulseTableSocJson software/configs/zcu216-14q.json build/rtl vivado
 *
 * `qick` (with `vivado`) builds the QICK gen_v6 drive variant (`PulseTableSoc.qickGen`); its config must
 * give each gen its own DAC, e.g. software/configs/zcu216-qick-1q.json. `genFreq=<Hz>` sets the gens' DAC
 * fabric clock (QickGenParams.genFreqHz, default the config's dsp rate); it must match the BD flow's
 * RISCQ_GEN_FREQ. Optional config keys "adc_batch" (4 or 8, default 4) and "dsp_freq_hz" (default 500 MHz) set the
 * ADC lanes per dsp cycle and the dsp clock (FREQ_HZ of dspClk, QICK nsamp scaling); build-riscvsoc-bd.sh reads
 * the same keys (plus "gen_freq_hz") for the block design.
 */
object GenPulseTableSocJson extends App {
  require(args.length >= 2 && args.length <= 5,
    "usage: GenPulseTableSocJson <config.json> <targetDir> [vivado] [qick] [genFreq=<Hz>]")
  val cfg = ujson.read(scala.io.Source.fromFile(args(0)).mkString)
  val dir = args(1)
  val vivadoMode = args.drop(2).contains("vivado")
  val qickMode   = args.drop(2).contains("qick")   // QICK gen_v6 drive channels (PulseTableSoc.qickGen)
  val genFreqHz  = args.drop(2).collectFirst { case a if a.startsWith("genFreq=") => a.stripPrefix("genFreq=").toDouble }

  def int(key: String): Int = cfg(key).num.toInt
  def intOr(key: String, default: Int): Int = cfg.obj.get(key).map(_.num.toInt).getOrElse(default)
  def boolOr(key: String, default: Boolean): Boolean = cfg.obj.get(key).map(_.bool).getOrElse(default)

  // Fixed by architecture — the JSON may state them, but they are asserted, never plumbed.
  val fixed = Map("batch_size" -> 16, "data_width" -> 16, "readout_acc_width" -> 32)
  for ((key, value) <- fixed if cfg.obj.contains(key))
    require(int(key) == value, s"$key is fixed by architecture at $value, got ${int(key)}")

  // ADC lanes per dsp cycle and the dsp clock: 4 at 500 MHz (2 GS/s) unless the config says otherwise — the
  // QICK-clock build (zcu216-qick-1q-2loop-qickclk.json) takes 8 at 307.2 MHz (QICK's 2457.6 MS/s ADC).
  // The decoder window bound follows adc_batch (14 at 4, 13 at 8), so a stated readout_max_win_log2 must match.
  val adcBatch  = intOr("adc_batch", 4)
  val dspFreqHz = cfg.obj.get("dsp_freq_hz").map(_.num).getOrElse(500e6)
  if (cfg.obj.contains("readout_max_win_log2"))
    require(int("readout_max_win_log2") == 14 - (log2Up(adcBatch) - 2),
      s"readout_max_win_log2 follows adc_batch ($adcBatch): expected ${14 - (log2Up(adcBatch) - 2)}")

  val qubitNum = int("qubit_num")

  // Optional per-build converter maps (else the generic ZCU216 `SocChannelMap` layout):
  //   "dac_map": one list per core of physical DAC ids per channel — [gateDac, readoutDriveDac]
  //   "adc_map": one physical ADC id per core (feeds that core's demod)
  // Software ignores these (it addresses every converter by dac_num/adc_num); they are hardware-only.
  val dacMap: Map[(Int, Int), Int] = cfg.obj.get("dac_map") match {
    case Some(m) =>
      require(m.arr.length == qubitNum, s"dac_map needs $qubitNum entries, got ${m.arr.length}")
      m.arr.zipWithIndex.flatMap { case (chans, c) =>
        chans.arr.zipWithIndex.map { case (dac, ch) => (c, ch) -> dac.num.toInt }
      }.toMap
    case None => SocChannelMap.dacMap(qubitNum)
  }
  val adcMap: Map[Int, Int] = cfg.obj.get("adc_map") match {
    case Some(m) =>
      require(m.arr.length == qubitNum, s"adc_map needs $qubitNum entries, got ${m.arr.length}")
      m.arr.zipWithIndex.map { case (adc, c) => c -> adc.num.toInt }.toMap
    case None => SocChannelMap.adcMap(qubitNum)
  }
  //   "capture_adcs": extra physical ADCs recorded raw into robs(1), … (test infrastructure, no core reads them)
  val captureAdcs: Seq[Int] = cfg.obj.get("capture_adcs").map(_.arr.map(_.num.toInt).toSeq).getOrElse(Nil)

  // `def` (not `val`) so the Component is constructed inside `.generate` — building it at the App's top
  // level throws `GlobalData ... null` (no elaboration context yet).
  def buildSoc() = PulseTableSoc(
    qubitNum      = qubitNum,
    dacMap        = dacMap,
    adcMap        = adcMap,
    dacNum        = int("dac_num"),
    adcNum        = int("adc_num"),
    readoutInterp = int("readout_interp"),
    gateInterp    = int("gate_interp"),
    demodInterp   = intOr("demod_interp", 4),
    linkPipe      = int("link_pipe"),
    memDepth      = int("mem_depth"),
    envDepth      = int("env_depth"),
    robDepth      = intOr("rob_depth", 1024),
    gatePulseNum  = int("gate_pulse_num"),
    // per-parameter TimedQueue depth (scheduled-ahead pulses per channel param); default 4. Hardware-only —
    // software addresses channels by slot count, not queue depth, so `riscq.map.SocParams` ignores it.
    queueDepth    = intOr("queue_depth", 4),
    // The bit-exact residual-depth levers (B3/B4/E1–E3) and the fanout caps (B2 jump / E4 fetch /
    // dsp-fmax B2 dcOffset) plus B1-alt/B3-leanpop are all baked into the RTL now — no longer knobs;
    // the C1 registered head is a TimedQueue-level option, no longer plumbed through the SoC.
    coreParam     = RiscqParam(gshareMem = true, csrWarl = true,
      aluNoFastForward = true, aluResultOneHot = true, pcRegMaxFanout = 16,
      withMul = boolOr("with_mul", true)),
    // specs/dsp-fmax.md converter-edge lever (C2), default off — a confirmation build turns it on in
    // its JSON so the lever state is part of the recorded build geometry (soc-fmax R5).
    adcPipe           = intOr("adc_pipe", 3),
    captureAdcs   = captureAdcs,
    adcBatch      = adcBatch,
    dspFreqHz     = dspFreqHz,
    vivado        = vivadoMode,
    qickGen       = if (qickMode) Some(qickParams) else None,
    // optional QICK keys: "qick_gen_num" drive gens per core (default 2; its dac_map rows then list that many
    // DACs), "qick_shared_env" one envelope stream / FIFO for all gens (default false)
    qickGenNum    = intOr("qick_gen_num", 2),
    qickSharedEnv = boolOr("qick_shared_env", false),
    // RISCQ_DCACHE=<sets>x<wordsPerLine> splices the optional L1 D$ (riscq.soc.fabric.DataCache) into every
    // core, covering exactly the CPU RAM window. Unset ⇒ the cacheless design.
    dcache        = sys.env.get("RISCQ_DCACHE").map { spec =>
      val Array(sets, wpl) = spec.split("x").map(_.toInt)
      riscq.soc.fabric.DataCacheParam(sets = sets, wordsPerLine = wpl,
        cacheableBase = 0x80000000L, cacheableSize = BigInt(int("mem_depth")) * 4, withPerfCounters = false)
    })

  // QICK gens: genFreq= (else the dsp clock) and the config's dsp clock, so nsamp = round(dur × gen/dsp). When
  // the two differ, the bridge's leadTime (gen_v6's 32-cycle accept → output latency, counted in dsp cycles)
  // is rescaled to the same wall-clock time: round(32 × dsp/gen) (16 at 307.2 / 599.04 MHz), so a pulse still
  // leaves the DAC at its startTime instead of ~50 ns early. At the default (gen = dsp = 500 MHz) both are as before.
  def qickParams = {
    // "qick_env_n": log2 of each gen's envelope-table depth (QickGenParams.envN, default 12 = 4096 samples)
    val q0  = riscq.soc.qick.QickGenParams(envN = intOr("qick_env_n", 12))
    val gen = genFreqHz.getOrElse(dspFreqHz)
    if (gen == dspFreqHz) q0.copy(genFreqHz = gen, dspFreqHz = dspFreqHz)
    else q0.copy(genFreqHz = gen, dspFreqHz = dspFreqHz,
      bridge = q0.bridge.copy(leadTime = scala.math.round(q0.bridge.leadTime * dspFreqHz / gen).toInt))
  }

  // vivado mode: LUT6 packing + the companion ClockInterface.v BUFG wrapper, matching GenPulseTableSocVivado.
  val spinal = SpinalConfig(mode = Verilog, targetDirectory = dir, romReuse = true)
  val emit   = if (vivadoMode) spinal.setScopeProperty(LutInputs, 6) else spinal
  emit.generate(buildSoc())
  if (vivadoMode) emit.generate(riscq.misc.ClockInterface())

  val extra = if (vivadoMode) " + ClockInterface.v" else ""
  println(s"[GenPulseTableSocJson] emitted $dir/PulseTableSoc.v$extra " +
    s"(${cfg("name").str}, qubitNum=$qubitNum, vivado=$vivadoMode, qick=$qickMode)")
}
