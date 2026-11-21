package riscq.soc.fabric

import spinal.core._
import spinal.core.sim._
import spinal.lib._
import spinal.lib.bus.misc.SizeMapping
import riscq.riscv.misc.{DataMemBus, DataMemBusParam}

/**
 * Geometry + address policy of [[DataCache]].
 *
 * @param sets          number of direct-mapped sets (lines). Power of two.
 * @param wordsPerLine  32-bit words per line. Power of two. **1 is a sensible default here** — see the
 *                      line-size note in [[DataCache]]: the backing store is fast on-chip RAM, so a
 *                      long line buys little spatial locality for a large miss penalty.
 * @param cacheableBase start of the cacheable window — the CPU RAM (`RiscvSoc.memOffset`). Everything
 *                      outside it (the RF window, the control block, the readout sink) is MMIO and is
 *                      passed through untouched.
 * @param cacheableSize size of that window, bytes.
 */
case class DataCacheParam(
    sets: Int = 64,
    wordsPerLine: Int = 1,
    cacheableBase: BigInt = 0x80000000L,
    cacheableSize: BigInt = BigInt(1) << 20,
    // Debug instrumentation: six 32-bit free-running counters (~200 FF + adders per core). On by
    // default because every sim reads them; turn OFF for synthesis/area runs and production builds.
    withPerfCounters: Boolean = true
) {
  require(isPow2(sets) && sets >= 2, s"sets must be a power of two >= 2, got $sets")
  require(isPow2(wordsPerLine), s"wordsPerLine must be a power of two, got $wordsPerLine")

  def wordOffsetBits = log2Up(wordsPerLine)
  def setBits        = log2Up(sets)
  def dataWords      = sets * wordsPerLine
  def capacityBytes  = dataWords * 4
  def lineBytes      = wordsPerLine * 4
}

/**
 * Direct-mapped, **write-through / no-write-allocate** L1 data cache, spliced onto the core's
 * simplified [[DataMemBus]] between [[riscq.riscv.execute.LsuPlugin]] and the [[PostedStoreShim]]
 * inside [[RiscqFiber]] (LSU → cache → shim → `DataMemBusToTilelink` → fabric).
 *
 * The problem it attacks: the LSU is blocking and single-outstanding — it halts `executeAt` for the
 * whole access — and the load path to the CPU RAM is several cycles long (the fabric's `StreamPipe.FULL`
 * a/d stages plus the BRAM/URAM read latency of 2–3). Every load therefore costs the full round trip,
 * even when the same word was just read. A cache hit answers in **one cycle** without leaving the core.
 *
 * ## Policy
 *
 *  - **Direct-mapped**, `sets` × `wordsPerLine`. No LRU, no ways — the point is a 1-cycle lookup that
 *    does not lengthen the core's critical path.
 *  - **Write-through, no-write-allocate, update-on-hit.** A store is forwarded downstream *in the same
 *    cycle it arrives* (so the [[PostedStoreShim]] still acks it locally after one cycle — stores keep
 *    exactly their current latency) and, one cycle later, patches the cached word *if* that line is
 *    resident. A store that misses does not allocate. Consequences, all deliberate:
 *      - main memory is never stale, so the **uncached instruction fetch stays coherent** with data
 *        writes (`fence_i`, host readback and self-modifying code behave exactly as before);
 *      - no dirty bits, no writeback machinery, no eviction path.
 *  - **MMIO is transparently bypassed.** Only `[cacheableBase, cacheableBase + cacheableSize)` — the
 *    CPU RAM — is cached. An access outside it is wired combinationally to the downstream bus in the
 *    same cycle, exactly as if the cache were not there: the RF window's posted writes, the `time`
 *    register, `timeCmp` and the readout-result sink must never be cached, and must not get slower.
 *  - **Critical-word-first fill.** A miss fetches the line starting at the requested word and wrapping,
 *    answering the CPU on the *first* returned word and finishing the rest of the line in the
 *    background (the upstream bus is held off until the line is complete). With `wordsPerLine = 1`
 *    this degenerates to a single word fetch.
 *  - **Invalidate**: the whole cache invalidates on reset and on a pulse of `io.invalidate` (one cycle,
 *    not pipelined against in-flight accesses — raise it only while the core is halted). There is no
 *    coherence with the host image-load port; see "Limits".
 *
 * ## Why `wordsPerLine = 1` is the default
 *
 * The usual cache intuition (long lines amortise a slow DRAM burst) does not transfer to this SoC. The
 * backing store is on-chip BRAM/URAM a few cycles away, and the downstream [[DataMemBus]] is
 * **word-granular and single-outstanding** — a line fill is N separate round trips, not one burst. With
 * a baseline load costing `R` cycles and a hit costing 1, the break-even hit rate for an N-word line is
 * roughly `(N-1)·R / ((N-1)·R + (R-1))`: ~20 % at N = 1, but ~80 % at N = 4. Short lines are the right
 * trade here until the fill can burst (see "Where this goes next").
 *
 * ## Timing contract
 *
 * Upstream the cache preserves the [[DataMemBus]] contract exactly: one `rsp` per accepted `cmd`, and
 * **never in the same cycle** as the command (hit = +1 cycle), which is what [[riscq.riscv.execute.LsuPlugin]]'s
 * registered load-shift depends on. It assumes the upstream master is the blocking, single-outstanding
 * LSU — one access in flight — and asserts that in simulation.
 *
 * ## Limits (deliberate, for the first cut)
 *
 *  - No coherence with the host image-load port (`RiscvSoc.iLoad`) or the sim test tap: both write the
 *    RAM behind the cache's back. Today the host loads the image while the core is in reset, so this is
 *    benign; a *runtime* reload would need an `io.invalidate` pulse afterwards.
 *  - Direct-mapped, so two hot lines that alias on the same set thrash.
 *  - No write-allocate: a store to a non-resident line never pulls it in.
 *
 * ## Where this goes next
 *
 *  - A multi-word fill wants a **burst** on the downstream side (Tilelink `Get` of `size > word`, or a
 *    second RAM port read in the fiber) — that is what makes `wordsPerLine > 1` pay.
 *  - Two-way set associativity costs one extra tag compare and a way mux; worth it only once a
 *    workload is shown to thrash.
 *
 * @param p  the [[DataMemBus]] parameters (shared with the LSU).
 * @param cp the cache geometry / address policy.
 */
case class DataCache(p: DataMemBusParam, cp: DataCacheParam) extends Component {
  val io = new Bundle {
    val up         = slave(DataMemBus(p))
    val down       = master(DataMemBus(p))
    val invalidate = in Bool()
  }

  val tagWidth = p.addressWidth - 2 - cp.wordOffsetBits - cp.setBits
  require(tagWidth > 0, s"address width ${p.addressWidth} too narrow for this cache geometry")

  // ── address split: [ tag | set | word-in-line | byte ] ──
  def wordOf(a: UInt): UInt = if (cp.wordsPerLine == 1) U(0, 1 bits) else a(2, cp.wordOffsetBits bits)
  def setOf(a: UInt): UInt  = a(2 + cp.wordOffsetBits, cp.setBits bits)
  def tagOf(a: UInt): UInt  = a(2 + cp.wordOffsetBits + cp.setBits, tagWidth bits)
  /** data-array index of (set, word) */
  def dataIdx(set: UInt, word: UInt): UInt =
    if (cp.wordsPerLine == 1) set.resize(log2Up(cp.dataWords)) else (set @@ word.resize(cp.wordOffsetBits)).resize(log2Up(cp.dataWords))

  val tags   = Mem(UInt(tagWidth bits), cp.sets)
  val datas  = Mem(Bits(p.dataWidth bits), cp.dataWords)
  val valids = Reg(Bits(cp.sets bits)) init (0)

  val cacheableUp = SizeMapping(cp.cacheableBase, cp.cacheableSize).hit(io.up.cmd.address)

  // ── FSM ──
  //  IDLE    : accept one access. MMIO / stores go straight downstream (combinational, zero added
  //            latency); a cacheable load launches the tag+data read and goes to LOOKUP.
  //  LOOKUP  : tag compare. Hit → answer this cycle. Miss → FILL.
  //  FILL    : critical-word-first line refill; answers the CPU on the first returned word.
  //  BYPASS  : waiting for the downstream response of a forwarded access (MMIO or store).
  val IDLE   = U(0, 2 bits)
  val LOOKUP = U(1, 2 bits)
  val FILL   = U(2, 2 bits)
  val BYPASS = U(3, 2 bits)
  val state  = Reg(UInt(2 bits)) init (IDLE)

  // request latch (the LSU holds its cmd stable, but the FSM outlives the accept cycle)
  val reqAddr = Reg(UInt(p.addressWidth bits))
  val reqSet  = setOf(reqAddr)
  val reqWord = wordOf(reqAddr)
  val reqTag  = tagOf(reqAddr)

  // store-hit update, pipelined one cycle behind the accept (the tag read launched with it)
  val updPend = RegInit(False)
  val updData = Reg(Bits(p.dataWidth bits))
  val updMask = Reg(Bits(p.dataBytes bits))

  // fill bookkeeping
  val fillCount = Reg(UInt(cp.wordOffsetBits + 1 bits)) init (0)   // words already requested
  val fillDone  = Reg(UInt(cp.wordOffsetBits + 1 bits)) init (0)   // words already written
  val fillWord  = Reg(UInt((if (cp.wordsPerLine == 1) 1 else cp.wordOffsetBits) bits)) init (0) // word being written
  val fillIssueWord = Reg(UInt((if (cp.wordsPerLine == 1) 1 else cp.wordOffsetBits) bits)) init (0)
  val fillAnswered  = RegInit(False)

  // ── memory array ports ──
  // One synchronous read launched per accepted access (IDLE), consumed the next cycle (LOOKUP / the
  // store-hit compare). Reads and writes never target the same word in the same cycle: the upstream
  // master is blocking, so the earliest a new access can be accepted is the cycle *after* the previous
  // one is answered, which is at or after the cycle its update/fill write lands.
  val lookupLaunch = io.up.cmd.fire && cacheableUp
  val tagRead      = tags.readSync(setOf(io.up.cmd.address), enable = lookupLaunch)
  val validRead    = RegNextWhen(valids(setOf(io.up.cmd.address)), lookupLaunch)
  val dataRead     = datas.readSync(dataIdx(setOf(io.up.cmd.address), wordOf(io.up.cmd.address)), enable = lookupLaunch)

  val hit = validRead && (tagRead === reqTag)

  // data-array write port: either a store-hit patch, or a fill word
  val fillWrite   = io.down.rsp.valid && (state === FILL)
  val updWrite    = updPend && hit
  val dataWrAddr  = updWrite ? dataIdx(reqSet, reqWord) | dataIdx(reqSet, fillWord)
  val dataWrData  = updWrite ? updData | io.down.rsp.data
  val dataWrMask  = updWrite ? updMask | B(BigInt((1 << p.dataBytes) - 1), p.dataBytes bits)
  datas.write(address = dataWrAddr, data = dataWrData, enable = updWrite || fillWrite, mask = dataWrMask)

  /** Drive a line-refill read of `word` within the request's line onto the downstream bus. */
  def refillRequest(valid: Bool, word: UInt): Unit = {
    io.down.cmd.valid   := valid
    io.down.cmd.write   := False
    io.down.cmd.data    := 0
    io.down.cmd.mask    := B(BigInt((1 << p.dataBytes) - 1), p.dataBytes bits)
    io.down.cmd.address := {
      val lineBase = (reqAddr >> (2 + cp.wordOffsetBits)) << (2 + cp.wordOffsetBits)
      if (cp.wordsPerLine == 1) lineBase else lineBase | (word.resize(cp.wordOffsetBits) << 2).resized
    }
  }

  // ── defaults ──
  io.up.cmd.ready  := False
  io.up.rsp.valid  := False
  io.up.rsp.data   := io.down.rsp.data
  io.down.cmd.valid   := False
  io.down.cmd.payload := io.up.cmd.payload
  updPend := False

  switch(state) {
    is(IDLE) {
      when(io.up.cmd.valid) {
        when(!cacheableUp || io.up.cmd.write) {
          // MMIO (either direction) and every store: forward in this very cycle — the cache adds no
          // latency to the paths the pulse scheduler actually hammers.
          io.down.cmd.valid := True
          io.up.cmd.ready   := io.down.cmd.ready
          when(io.down.cmd.fire) {
            state   := BYPASS
            reqAddr := io.up.cmd.address
            // a cacheable store also patches the line if it is resident (tag read launched above)
            when(cacheableUp) {
              updPend := True
              updData := io.up.cmd.data
              updMask := io.up.cmd.mask
            }
          }
        } otherwise {
          // cacheable load: consume it here; the tag/data read is already in flight
          io.up.cmd.ready := True
          reqAddr := io.up.cmd.address
          state   := LOOKUP
        }
      }
    }

    is(LOOKUP) {
      when(hit) {
        io.up.rsp.valid := True
        io.up.rsp.data  := dataRead
        state           := IDLE
      } otherwise {
        state         := FILL
        fillDone      := 0
        fillWord      := reqWord.resized
        fillAnswered  := False
        // the line is being rebuilt from here on — drop it until the fill completes
        valids(reqSet) := False
        // Issue the critical word's read in THIS cycle rather than after the transition: `hit` is a
        // compare of two registered values (the synchronous tag read and the latched request tag), so
        // driving the downstream request from it costs one compare of combinational depth, not a RAM
        // access — and it takes a whole cycle off every miss.
        refillRequest(True, reqWord.resized)
        when(io.down.cmd.fire) {
          fillCount     := 1
          fillIssueWord := (reqWord + 1).resized   // wraps inside the line
        } otherwise {
          fillCount     := 0
          fillIssueWord := reqWord.resized
        }
      }
    }

    is(FILL) {
      // issue the remaining words, one outstanding at a time
      refillRequest(fillCount =/= cp.wordsPerLine, fillIssueWord)
      when(io.down.cmd.fire) {
        fillCount     := fillCount + 1
        fillIssueWord := fillIssueWord + 1        // wraps inside the line
      }

      when(io.down.rsp.valid) {
        fillDone := fillDone + 1
        fillWord := fillWord + 1
        // critical word first ⇒ the very first returned word is the one the CPU asked for
        when(!fillAnswered) {
          fillAnswered    := True
          io.up.rsp.valid := True
          io.up.rsp.data  := io.down.rsp.data
        }
        when(fillDone === cp.wordsPerLine - 1) {
          tags.write(reqSet, reqTag)
          valids(reqSet) := True
          state          := IDLE
        }
      }
    }

    is(BYPASS) {
      when(io.down.rsp.valid) {
        io.up.rsp.valid := True
        io.up.rsp.data  := io.down.rsp.data
        state           := IDLE
      }
    }
  }

  when(io.invalidate) { valids := 0 }

  // ── performance counters (simulation / debug read-out) ──
  val perf = cp.withPerfCounters generate new Area {
    val hits      = Reg(UInt(32 bits)) init (0)
    val misses    = Reg(UInt(32 bits)) init (0)
    val bypasses  = Reg(UInt(32 bits)) init (0)   // MMIO accesses + all stores
    val fillWords = Reg(UInt(32 bits)) init (0)   // downstream words pulled in by fills
    val busyCycles = Reg(UInt(32 bits)) init (0)  // cycles with an upstream access outstanding
    val accesses   = Reg(UInt(32 bits)) init (0)  // upstream accesses accepted

    when(state === LOOKUP &&  hit) { hits   := hits + 1 }
    when(state === LOOKUP && !hit) { misses := misses + 1 }
    when(state === IDLE && io.up.cmd.fire && (!cacheableUp || io.up.cmd.write)) { bypasses := bypasses + 1 }
    when(io.down.rsp.valid && state === FILL) { fillWords := fillWords + 1 }
    val busy = RegInit(False)
    when(io.up.cmd.fire)  { busy := True;  accesses := accesses + 1 }
    when(io.up.rsp.valid) { busy := False }
    when(busy) { busyCycles := busyCycles + 1 }

    Seq(hits, misses, bypasses, fillWords, busyCycles, accesses).foreach(_.simPublic())
  }

  // ── simulation-only contract checks ──
  GenerationFlags.simulation {
    val outstanding = RegInit(False)
    when(io.up.cmd.fire)  { outstanding := True }
    when(io.up.rsp.valid) { outstanding := False }
    assert(!(io.up.cmd.fire && outstanding),
      "DataCache: a second upstream command was accepted while one was still outstanding — the " +
      "upstream master must be the blocking single-outstanding LSU")
    assert(!(io.up.rsp.valid && io.up.cmd.fire && (state === IDLE)),
      "DataCache: answered in the same cycle the command was accepted — violates the >=1-cycle rsp " +
      "contract LsuPlugin's registered load-shift relies on")
  }
}
