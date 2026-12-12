.include "test_common.inc"

.section .text.init
.globl _start
_start:
    # check misa is RV32I
    li s0, 1
    csrr t0, misa
    li t1, 0x40000100
    bne t0, t1, fail

    # test all 6 Zicsr ops on mscratch
    li s0, 2
    csrw mscratch, zero
    csrr t0, mscratch
    bnez t0, fail

    li s0, 3
    csrrwi t0, mscratch, 0x15
    bnez t0, fail
    csrr t0, mscratch
    li t1, 0x15
    bne t0, t1, fail

    li s0, 4
    csrrsi t0, mscratch, 0x0a
    li t1, 0x15
    bne t0, t1, fail
    csrr t0, mscratch
    li t1, 0x1f
    bne t0, t1, fail

    li s0, 5
    csrrci t0, mscratch, 0x05
    li t1, 0x1f
    bne t0, t1, fail
    csrr t0, mscratch
    li t1, 0x1a
    bne t0, t1, fail

    li s0, 6
    li t2, 0xa5a55a5a
    csrrw t0, mscratch, t2
    li t1, 0x1a
    bne t0, t1, fail
    csrr t0, mscratch
    bne t0, t2, fail

    li s0, 7
    li t2, 0x00ff00ff
    csrrs t0, mscratch, t2
    li t1, 0xa5a55a5a
    bne t0, t1, fail
    csrr t0, mscratch
    li t1, 0xa5ff5aff
    bne t0, t1, fail

    li s0, 8
    li t2, 0xa5005a00
    csrrc t0, mscratch, t2
    li t1, 0xa5ff5aff
    bne t0, t1, fail
    csrr t0, mscratch
    li t1, 0x00ff00ff
    bne t0, t1, fail

    # swap mtvec to our own trap handler, ecall, then restore it
    li s0, 9
    csrr s1, mtvec
    la t0, test_trap
    csrw mtvec, t0
    csrr t1, mtvec
    bne t0, t1, restore_fail

    li s2, 0
ecall_site:
    ecall
    li t0, 1
    bne s2, t0, restore_fail

    csrw mtvec, s1
    PASS_EXIT

test_trap:
    csrr t0, mcause
    li t1, 11
    bne t0, t1, restore_fail
    csrr t0, mepc
    la t1, ecall_site
    bne t0, t1, restore_fail
    addi t0, t0, 4
    csrw mepc, t0
    li s2, 1
    mret

restore_fail:
    csrw mtvec, s1
fail:
    FAIL_EXIT

.section .rodata
DEFINE_TEST_STRINGS
