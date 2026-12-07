`timescale 1ns/1ps
// Decode runs in ID. uses_rs* describe real operands for the load-use interlock.
module rv32_decode (
    input [31:0] insn,
    output reg [31:0] imm,
    output reg [3:0] alu_op,
    output reg uses_rs1, uses_rs2, use_imm, use_pc, write_rd,
    output reg is_load, is_store, is_branch, is_jal, is_jalr,
    output reg fault,
    output reg [3:0] cause
);
    wire [6:0] opcode = insn[6:0];
    wire [2:0] f3 = insn[14:12];
    wire [6:0] f7 = insn[31:25];
    wire [31:0] i_imm = {{20{insn[31]}}, insn[31:20]};
    wire [31:0] s_imm = {{20{insn[31]}}, insn[31:25], insn[11:7]};
    wire [31:0] b_imm = {{19{insn[31]}}, insn[31], insn[7], insn[30:25], insn[11:8], 1'b0};
    wire [31:0] j_imm = {{11{insn[31]}}, insn[31], insn[19:12], insn[20], insn[30:21], 1'b0};

    always @* begin
        imm = i_imm;
        alu_op = 4'b0000;
        uses_rs1 = 0; uses_rs2 = 0; use_imm = 0; use_pc = 0; write_rd = 0;
        is_load = 0; is_store = 0; is_branch = 0; is_jal = 0; is_jalr = 0;
        fault = 0; cause = 4'd2;
        case (opcode)
            7'b0110111, 7'b0010111: begin                 // LUI, AUIPC
                imm = {insn[31:12], 12'b0};
                use_imm = 1; write_rd = 1;
                use_pc = (opcode == 7'b0010111);
                if (!use_pc) alu_op = 4'b1111;           // pass immediate
            end
            7'b0110011: begin                             // register ALU
                uses_rs1 = 1; uses_rs2 = 1; write_rd = 1;
                alu_op = {insn[30], f3};
                fault = !(f7 == 0 || (f7 == 7'h20 && (f3 == 0 || f3 == 5)));
            end
            7'b0010011: begin                             // immediate ALU
                uses_rs1 = 1; use_imm = 1; write_rd = 1;
                alu_op = {1'b0, f3};
                if (f3 == 1) fault = (f7 != 0);
                if (f3 == 5) begin
                    alu_op[3] = insn[30];
                    fault = !(f7 == 0 || f7 == 7'h20);
                end
            end
            7'b0000011: begin                             // LOAD
                uses_rs1 = 1; use_imm = 1; is_load = 1; write_rd = 1;
                fault = !(f3 == 0 || f3 == 1 || f3 == 2 || f3 == 4 || f3 == 5);
            end
            7'b0100011: begin                             // STORE
                uses_rs1 = 1; uses_rs2 = 1; use_imm = 1; is_store = 1;
                imm = s_imm; fault = (f3 > 2);
            end
            7'b1100011: begin                             // conditional branch
                uses_rs1 = 1; uses_rs2 = 1; is_branch = 1; imm = b_imm;
                fault = (f3 == 2 || f3 == 3);
            end
            7'b1101111: begin                             // JAL
                is_jal = 1; write_rd = 1; imm = j_imm;
            end
            7'b1100111: begin                             // JALR
                is_jalr = 1; uses_rs1 = 1; write_rd = 1; fault = (f3 != 0);
            end
            7'b0001111: fault = (f3 != 0);                // FENCE: ordered buses
            7'b1110011: begin                             // ECALL / EBREAK
                fault = 1;
                if (insn == 32'h00000073) cause = 4'd8;
                if (insn == 32'h00100073) cause = 4'd3;
            end
            default: fault = 1;
        endcase
    end
endmodule
