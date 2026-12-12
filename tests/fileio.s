.include "test_common.inc"

.macro SYS_OPEN path, mode
    la a0, \path
    li a1, \mode
    li a7, 1024
    ecall
.endm

.macro SYS_READ fd_reg, buf_reg, len
    mv a0, \fd_reg
    mv a1, \buf_reg
    li a2, \len
    li a7, 63
    ecall
.endm

.macro SYS_WRITE fd_reg, buf_label, len
    mv a0, \fd_reg
    la a1, \buf_label
    li a2, \len
    li a7, 64
    ecall
.endm

.macro SYS_CLOSE fd_reg
    mv a0, \fd_reg
    li a7, 57
    ecall
.endm

.section .text.init
.globl _start
_start:
    # invalid mode should fail
    li s0, 1
    SYS_OPEN path_a, 2
    li t0, -1
    bne a0, t0, fail

    # missing file shouldn't open (or waste a slot)
    li s0, 2
    SYS_OPEN path_miss, 0
    li t0, -1
    bne a0, t0, fail

    # write from .rodata, close, then make sure closed fd fails
    li s0, 3
    SYS_OPEN path_a, 1
    bltz a0, fail
    mv s1, a0                   # s1 = fda
    SYS_WRITE s1, str_hello, 6
    li t0, 6
    bne a0, t0, fail
    SYS_CLOSE s1

    li s0, 4
    SYS_WRITE s1, str_bad, 3
    bnez a0, fail
    la s2, g_bss_dst
    SYS_READ s1, s2, 10
    bnez a0, fail

    # append mode (two appends in a row)
    li s0, 5
    SYS_OPEN path_a, 9
    bltz a0, fail
    mv s1, a0
    SYS_WRITE s1, str_world, 5
    li t0, 5
    bne a0, t0, fail
    SYS_WRITE s1, str_bang, 1
    li t0, 1
    bne a0, t0, fail
    SYS_CLOSE s1

    # read back onto the stack (12 chars + NUL)
    li s0, 6
    addi sp, sp, -32
    SYS_OPEN path_a, 0
    bltz a0, fail
    mv s1, a0
    mv s2, sp
    SYS_READ s1, s2, 31
    li t0, 12
    bne a0, t0, fail
    SYS_CLOSE s1

    mv a0, sp
    la a1, str_full
    li a2, 13                   # 12 chars + trailing NUL
    jal check_eq
    addi sp, sp, 32

    # read back into .bss too
    li s0, 7
    SYS_OPEN path_a, 0
    bltz a0, fail
    mv s1, a0
    la s2, g_bss_dst
    SYS_READ s1, s2, 31
    li t0, 12
    bne a0, t0, fail
    SYS_CLOSE s1

    la a0, g_bss_dst
    la a1, str_full
    li a2, 13
    jal check_eq

    # opening another file shouldn't overwrite B when we write A
    li s0, 8
    SYS_OPEN path_b, 1
    bltz a0, fail
    mv s1, a0
    SYS_WRITE s1, str_keep_b, 6
    li t0, 6
    bne a0, t0, fail
    SYS_CLOSE s1

    SYS_OPEN path_a, 1
    bltz a0, fail
    mv s1, a0                   # s1 = fda
    SYS_OPEN path_b, 0
    bltz a0, fail
    mv s2, a0                   # s2 = fdb
    SYS_WRITE s1, str_only_a, 6
    li t0, 6
    bne a0, t0, fail
    SYS_CLOSE s1
    SYS_CLOSE s2

    li s0, 9
    SYS_OPEN path_b, 0
    bltz a0, fail
    mv s2, a0
    la s3, g_bss_dst
    SYS_READ s2, s3, 15
    li t0, 6
    bne a0, t0, fail
    SYS_CLOSE s2
    la a0, g_bss_dst
    la a1, str_keep_b
    li a2, 6
    jal check_eq

    # 0-byte write should truncate to 0
    li s0, 10
    SYS_OPEN path_a, 1
    bltz a0, fail
    mv s1, a0
    SYS_WRITE s1, str_only_a, 0
    bnez a0, fail
    SYS_CLOSE s1

    SYS_OPEN path_a, 0
    bltz a0, fail
    mv s1, a0
    la s3, g_bss_dst
    SYS_READ s1, s3, 15
    bnez a0, fail
    SYS_CLOSE s1

    # multi-chunk (>64B): write 100 + append 50 from .bss, read back 150
    li s0, 11
    la t0, g_bss_src
    li t1, 0
    li t2, 150
1:
    andi t3, t1, 31
    addi t3, t3, 'A'
    sb t3, 0(t0)
    addi t0, t0, 1
    addi t1, t1, 1
    blt t1, t2, 1b

    SYS_OPEN path_chunk, 1
    bltz a0, fail
    mv s1, a0
    mv a0, s1
    la a1, g_bss_src
    li a2, 100
    li a7, 64
    ecall
    li t0, 100
    bne a0, t0, fail
    SYS_CLOSE s1

    SYS_OPEN path_chunk, 9
    bltz a0, fail
    mv s1, a0
    mv a0, s1
    la a1, g_bss_src
    addi a1, a1, 100
    li a2, 50
    li a7, 64
    ecall
    li t0, 50
    bne a0, t0, fail
    SYS_CLOSE s1

    SYS_OPEN path_chunk, 0
    bltz a0, fail
    mv s1, a0
    la s2, g_bss_dst
    SYS_READ s1, s2, 155
    li t0, 150
    bne a0, t0, fail
    SYS_CLOSE s1

    la t0, g_bss_dst
    lbu t1, 150(t0)
    bnez t1, fail
    mv a0, t0
    la a1, g_bss_src
    li a2, 150
    jal check_eq

    # open/close cycles + fill all 16 handles + reuse a closed slot
    li s0, 12
    li s2, 20
1:
    SYS_OPEN path_a, 0
    bltz a0, fail
    mv s1, a0
    SYS_CLOSE s1
    addi s2, s2, -1
    bnez s2, 1b

    li s0, 13
    li s2, 0
    li s3, 16
2:
    SYS_OPEN path_a, 0
    bne a0, s2, fail
    addi s2, s2, 1
    blt s2, s3, 2b

    SYS_OPEN path_a, 0
    li t0, -1
    bne a0, t0, fail            # 17th should fail

    li s1, 5
    SYS_CLOSE s1
    SYS_OPEN path_a, 0
    bne a0, s1, fail            # reuses slot 5

    li s2, 0
3:
    SYS_CLOSE s2
    addi s2, s2, 1
    blt s2, s3, 3b

    PASS_EXIT

fail:
    FAIL_EXIT

# compare a2 bytes at a0 and a1
check_eq:
    beqz a2, 2f
1:
    lbu t0, 0(a0)
    lbu t1, 0(a1)
    bne t0, t1, fail
    addi a0, a0, 1
    addi a1, a1, 1
    addi a2, a2, -1
    bnez a2, 1b
2:
    ret

.section .rodata
DEFINE_TEST_STRINGS
path_a:     .asciz "/tmp/rv5_fio_a.txt"
path_b:     .asciz "/tmp/rv5_fio_b.txt"
path_chunk: .asciz "/tmp/rv5_fio_chunk.txt"
path_miss:  .asciz "/tmp/rv5_fio_missing.txt"
str_hello:  .asciz "hello "
str_bad:    .asciz "bad"
str_world:  .asciz "world"
str_bang:   .asciz "!"
str_full:   .asciz "hello world!"
str_keep_b: .asciz "keep_b"
str_only_a: .asciz "only_a"

.section .bss
    .align 2
g_bss_src:
    .space 160
g_bss_dst:
    .space 160
