/*
 * Minimal startup for the D-cache benchmark firmware (see bench.c).
 *
 * The testbench measures cycles between the commits of `_kstart` and `_done`, so setup work
 * (table staging, array init) sits before `_kstart` and is deliberately NOT measured.
 */
    .section .text.init
    .globl _start
_start:
    la      sp, _stack_top
    la      t0, _bss_start          # zero .bss (the ELF carries no image for it)
    la      t1, _bss_end
1:  bgeu    t0, t1, 2f
    sw      zero, 0(t0)
    addi    t0, t0, 4
    j       1b
2:
    call    setup

    .globl _kstart
_kstart:
    call    kernel                  # <-- measurement window starts at this PC

    .globl _done
_done:
    j       _done                   # <-- and ends here
