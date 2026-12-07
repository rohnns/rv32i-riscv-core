`timescale 1ns/1ps
module rv32_regfile (
    input clk, input we, input [4:0] rd, input [31:0] wd,
    input [4:0] rs1, rs2, output [31:0] a, b
);
    reg [31:0] regs [0:31];
    always @(posedge clk)
        if (we && rd != 0) regs[rd] <= wd;

    // A consumer in ID must see a producer writing WB on this same edge.
    assign a = (rs1 == 0) ? 0 : (we && rd == rs1) ? wd : regs[rs1];
    assign b = (rs2 == 0) ? 0 : (we && rd == rs2) ? wd : regs[rs2];
endmodule
