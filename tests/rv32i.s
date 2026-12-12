.include "test_common.inc"

.section .text.init
.globl _start
_start:
    # basic ALU + immediates
    li s0, 1
    li t0, 10
    addi t0, t0, 32
    li t1, 42
    bne t0, t1, fail

    li s0, 2
    sub t0, t1, t0
    bnez t0, fail
    addi t0, zero, -5
    sub t0, t1, t0
    li t2, 47
    bne t0, t2, fail

    li s0, 3
    li t0, 0x12345000
    auipc t1, 0
    beq t0, t1, fail            # auipc shouldn't match a random constant

    li s0, 4
    li t0, 0x0f0f0f0f
    ori t1, t0, 0x55
    xori t1, t1, 0x0a
    andi t1, t1, 0xff
    li t2, 0x55
    bne t1, t2, fail

    # shifts (make sure srai sign-extends!)
    li s0, 5
    li t0, 1
    slli t0, t0, 31
    li t1, 0x80000000
    bne t0, t1, fail

    li s0, 6
    srli t2, t0, 4
    li t1, 0x08000000
    bne t2, t1, fail

    li s0, 7
    srai t2, t0, 4
    li t1, 0xf8000000
    bne t2, t1, fail

    # unsigned vs signed comparisons (sltu/sltiu)
.macro CHK_SLTU id, a, b, exp
    li s0, \id
    li t0, \a
    li t1, \b
    sltu t2, t0, t1
    li t3, \exp
    bne t2, t3, fail
.endm

.macro CHK_SLTIU id, a, imm, exp
    li s0, \id
    li t0, \a
    sltiu t2, t0, \imm
    li t3, \exp
    bne t2, t3, fail
.endm

    CHK_SLTU   8,  0x00000003, 0x00000007, 1
    CHK_SLTU   9,  0x00000007, 0x00000003, 0
    CHK_SLTU  10,  0x7fffffff, 0x80000000, 1
    CHK_SLTU  11,  0xffffffff, 0x00000001, 0
    CHK_SLTIU 12,  0x00000000, 1, 1
    CHK_SLTIU 13,  0x7fffffff, -1, 1
    CHK_SLTIU 14,  0xffffffff, -1, 0

    # signed comparisons + branches
    li s0, 15
    li t0, -1
    li t1, 1
    slt t2, t0, t1
    li t3, 1
    bne t2, t3, fail
    bge t0, t1, fail
    bltu t0, t1, fail

    # jal / jalr return address
    li s0, 17
    jal t0, 1f
ret_jal:
    j fail
1:
    la t1, ret_jal
    bne t0, t1, fail

    li s0, 18
    la t2, 1f
    jalr t0, t2, 0
ret_jalr:
    j fail
1:
    la t1, ret_jalr
    bne t0, t1, fail

    # read/write loaded .data and .bss
    li s0, 19
    la t0, g_data_word
    lw t1, 0(t0)
    li t2, 0x11223344
    bne t1, t2, fail

    li s0, 20
    li t2, 0xaabbccdd
    sw t2, 0(t0)
    lw t1, 0(t0)
    bne t1, t2, fail

    li s0, 21
    la t0, g_bss_buf
    lw t1, 0(t0)
    bnez t1, fail

    li s0, 22
    li t1, 0x81
    sb t1, 0(t0)
    lb t2, 0(t0)
    li t3, -127
    bne t2, t3, fail
    lbu t2, 0(t0)
    li t3, 0x81
    bne t2, t3, fail

    li s0, 23
    li t1, 0x8001
    sh t1, 2(t0)
    lh t2, 2(t0)
    li t3, -32767
    bne t2, t3, fail
    lhu t2, 2(t0)
    li t3, 0x8001
    bne t2, t3, fail

    PASS_EXIT

fail:
    FAIL_EXIT

.section .rodata
DEFINE_TEST_STRINGS

.section .data
g_data_word:
    .word 0x11223344

.section .bss
    .align 2
g_bss_buf:
    .space 16
