`timescale 1ns/1ps
// Single issue, in order; separate zero-wait-state instruction and data ports.
module rv32_core #(parameter RESET_PC = 32'h00000000) (
    input clk, reset,
    output [31:0] imem_addr, input [31:0] imem_rdata, input imem_fault,
    output dmem_valid, output [31:0] dmem_addr, dmem_wdata,
    output [3:0] dmem_wstrb, input [31:0] dmem_rdata, input dmem_fault,
    output reg trapped, output reg [3:0] trap_cause, output reg [31:0] trap_pc,
    output retire_valid, output [31:0] retire_pc,
    output retire_we, output [4:0] retire_rd, output [31:0] retire_data
);
    // IF: the PC drives instruction memory throughout the cycle.
    reg [31:0] if_pc;
    assign imem_addr = if_pc;

    // IF/ID
    reg id_valid, id_fetch_fault;
    reg [31:0] id_pc, id_insn;
    wire [4:0] id_rs1 = id_insn[19:15], id_rs2 = id_insn[24:20];
    wire [31:0] id_imm, id_a, id_b;
    wire [3:0] id_alu_op, id_cause;
    wire id_uses_rs1, id_uses_rs2, id_use_imm, id_use_pc, id_write_rd;
    wire id_load, id_store, id_branch, id_jal, id_jalr, id_fault;
    rv32_decode decode (
        .insn(id_insn), .imm(id_imm), .alu_op(id_alu_op),
        .uses_rs1(id_uses_rs1), .uses_rs2(id_uses_rs2),
        .use_imm(id_use_imm), .use_pc(id_use_pc), .write_rd(id_write_rd),
        .is_load(id_load), .is_store(id_store), .is_branch(id_branch),
        .is_jal(id_jal), .is_jalr(id_jalr), .fault(id_fault), .cause(id_cause)
    );

    // ID/EX
    reg ex_valid, ex_use_imm, ex_use_pc, ex_write_rd;
    reg ex_load, ex_store, ex_branch, ex_jal, ex_jalr, ex_decode_fault;
    reg [31:0] ex_pc, ex_imm, ex_a, ex_b;
    reg [4:0] ex_rs1, ex_rs2, ex_rd;
    reg [2:0] ex_f3;
    reg [3:0] ex_alu_op, ex_decode_cause;

    // EX/MEM
    reg mem_valid, mem_write_rd, mem_load, mem_store, mem_ex_fault;
    reg [31:0] mem_pc, mem_result, mem_store_value;
    reg [4:0] mem_rd;
    reg [2:0] mem_f3;
    reg [3:0] mem_ex_cause;

    // MEM/WB: retire_valid also pulses for stores, branches, and FENCE.
    reg wb_valid, wb_write_rd;
    reg [31:0] wb_pc, wb_data;
    reg [4:0] wb_rd;
    assign retire_valid = wb_valid && !reset;
    assign retire_pc = wb_pc;
    assign retire_we = retire_valid && wb_write_rd && wb_rd != 0;
    assign retire_rd = wb_rd;
    assign retire_data = wb_data;
    rv32_regfile regfile (
        .clk(clk), .we(retire_we), .rd(wb_rd), .wd(wb_data),
        .rs1(id_rs1), .rs2(id_rs2), .a(id_a), .b(id_b)
    );

    // EX forwarding: MEM is the newer producer. Loads become available in WB.
    wire mem_forward = mem_valid && mem_write_rd && !mem_load && mem_rd != 0;
    wire [31:0] src1 = (mem_forward && mem_rd == ex_rs1) ? mem_result :
                       (retire_we && wb_rd == ex_rs1) ? wb_data : ex_a;
    wire [31:0] src2 = (mem_forward && mem_rd == ex_rs2) ? mem_result :
                       (retire_we && wb_rd == ex_rs2) ? wb_data : ex_b;
    wire [31:0] alu_result;
    rv32_alu alu (.a(ex_use_pc ? ex_pc : src1), .b(ex_use_imm ? ex_imm : src2),
                  .op(ex_alu_op), .result(alu_result));

    reg branch_taken;
    always @* begin
        case (ex_f3)
            3'b000: branch_taken = (src1 == src2);
            3'b001: branch_taken = (src1 != src2);
            3'b100: branch_taken = ($signed(src1) < $signed(src2));
            3'b101: branch_taken = ($signed(src1) >= $signed(src2));
            3'b110: branch_taken = (src1 < src2);
            3'b111: branch_taken = (src1 >= src2);
            default: branch_taken = 0;
        endcase
    end
    wire ex_jump = ex_jal || ex_jalr;
    wire take_target = ex_jump || (ex_branch && branch_taken);
    wire [31:0] target = ex_jalr ? ((src1 + ex_imm) & 32'hfffffffe) : (ex_pc + ex_imm);
    wire bad_target = take_target && (target[1:0] != 0);
    wire bad_data = (ex_load || ex_store) &&
                    ((ex_f3[1:0] == 1 && alu_result[0]) ||
                     (ex_f3[1:0] == 2 && alu_result[1:0] != 0));
    wire ex_fault = ex_decode_fault || bad_target || bad_data;
    wire [3:0] ex_cause = ex_decode_fault ? ex_decode_cause : bad_target ? 4'd0 :
                          ex_store ? 4'd6 : 4'd4;
    wire redirect = ex_valid && take_target && !ex_fault;
    wire load_use_stall = ex_valid && ex_load && ex_rd != 0 && id_valid &&
                          ((id_uses_rs1 && id_rs1 == ex_rd) ||
                           (id_uses_rs2 && id_rs2 == ex_rd));

    // MEM: the address retains its byte offset; the external memory returns a whole word.
    wire [3:0] store_mask;
    wire [31:0] loaded_value;
    assign dmem_valid = mem_valid && !mem_ex_fault && !reset && (mem_load || mem_store);
    assign dmem_addr = mem_result;
    assign dmem_wstrb = (dmem_valid && mem_store) ? store_mask : 4'b0000;
    rv32_lsu lsu (.funct3(mem_f3), .offset(mem_result[1:0]), .store_value(mem_store_value),
                  .bus_rdata(dmem_rdata), .store_mask(store_mask),
                  .bus_wdata(dmem_wdata), .load_value(loaded_value));
    wire mem_fault = mem_valid && (mem_ex_fault || (dmem_valid && dmem_fault));
    wire [3:0] mem_cause = mem_ex_fault ? mem_ex_cause : mem_store ? 4'd7 : 4'd5;

    // The validity bits qualify all side effects. On a MEM fault, the older WB
    // instruction still commits at this edge; every younger instruction is killed.
    always @(posedge clk) begin
        if (reset) begin
            if_pc <= RESET_PC;
            id_valid <= 0; ex_valid <= 0; mem_valid <= 0; wb_valid <= 0;
            trapped <= 0; trap_pc <= 0; trap_cause <= 0;
        end else if (trapped || mem_fault) begin
            id_valid <= 0; ex_valid <= 0; mem_valid <= 0; wb_valid <= 0;
            if (mem_fault) begin
                trapped <= 1; trap_pc <= mem_pc; trap_cause <= mem_cause;
            end
        end else begin
            wb_valid <= mem_valid;
            mem_valid <= ex_valid;
            ex_valid <= id_valid && !redirect && !load_use_stall;
            if (redirect) begin
                if_pc <= target;
                id_valid <= 0;
            end else if (!load_use_stall) begin
                if_pc <= if_pc + 4;
                id_valid <= 1;
            end
        end
    end

    // Payload is don't-care in a bubble. IF/ID alone must hold during a load-use stall.
    always @(posedge clk) begin
        if (!load_use_stall) begin
            id_pc <= if_pc;
            id_insn <= imem_rdata;
            id_fetch_fault <= imem_fault;
        end
        ex_pc <= id_pc; ex_imm <= id_imm; ex_a <= id_a; ex_b <= id_b;
        ex_rs1 <= id_rs1; ex_rs2 <= id_rs2; ex_rd <= id_insn[11:7]; ex_f3 <= id_insn[14:12];
        ex_alu_op <= id_alu_op; ex_use_imm <= id_use_imm; ex_use_pc <= id_use_pc;
        ex_write_rd <= id_write_rd; ex_load <= id_load; ex_store <= id_store;
        ex_branch <= id_branch; ex_jal <= id_jal; ex_jalr <= id_jalr;
        ex_decode_fault <= id_fetch_fault || id_fault;
        ex_decode_cause <= id_fetch_fault ? 4'd1 : id_cause;

        mem_pc <= ex_pc; mem_rd <= ex_rd; mem_write_rd <= ex_write_rd;
        mem_load <= ex_load; mem_store <= ex_store; mem_f3 <= ex_f3;
        mem_result <= ex_jump ? (ex_pc + 4) : alu_result;
        mem_store_value <= src2;
        mem_ex_fault <= ex_fault; mem_ex_cause <= ex_cause;

        wb_pc <= mem_pc; wb_rd <= mem_rd; wb_write_rd <= mem_write_rd;
        wb_data <= mem_load ? loaded_value : mem_result;
    end
endmodule
