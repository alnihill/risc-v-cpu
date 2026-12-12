# quick pass/fail helpers for the asm tests

.macro PRINT_STR label
    la a0, \label
    li a7, 4
    ecall
.endm

.macro PRINT_CHAR ch
    li a0, \ch
    li a7, 11
    ecall
.endm

.macro PRINT_INT reg
    mv a0, \reg
    li a7, 1
    ecall
.endm

.macro EXIT_PROGRAM
    li a7, 10
    ecall
.endm

.macro PASS_EXIT
    PRINT_STR _tc_pass_str
    EXIT_PROGRAM
.endm

.macro FAIL_EXIT id_reg=s0
    PRINT_STR _tc_fail_str
    PRINT_INT \id_reg
    EXIT_PROGRAM
.endm

.macro DEFINE_TEST_STRINGS
_tc_pass_str: .asciz "PASS"
_tc_fail_str: .asciz "FAIL "
.endm
