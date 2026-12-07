# Exercise the base instructions. Register results and stores are compared
# instruction by instruction against a frozen external emulator trace.
.section .text
.globl _start
_start:
    addi x1, x0, -1
    addi x2, x0, 1
    lui  x3, 0x80000
    addi x4, x0, 31
    add  x5, x1, x2
    sub  x5, x3, x2
    slt  x5, x3, x2
    sltu x5, x3, x2
    slti x5, x2, -1
    sltiu x5, x2, -1
    sll  x5, x2, x4
    srl  x5, x3, x4
    sra  x5, x3, x4
    addi x6, x0, 33
    sll  x5, x2, x6
    slli x5, x2, 31
    srli x5, x3, 31
    srai x5, x3, 31
    xor  x6, x3, x1
    or   x7, x3, x2
    and  x8, x6, x7
    xori x9, x1, -2048
    ori  x10, x2, -2048
    andi x11, x1, -2048
    auipc x12, 1
    addi x13, x0, 0x404
    lui  x14, 0x80ff8
    addi x14, x14, 0x301
    sw   x14, -4(x13)
    lb   x15, -4(x13)
    lb   x15, -3(x13)
    lb   x15, -2(x13)
    lb   x15, -1(x13)
    lbu  x15, -2(x13)
    lh   x15, -4(x13)
    lh   x15, -2(x13)
    lhu  x15, -2(x13)
    addi x16, x0, 0x55
    sb   x16, -4(x13)
    sb   x1, -3(x13)
    sb   x16, -2(x13)
    sb   x1, -1(x13)
    lw   x15, -4(x13)
    sh   x14, -4(x13)
    sh   x14, -2(x13)
    lw   x15, -4(x13)
    addi x0, x15, 49
    addi x17, x0, 0
    fence rw,rw
    # Each conditional branch runs both directions. A taken branch skips
    # the following increment; a fall-through retires it.
    .macro test_branch op, a, b
        \op \a, \b, 1f
        addi x17, x17, 1
    1:
    .endm
    test_branch beq, x1, x1
    test_branch beq, x1, x2
    test_branch bne, x1, x2
    test_branch bne, x2, x2
    test_branch blt, x1, x2
    test_branch blt, x2, x1
    test_branch bge, x2, x2
    test_branch bge, x1, x2
    test_branch bltu, x2, x1
    test_branch bltu, x1, x2
    test_branch bgeu, x1, x2
    test_branch bgeu, x2, x1
    addi x18, x0, 3
backward:
    addi x18, x18, -1
    bne x18, x0, backward
    jal x19, subroutine
    jal x0, done
subroutine:
    addi x20, x19, 0
    jalr x0, 0(x19)
done:
    ebreak
