.include "test_common.inc"

.section .text.init
.globl _start
_start:
    # make sure ecall doesn't mess with our sp or mscratch
    li t0, 0xdeadbeef
    csrw mscratch, t0

    li s0, 1
    li sp, 0
    li a0, 42
    li a7, 1
    ecall
    bnez sp, fail

    li s0, 2
    csrr t1, mscratch
    li t0, 0xdeadbeef
    bne t0, t1, fail

    li s0, 3
    li sp, 13
    PRINT_CHAR '!'
    li t0, 13
    bne sp, t0, fail

    PASS_EXIT

fail:
    FAIL_EXIT

.section .rodata
DEFINE_TEST_STRINGS
