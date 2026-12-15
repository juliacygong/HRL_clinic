/*
 * On-board D-cache benchmark: the same three kernels as src/riscq/soc/sim/sw/bench/bench.c
 * (KERNEL=1 rb, 2 stream, 3 chase), timed by the core itself with now() — the SoC time register,
 * which ticks on the core's own clock, so a difference of two reads is a cycle count.
 *
 * Each kernel runs NRUNS times back to back: run 0 starts with a cold cache (the core was just
 * released from reset), runs 1.. show the warm steady state. Results live in .data so the host reads
 * them back after DONE: cycles[], checksum (identical across cached/uncached builds = correctness).
 */
#include <stdint.h>
#include "riscq.h"
#include "clifford_table.h"

#define NGATES 512
#define NARR   1024
#define NRUNS  4

unsigned char seq[NGATES];
unsigned int  arr[NARR];
unsigned int  scratch[NARR];
volatile unsigned result;

volatile uint32_t RQ_PARAM bench_kernel = KERNEL;
volatile uint32_t RQ_PARAM bench_cycles[NRUNS] = {0};
volatile uint32_t RQ_PARAM bench_checksum = 0;
volatile uint32_t RQ_PARAM bench_overhead = 0;

static inline unsigned lcg(unsigned x) { return x * 1664525u + 1013904223u; }
static inline unsigned pick24(unsigned r) { return ((r >> 16) * 24u) >> 16; }

static void setup(void)
{
    unsigned r = 0xC0FFEEu;
    for (int i = 0; i < NARR; i++) arr[i] = i;
#if KERNEL == 3
    for (int i = NARR - 1; i > 0; i--) {
        r = lcg(r);
        unsigned j = (unsigned)(((r >> 16) * (unsigned)(i + 1)) >> 16);
        unsigned t = arr[i]; arr[i] = arr[j]; arr[j] = t;
    }
    for (int i = 0; i < NARR; i++) scratch[arr[i]] = arr[(i + 1) & (NARR - 1)];
    for (int i = 0; i < NARR; i++) arr[i] = scratch[i];
#endif
    result = r;
}

static void __attribute__((noinline)) kernel(void)
{
#if KERNEL == 1
    unsigned r = 0x12345678u, s = 0;
    for (int i = 0; i < NGATES - 1; i++) {
        r = lcg(r);
        unsigned g = pick24(r);
        s = clifford_comp[s * 24u + g];
        seq[i] = (unsigned char)g;
    }
    seq[NGATES - 1] = clifford_inv[s];
    result = s;
#elif KERNEL == 2
    unsigned acc = 0;
    for (int i = 0; i < NARR; i++) acc += arr[i];
    result = acc;
#elif KERNEL == 3
    unsigned p = 0, acc = 0;
    for (int i = 0; i < NARR; i++) { p = arr[p]; acc += p; }
    result = acc;
#else
#error "define KERNEL as 1 (rb), 2 (stream) or 3 (chase)"
#endif
}

int main(void)
{
    setup();
    uint32_t a = now(), b = now();
    bench_overhead = b - a;                       /* cost of the timing reads themselves */
    for (int k = 0; k < NRUNS; k++) {
        uint32_t t0 = now();
        kernel();
        uint32_t t1 = now();
        bench_cycles[k] = t1 - t0;
    }
    uint32_t h = result;
#if KERNEL == 1
    for (int i = 0; i < NGATES; i++) h = h * 31u + seq[i];
#endif
    bench_checksum = h;
    return 0;
}
