# Run this short dependency sequence with "make wave".
.section .text
.globl _start
_start:
    addi x1, x0, 0x400
    addi x2, x0, 3
    addi x2, x2, 4          # forward ALU result
    add  x3, x2, x2         # both operands take newest x2 (=7), not the older 3
    sw   x3, 0(x1)          # immediately forward store data
    lw   x4, 0(x1)
    add  x5, x4, x2         # stall 1: load -> ALU
    sw   x5, 4(x1)
    lw   x6, 4(x1)
    sw   x6, 8(x1)          # stall 2: load -> store data
    lw   x7, 8(x1)
    beq  x7, x5, taken      # stall 3: load -> branch
    sw   x0, 0(x1)          # both wrong-path operations must disappear
    ecall
taken:
    sw   x1, 12(x1)
    lw   x8, 12(x1)
    sw   x5, 16(x8)         # stall 4: load -> address
    lw   x0, 0(x1)          # destination x0 is never a producer
    addi x9, x0, 7
    lw   x7, 16(x1)
    addi x9, x0, 7          # imm[4:0] aliases x7; no true dependency
    addi x10, x0, 32
    nop
    nop
    add  x11, x10, x7       # same-edge WB -> ID bypass
    auipc x12, 0
    addi x12, x12, 21       # odd byte address; JALR clears bit 0
    jalr x13, 0(x12)
    sw   x0, 4(x1)
    .word 0xffffffff
    addi x14, x13, 0        # consumes the link
    ebreak
