# Set SW7:SW0 to N. The CPU displays 1 + 2 + ... + N on LD14:LD0.
.section .text
.globl _start
_start:
    lui  x1, 0x40000         # x1 = switch register; x1 + 4 = LEDs
poll:
    lw   x2, 0(x1)
    sw   x2, 0(x0)           # keep the sampled value in scratch RAM
    lw   x3, 0(x0)
    beq  x3, x0, zero        # load-use interlock before the compare
    addi x4, x0, 0
sum:
    add  x4, x4, x3
    addi x3, x3, -1
    bne  x3, x0, sum         # EX forwarding into the backward branch
    jal  x0, display
zero:
    addi x4, x0, 0
display:
    sw   x4, 4(x1)
    jal  x0, poll
