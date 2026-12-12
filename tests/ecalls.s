.include "test_common.inc"

.section .text.init
.globl _start
_start:
    # print positive, zero, negative ints
    li a0, 123
    li a7, 1
    ecall
    PRINT_CHAR ' '

    li a0, 0
    li a7, 1
    ecall
    PRINT_CHAR ' '

    li a0, -45
    li a7, 1
    ecall
    PRINT_CHAR '\n'

    # read 3 ints from input.txt and check we got what we sent
    li s0, 1
    li a7, 5
    ecall
    li t0, 7
    bne a0, t0, fail

    li s0, 2
    li a7, 5
    ecall
    bnez a0, fail

    li s0, 3
    li a7, 5
    ecall
    li t0, -99
    bne a0, t0, fail

    PASS_EXIT

fail:
    FAIL_EXIT

.section .rodata
DEFINE_TEST_STRINGS
