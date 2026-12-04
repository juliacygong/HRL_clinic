.equ RQ_MEM_BASE, 0x80000000
.equ RQ_MEM_BYTES, 0x4000
.equ RQ_CTRL_FROM_HOST, 0x2000
.equ RQ_CTRL_TIME_CMP, 0x4000
.equ RQ_CTRL_WAIT_TIME_CMP, 0x4008
.equ RQ_CTRL_RES, 0x4200
.equ RQ_CTRL_REAL, 0x4204
.equ RQ_CTRL_IMAG, 0x4208
.equ RQ_CTRL_TIME, 0xbff8
.equ RQ_GATE, 0x10000
.equ RQ_READOUT, 0x20000
.equ RQ_DEMOD, 0x30000
.equ RQ_FIRE, 0x0
.equ RQ_FREQ, 0x4
.equ RQ_DC_OFFSET, 0x8
.equ RQ_PHASE_OFFSET, 0xc
.equ RQ_SLOT_STRIDE, 0x10
.equ RQ_START_TIME, 0x4100
.equ RQ_SLOT_CONF, 0x4200
.equ RQ_SLOT_FREQ, 0x4300
.equ RQ_FIRE_AT, 0x4400
.equ RQ_FIRE_SLOT, 0x4480
.equ RQ_GATE_PULSE_NUM, 0x8
.equ RQ_ENV_DEPTH, 0x400
.equ RQ_LEAD, 0x60
.equ RQ_RO_LEAD, 0x30
.equ RQ_RO_MAX_WIN, 0x4000
.equ RF_CH0, 0x10000
.equ RF_CH1, 0x20000
.equ RF_CH2, 0x30000
.equ RF_CH3, 0x40000
.equ RF_CH4, 0x50000
.equ RF_CH5, 0x60000
.equ RF_CH6, 0x70000
.equ RF_CH7, 0x80000
.equ RF_CH8, 0x90000
.equ RF_CH9, 0xa0000
.equ RF_CH10, 0xb0000
.equ RF_CH11, 0xc0000
.equ RF_CH12, 0xd0000
.equ RF_CH13, 0xe0000
.equ RF_CH14, 0xf0000
.equ RF_CH15, 0x100000
.equ RF_CH16, 0x110000
.text
.globl main
main:
    addi sp, sp, -16
    sw ra, 12(sp)
        li s2, RF_CH2+16640
        li s3, RF_CH2
        li s4, RF_CH0+RQ_FIRE_AT
        li s5, RF_CH1+RQ_FIRE_AT
        li s6, RF_CH3+RQ_FIRE_AT
        li s7, RF_CH4+RQ_FIRE_AT
        li s8, RF_CH5+RQ_FIRE_AT
        li s9, RF_CH6+RQ_FIRE_AT
        li s10, RF_CH7+RQ_FIRE_AT
        li a1, RF_CH8+RQ_FIRE_AT
        li a2, RF_CH9+RQ_FIRE_AT
        li a3, RF_CH10+RQ_FIRE_AT
        li a4, RF_CH11+RQ_FIRE_AT
        la s1, __qick_ext+0
        lw s1, 0(s1)
    li t1, RF_CH0
    sw x0, 12(t1)
    li t1, RF_CH1
    sw x0, 12(t1)
    li t1, RF_CH3
    sw x0, 12(t1)
    li t1, RF_CH4
    sw x0, 12(t1)
    li t1, RF_CH5
    sw x0, 12(t1)
    li t1, RF_CH6
    sw x0, 12(t1)
    li t1, RF_CH7
    sw x0, 12(t1)
    li t1, RF_CH8
    sw x0, 12(t1)
    li t1, RF_CH9
    sw x0, 12(t1)
    li t1, RF_CH10
    sw x0, 12(t1)
    li t1, RF_CH11
    sw x0, 12(t1)
    li t1, RF_CH12
    sw x0, 12(t1)
    li t1, RF_CH13
    sw x0, 12(t1)
    li t1, RF_CH14
    sw x0, 12(t1)
    li t1, RF_CH15
    sw x0, 12(t1)
    li t1, RF_CH16
    sw x0, 12(t1)
# slot 0 of gen 0 <- ft0_w0
    li a5, 53687040
    li a6, 0
    li a7, 0
    li t3, 16382
    li t4, 50
    li t5, 8
    li t1, RF_CH0
    li t2, RF_CH0+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH0+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 0 <- ft0_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH0+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH0+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 0 <- ft0_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH0+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH0+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 1 <- ft1_w0
    li a5, 80530560
    li a7, 0
    li t1, RF_CH1
    li t2, RF_CH1+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH1+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 1 <- ft1_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH1+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH1+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 1 <- ft1_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH1+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH1+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 3 <- ft3_w0
    li a5, 107374272
    li a7, 0
    li t1, RF_CH3
    li t2, RF_CH3+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH3+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 3 <- ft3_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH3+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH3+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 3 <- ft3_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH3+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH3+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 4 <- ft4_w0
    li a5, 134217792
    li a7, 0
    li t1, RF_CH4
    li t2, RF_CH4+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH4+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 4 <- ft4_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH4+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH4+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 4 <- ft4_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH4+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH4+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 5 <- ft5_w0
    li a5, 161061312
    li a7, 0
    li t1, RF_CH5
    li t2, RF_CH5+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH5+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 5 <- ft5_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH5+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH5+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 5 <- ft5_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH5+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH5+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 6 <- ft6_w0
    li a5, 187904832
    li a7, 0
    li t1, RF_CH6
    li t2, RF_CH6+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH6+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 6 <- ft6_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH6+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH6+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 6 <- ft6_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH6+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH6+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 7 <- ft7_w0
    li a5, 214748352
    li a7, 0
    li t1, RF_CH7
    li t2, RF_CH7+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH7+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 7 <- ft7_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH7+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH7+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 7 <- ft7_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH7+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH7+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 8 <- ft8_w0
    li a5, 241591872
    li a7, 0
    li t1, RF_CH8
    li t2, RF_CH8+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH8+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 8 <- ft8_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH8+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH8+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 8 <- ft8_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH8+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH8+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 9 <- ft9_w0
    li a5, 268435392
    li a7, 0
    li t1, RF_CH9
    li t2, RF_CH9+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH9+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 9 <- ft9_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH9+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH9+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 9 <- ft9_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH9+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH9+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 10 <- ft10_w0
    li a5, 295278912
    li a7, 0
    li t1, RF_CH10
    li t2, RF_CH10+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH10+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 10 <- ft10_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH10+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH10+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 10 <- ft10_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH10+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH10+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 11 <- ft11_w0
    li a5, 322122624
    li a7, 0
    li t1, RF_CH11
    li t2, RF_CH11+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH11+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 11 <- ft11_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH11+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH11+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 11 <- ft11_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH11+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH11+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 12 <- ft12_w0
    li a5, 348966144
    li a7, 0
    li t1, RF_CH12
    li t2, RF_CH12+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH12+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 12 <- ft12_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH12+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH12+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 12 <- ft12_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH12+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH12+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 13 <- ft13_w0
    li a5, 375809664
    li a7, 0
    li t1, RF_CH13
    li t2, RF_CH13+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH13+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 13 <- ft13_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH13+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH13+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 13 <- ft13_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH13+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH13+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 14 <- ft14_w0
    li a5, 402653184
    li a7, 0
    li t1, RF_CH14
    li t2, RF_CH14+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH14+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 14 <- ft14_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH14+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH14+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 14 <- ft14_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH14+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH14+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 15 <- ft15_w0
    li a5, 429496704
    li a7, 0
    li t1, RF_CH15
    li t2, RF_CH15+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH15+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 15 <- ft15_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH15+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH15+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 15 <- ft15_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH15+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH15+RQ_SLOT_CONF+8
    sw t5, 0(t2)
# slot 0 of gen 16 <- ft16_w0
    li a5, 456340224
    li a7, 0
    li t1, RF_CH16
    li t2, RF_CH16+RQ_SLOT_FREQ+0
    sw a5, 0(t2)
    sw a6, 16(t1)
    slli t2, a7, 16
    sw t2, 24(t1)
    slli t2, t3, 16
    sw t2, 20(t1)
    slli t2, t4, 16
    sw t2, 28(t1)
    li t2, RF_CH16+RQ_SLOT_CONF+0
    sw t5, 0(t2)
# slot 1 of gen 16 <- ft16_w1
    li t3, 8191
    li t5, 9
    li t2, RF_CH16+RQ_SLOT_FREQ+4
    sw a5, 0(t2)
    sw a6, 32(t1)
    slli t2, a7, 16
    sw t2, 40(t1)
    slli t2, t3, 16
    sw t2, 36(t1)
    slli t2, t4, 16
    sw t2, 44(t1)
    li t2, RF_CH16+RQ_SLOT_CONF+4
    sw t5, 0(t2)
# slot 2 of gen 16 <- ft16_w2
    li a7, 50
    li t3, 16382
    li t5, 8
    li t2, RF_CH16+RQ_SLOT_FREQ+8
    sw a5, 0(t2)
    sw a6, 48(t1)
    slli t2, a7, 16
    sw t2, 56(t1)
    slli t2, t3, 16
    sw t2, 52(t1)
    slli t2, t4, 16
    sw t2, 60(t1)
    li t2, RF_CH16+RQ_SLOT_CONF+8
    sw t5, 0(t2)
    li t1, RQ_CTRL_TIME
    lw s11, 0(t1)
    la t0, __qick_ext+0
    sw x0, 0(t0)
    mv s1, x0
    la t1, __qick_wmem+1152
    lw a5, 0(t1)
    lw a6, 4(t1)
    li t1, RF_CH2
    sw a5, 4(t1)
    sw a6, 12(t1)
    addi s11, s11, 500
    li s0, 0
reps:
    addi t0, s11, 200
    sw t0, 0(s2)
    sw x0, 0(s3)
    addi t0, s11, 0
    sw t0, 0(s4)
    sw x0, 132(s4)
    sw x0, 136(s4)
    addi t0, s11, 50
    sw t0, 0(s5)
    sw x0, 132(s5)
    sw x0, 136(s5)
    addi t0, s11, 100
    sw t0, 0(s6)
    sw x0, 132(s6)
    sw x0, 136(s6)
    addi t0, s11, 150
    sw t0, 0(s7)
    sw x0, 132(s7)
    sw x0, 136(s7)
    addi t0, s11, 200
    sw t0, 0(s8)
    sw x0, 132(s8)
    sw x0, 136(s8)
    addi t0, s11, 250
    sw t0, 0(s9)
    sw x0, 132(s9)
    sw x0, 136(s9)
    addi t0, s11, 300
    sw t0, 0(s10)
    sw x0, 132(s10)
    sw x0, 136(s10)
    addi t0, s11, 350
    sw t0, 0(a1)
    sw x0, 132(a1)
    sw x0, 136(a1)
    addi t0, s11, 400
    sw t0, 0(a2)
    sw x0, 132(a2)
    sw x0, 136(a2)
    addi t0, s11, 450
    sw t0, 0(a3)
    sw x0, 132(a3)
    sw x0, 136(a3)
    addi t0, s11, 500
    sw t0, 0(a4)
    sw x0, 132(a4)
    sw x0, 136(a4)
    addi t0, s11, 550
    li t1, RF_CH12+RQ_FIRE_AT
    sw t0, 0(t1)
    sw x0, 132(t1)
    sw x0, 136(t1)
    addi t0, s11, 600
    li t1, RF_CH13+RQ_FIRE_AT
    sw t0, 0(t1)
    sw x0, 132(t1)
    sw x0, 136(t1)
    addi t0, s11, 650
    li t1, RF_CH14+RQ_FIRE_AT
    sw t0, 0(t1)
    sw x0, 132(t1)
    sw x0, 136(t1)
    addi t0, s11, 700
    li t1, RF_CH15+RQ_FIRE_AT
    sw t0, 0(t1)
    sw x0, 132(t1)
    sw x0, 136(t1)
    addi t0, s11, 750
    li t1, RF_CH16+RQ_FIRE_AT
    sw t0, 0(t1)
    sw x0, 132(t1)
    sw x0, 136(t1)
    addi t0, s11, 700
    li t1, RQ_CTRL_TIME_CMP
    sw t0, 0(t1)
    lw x0, 8(t1)
    addi s11, s11, 1150
    addi s1, s1, 1
    la t0, __qick_ext+0
    sw s1, 0(t0)
    addi s0, s0, 1
    li t0, 1
    blt s0, t0, reps
    j __qick_exit
__qick_exit:
    lw ra, 12(sp)
    addi sp, sp, 16
    li a0, 0
    ret
.section .data
.align 2
__qick_wmem:
.word 53687040    # ft0_w0.freq
.word 0    # ft0_w0.phase
.word 0    # ft0_w0.env
.word 16382    # ft0_w0.gain
.word 50    # ft0_w0.length
.word 8    # ft0_w0.conf
.word 53687040    # ft0_w1.freq
.word 0    # ft0_w1.phase
.word 0    # ft0_w1.env
.word 8191    # ft0_w1.gain
.word 50    # ft0_w1.length
.word 9    # ft0_w1.conf
.word 53687040    # ft0_w2.freq
.word 0    # ft0_w2.phase
.word 50    # ft0_w2.env
.word 16382    # ft0_w2.gain
.word 50    # ft0_w2.length
.word 8    # ft0_w2.conf
.word 80530560    # ft1_w0.freq
.word 0    # ft1_w0.phase
.word 0    # ft1_w0.env
.word 16382    # ft1_w0.gain
.word 50    # ft1_w0.length
.word 8    # ft1_w0.conf
.word 80530560    # ft1_w1.freq
.word 0    # ft1_w1.phase
.word 0    # ft1_w1.env
.word 8191    # ft1_w1.gain
.word 50    # ft1_w1.length
.word 9    # ft1_w1.conf
.word 80530560    # ft1_w2.freq
.word 0    # ft1_w2.phase
.word 50    # ft1_w2.env
.word 16382    # ft1_w2.gain
.word 50    # ft1_w2.length
.word 8    # ft1_w2.conf
.word 107374272    # ft3_w0.freq
.word 0    # ft3_w0.phase
.word 0    # ft3_w0.env
.word 16382    # ft3_w0.gain
.word 50    # ft3_w0.length
.word 8    # ft3_w0.conf
.word 107374272    # ft3_w1.freq
.word 0    # ft3_w1.phase
.word 0    # ft3_w1.env
.word 8191    # ft3_w1.gain
.word 50    # ft3_w1.length
.word 9    # ft3_w1.conf
.word 107374272    # ft3_w2.freq
.word 0    # ft3_w2.phase
.word 50    # ft3_w2.env
.word 16382    # ft3_w2.gain
.word 50    # ft3_w2.length
.word 8    # ft3_w2.conf
.word 134217792    # ft4_w0.freq
.word 0    # ft4_w0.phase
.word 0    # ft4_w0.env
.word 16382    # ft4_w0.gain
.word 50    # ft4_w0.length
.word 8    # ft4_w0.conf
.word 134217792    # ft4_w1.freq
.word 0    # ft4_w1.phase
.word 0    # ft4_w1.env
.word 8191    # ft4_w1.gain
.word 50    # ft4_w1.length
.word 9    # ft4_w1.conf
.word 134217792    # ft4_w2.freq
.word 0    # ft4_w2.phase
.word 50    # ft4_w2.env
.word 16382    # ft4_w2.gain
.word 50    # ft4_w2.length
.word 8    # ft4_w2.conf
.word 161061312    # ft5_w0.freq
.word 0    # ft5_w0.phase
.word 0    # ft5_w0.env
.word 16382    # ft5_w0.gain
.word 50    # ft5_w0.length
.word 8    # ft5_w0.conf
.word 161061312    # ft5_w1.freq
.word 0    # ft5_w1.phase
.word 0    # ft5_w1.env
.word 8191    # ft5_w1.gain
.word 50    # ft5_w1.length
.word 9    # ft5_w1.conf
.word 161061312    # ft5_w2.freq
.word 0    # ft5_w2.phase
.word 50    # ft5_w2.env
.word 16382    # ft5_w2.gain
.word 50    # ft5_w2.length
.word 8    # ft5_w2.conf
.word 187904832    # ft6_w0.freq
.word 0    # ft6_w0.phase
.word 0    # ft6_w0.env
.word 16382    # ft6_w0.gain
.word 50    # ft6_w0.length
.word 8    # ft6_w0.conf
.word 187904832    # ft6_w1.freq
.word 0    # ft6_w1.phase
.word 0    # ft6_w1.env
.word 8191    # ft6_w1.gain
.word 50    # ft6_w1.length
.word 9    # ft6_w1.conf
.word 187904832    # ft6_w2.freq
.word 0    # ft6_w2.phase
.word 50    # ft6_w2.env
.word 16382    # ft6_w2.gain
.word 50    # ft6_w2.length
.word 8    # ft6_w2.conf
.word 214748352    # ft7_w0.freq
.word 0    # ft7_w0.phase
.word 0    # ft7_w0.env
.word 16382    # ft7_w0.gain
.word 50    # ft7_w0.length
.word 8    # ft7_w0.conf
.word 214748352    # ft7_w1.freq
.word 0    # ft7_w1.phase
.word 0    # ft7_w1.env
.word 8191    # ft7_w1.gain
.word 50    # ft7_w1.length
.word 9    # ft7_w1.conf
.word 214748352    # ft7_w2.freq
.word 0    # ft7_w2.phase
.word 50    # ft7_w2.env
.word 16382    # ft7_w2.gain
.word 50    # ft7_w2.length
.word 8    # ft7_w2.conf
.word 241591872    # ft8_w0.freq
.word 0    # ft8_w0.phase
.word 0    # ft8_w0.env
.word 16382    # ft8_w0.gain
.word 50    # ft8_w0.length
.word 8    # ft8_w0.conf
.word 241591872    # ft8_w1.freq
.word 0    # ft8_w1.phase
.word 0    # ft8_w1.env
.word 8191    # ft8_w1.gain
.word 50    # ft8_w1.length
.word 9    # ft8_w1.conf
.word 241591872    # ft8_w2.freq
.word 0    # ft8_w2.phase
.word 50    # ft8_w2.env
.word 16382    # ft8_w2.gain
.word 50    # ft8_w2.length
.word 8    # ft8_w2.conf
.word 268435392    # ft9_w0.freq
.word 0    # ft9_w0.phase
.word 0    # ft9_w0.env
.word 16382    # ft9_w0.gain
.word 50    # ft9_w0.length
.word 8    # ft9_w0.conf
.word 268435392    # ft9_w1.freq
.word 0    # ft9_w1.phase
.word 0    # ft9_w1.env
.word 8191    # ft9_w1.gain
.word 50    # ft9_w1.length
.word 9    # ft9_w1.conf
.word 268435392    # ft9_w2.freq
.word 0    # ft9_w2.phase
.word 50    # ft9_w2.env
.word 16382    # ft9_w2.gain
.word 50    # ft9_w2.length
.word 8    # ft9_w2.conf
.word 295278912    # ft10_w0.freq
.word 0    # ft10_w0.phase
.word 0    # ft10_w0.env
.word 16382    # ft10_w0.gain
.word 50    # ft10_w0.length
.word 8    # ft10_w0.conf
.word 295278912    # ft10_w1.freq
.word 0    # ft10_w1.phase
.word 0    # ft10_w1.env
.word 8191    # ft10_w1.gain
.word 50    # ft10_w1.length
.word 9    # ft10_w1.conf
.word 295278912    # ft10_w2.freq
.word 0    # ft10_w2.phase
.word 50    # ft10_w2.env
.word 16382    # ft10_w2.gain
.word 50    # ft10_w2.length
.word 8    # ft10_w2.conf
.word 322122624    # ft11_w0.freq
.word 0    # ft11_w0.phase
.word 0    # ft11_w0.env
.word 16382    # ft11_w0.gain
.word 50    # ft11_w0.length
.word 8    # ft11_w0.conf
.word 322122624    # ft11_w1.freq
.word 0    # ft11_w1.phase
.word 0    # ft11_w1.env
.word 8191    # ft11_w1.gain
.word 50    # ft11_w1.length
.word 9    # ft11_w1.conf
.word 322122624    # ft11_w2.freq
.word 0    # ft11_w2.phase
.word 50    # ft11_w2.env
.word 16382    # ft11_w2.gain
.word 50    # ft11_w2.length
.word 8    # ft11_w2.conf
.word 348966144    # ft12_w0.freq
.word 0    # ft12_w0.phase
.word 0    # ft12_w0.env
.word 16382    # ft12_w0.gain
.word 50    # ft12_w0.length
.word 8    # ft12_w0.conf
.word 348966144    # ft12_w1.freq
.word 0    # ft12_w1.phase
.word 0    # ft12_w1.env
.word 8191    # ft12_w1.gain
.word 50    # ft12_w1.length
.word 9    # ft12_w1.conf
.word 348966144    # ft12_w2.freq
.word 0    # ft12_w2.phase
.word 50    # ft12_w2.env
.word 16382    # ft12_w2.gain
.word 50    # ft12_w2.length
.word 8    # ft12_w2.conf
.word 375809664    # ft13_w0.freq
.word 0    # ft13_w0.phase
.word 0    # ft13_w0.env
.word 16382    # ft13_w0.gain
.word 50    # ft13_w0.length
.word 8    # ft13_w0.conf
.word 375809664    # ft13_w1.freq
.word 0    # ft13_w1.phase
.word 0    # ft13_w1.env
.word 8191    # ft13_w1.gain
.word 50    # ft13_w1.length
.word 9    # ft13_w1.conf
.word 375809664    # ft13_w2.freq
.word 0    # ft13_w2.phase
.word 50    # ft13_w2.env
.word 16382    # ft13_w2.gain
.word 50    # ft13_w2.length
.word 8    # ft13_w2.conf
.word 402653184    # ft14_w0.freq
.word 0    # ft14_w0.phase
.word 0    # ft14_w0.env
.word 16382    # ft14_w0.gain
.word 50    # ft14_w0.length
.word 8    # ft14_w0.conf
.word 402653184    # ft14_w1.freq
.word 0    # ft14_w1.phase
.word 0    # ft14_w1.env
.word 8191    # ft14_w1.gain
.word 50    # ft14_w1.length
.word 9    # ft14_w1.conf
.word 402653184    # ft14_w2.freq
.word 0    # ft14_w2.phase
.word 50    # ft14_w2.env
.word 16382    # ft14_w2.gain
.word 50    # ft14_w2.length
.word 8    # ft14_w2.conf
.word 429496704    # ft15_w0.freq
.word 0    # ft15_w0.phase
.word 0    # ft15_w0.env
.word 16382    # ft15_w0.gain
.word 50    # ft15_w0.length
.word 8    # ft15_w0.conf
.word 429496704    # ft15_w1.freq
.word 0    # ft15_w1.phase
.word 0    # ft15_w1.env
.word 8191    # ft15_w1.gain
.word 50    # ft15_w1.length
.word 9    # ft15_w1.conf
.word 429496704    # ft15_w2.freq
.word 0    # ft15_w2.phase
.word 50    # ft15_w2.env
.word 16382    # ft15_w2.gain
.word 50    # ft15_w2.length
.word 8    # ft15_w2.conf
.word 456340224    # ft16_w0.freq
.word 0    # ft16_w0.phase
.word 0    # ft16_w0.env
.word 16382    # ft16_w0.gain
.word 50    # ft16_w0.length
.word 8    # ft16_w0.conf
.word 456340224    # ft16_w1.freq
.word 0    # ft16_w1.phase
.word 0    # ft16_w1.env
.word 8191    # ft16_w1.gain
.word 50    # ft16_w1.length
.word 9    # ft16_w1.conf
.word 456340224    # ft16_w2.freq
.word 0    # ft16_w2.phase
.word 50    # ft16_w2.env
.word 16382    # ft16_w2.gain
.word 50    # ft16_w2.length
.word 8    # ft16_w2.conf
.word -174762500    # myro_w0.freq
.word 0    # myro_w0.phase
.word 0    # myro_w0.env
.word 0    # myro_w0.gain
.word 3    # myro_w0.length
.word 8    # myro_w0.conf
.type __qick_ext, @object
.size __qick_ext, 8
__qick_ext:
.space 8
.type __qick_dmem, @object
.size __qick_dmem, 1024
__qick_dmem:
.space 1024
