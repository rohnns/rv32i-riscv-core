`timescale 1ns/1ps
// Ordinary ops use {0, funct3}. SUB and SRA set bit 3.
module rv32_alu(input [31:0] a, b, input [3:0] op, output reg [31:0] result);
    always @* begin
        case (op)
            4'b0000: result = a + b;
            4'b1000: result = a - b;
            4'b0001: result = a << b[4:0];
            4'b0010: result = {31'b0, $signed(a) < $signed(b)};
            4'b0011: result = {31'b0, a < b};
            4'b0100: result = a ^ b;
            4'b0101: result = a >> b[4:0];
            4'b1101: result = $signed(a) >>> b[4:0];
            4'b0110: result = a | b;
            4'b0111: result = a & b;
            4'b1111: result = b;                         // LUI
            default: result = 0;
        endcase
    end
endmodule
