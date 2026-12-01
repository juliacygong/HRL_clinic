/*
 * D-cache benchmark kernels for `riscq.soc.sim.DCacheBenchSim`.
 *
 * One kernel per build (-DKERNEL=n). Everything the kernel touches lives in the CPU RAM at
 * 0x80000000, so every access is a cacheable load/store on the core's dBus — this measures the
 * cache, not the RF/MMIO path (which the cache forwards untouched; PulseTableSocCpuSim covers that).
 *
 *   KERNEL=1  rb      randomized-benchmarking sequence generation: LFSR -> random Clifford ->
 *                     compose into the running product through the 24x24 group table -> emit.
 *                     The stretch-goal workload. Small hot table (576 B), random index within it.
 *   KERNEL=2  stream  sequential sum over a 4 KiB array — pure spatial locality, no reuse.
 *   KERNEL=4  patch   PulseUpdate-style store hits: read-modify-write of resident words, each store
 *                     followed at once by another store or by a load of the same word.
 *   KERNEL=3  chase   pointer chase over a shuffled 1024-word permutation — no locality at all,
 *                     the adversarial case for a cache in front of a fast on-chip RAM.
 *
 * No division anywhere (the core has MUL but the benchmark must not assume DIV), no libc.
 */

#include "clifford_table.h"

#define NGATES 512
#define NARR   1024

/* Deliberately external (not `static`): the kernels' stores and loads must survive -O2.
   `result` is volatile for the same reason — otherwise the whole kernel folds away. */
unsigned char seq[NGATES];          /* "emitted" gate sequence                     */
unsigned int  arr[NARR];            /* stream / chase working set                  */
unsigned int  scratch[NARR];        /* chase setup scratch                         */
volatile unsigned result;           /* kept live so nothing is optimised away      */

static inline unsigned lcg(unsigned x) { return x * 1664525u + 1013904223u; }

/* uniform-ish gate index in [0,24) using only a multiply + shift (no DIV on this core) */
static inline unsigned pick24(unsigned r) { return ((r >> 16) * 24u) >> 16; }

void setup(void)
{
    unsigned r = 0xC0FFEEu;
    for (int i = 0; i < NARR; i++) arr[i] = i;
#if KERNEL == 3
    /* Fisher-Yates-ish shuffle into a pointer-chase ring: arr[i] = index of the next hop. */
    for (int i = NARR - 1; i > 0; i--) {
        r = lcg(r);
        unsigned j = (unsigned)(((r >> 16) * (unsigned)(i + 1)) >> 16);
        unsigned t = arr[i]; arr[i] = arr[j]; arr[j] = t;
    }
    /* turn the permutation into a successor table (a single cycle through all slots) */
    for (int i = 0; i < NARR; i++) scratch[arr[i]] = arr[(i + 1) & (NARR - 1)];
    for (int i = 0; i < NARR; i++) arr[i] = scratch[i];
#endif
    result = r;
}

void kernel(void)
{
#if KERNEL == 1
    /* ---- randomized benchmarking: build a random Clifford sequence + its recovery gate ---- */
    unsigned r = 0x12345678u;
    unsigned s = 0;                                  /* running product of the sequence so far */
    for (int i = 0; i < NGATES - 1; i++) {
        r = lcg(r);
        unsigned g = pick24(r);
        s = clifford_comp[s * 24u + g];              /* the hot random table lookup            */
        seq[i] = (unsigned char)g;                   /* "emit" the gate into the pulse list    */
    }
    seq[NGATES - 1] = clifford_inv[s];               /* the recovery Clifford                  */
    result = s;

#elif KERNEL == 2
    /* ---- sequential stream ---- */
    unsigned acc = 0;
    for (int i = 0; i < NARR; i++) acc += arr[i];
    result = acc;

#elif KERNEL == 3
    /* ---- pointer chase ---- */
    unsigned p = 0, acc = 0;
    for (int i = 0; i < NARR; i++) { p = arr[p]; acc += p; }
    result = acc;

#elif KERNEL == 4
    /* ---- patch: PulseUpdate's virtual-Z pattern. Three resident phase words are read-modify-written
       every iteration; each store hits the cache and is followed at once by another store (the pulse
       register write in PulseUpdate, here a store to a non-resident word) and, for the last word, by a
       load of the word just stored: the back-to-back store-hit -> load of the same word. ---- */
    unsigned *ph = arr, *other = scratch, acc = 0;
    for (int i = 0; i < 256; i++) {
        unsigned t0, t1;
        __asm__ volatile(
            "lw   %[t0], 0(%[ph])\n\t"  "add %[t0], %[t0], %[k]\n\t"
            "sw   %[t0], 0(%[ph])\n\t"  "sw  %[t0], 0(%[o])\n\t"
            "lw   %[t0], 4(%[ph])\n\t"  "add %[t0], %[t0], %[k]\n\t"
            "sw   %[t0], 4(%[ph])\n\t"  "sw  %[t0], 4(%[o])\n\t"
            "lw   %[t0], 8(%[ph])\n\t"  "add %[t0], %[t0], %[k]\n\t"
            "sw   %[t0], 8(%[ph])\n\t"  "lw  %[t1], 8(%[ph])\n\t"
            "add  %[acc], %[acc], %[t1]\n\t"
            : [t0] "=&r"(t0), [t1] "=&r"(t1), [acc] "+r"(acc)
            : [ph] "r"(ph), [o] "r"(other + 2 * (i & 255)), [k] "r"(0x40000000u + (unsigned)i)
            : "memory");
    }
    result = acc;

#else
#error "define KERNEL as 1 (rb), 2 (stream), 3 (chase) or 4 (patch)"
#endif
}
