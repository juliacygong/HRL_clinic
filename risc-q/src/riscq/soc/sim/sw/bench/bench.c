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

#else
#error "define KERNEL as 1 (rb), 2 (stream) or 3 (chase)"
#endif
}
