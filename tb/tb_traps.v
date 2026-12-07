`timescale 1ns/1ps
module tb_traps;
    reg clk = 0, reset = 1;
    always #5 clk = ~clk;
    core_fixture soc(clk, reset);
    integer passed = 0, retired, good_requests, bad_requests, ticks, j;

    always @(posedge clk) begin
        if (!reset && soc.retired) begin
            if (soc.pc !== retired * 4) $fatal(1, "Unexpected retirement PC %h", soc.pc);
            retired = retired + 1;
        end
        if (!reset && soc.valid) begin
            if (soc.derror) bad_requests = bad_requests + 1;
            else good_requests = good_requests + 1;
        end
    end

    task check_fault;
        input [31:0] instruction, expected_pc;
        input [3:0] expected_cause;
        input integer expected_retired, expected_bad_requests;
        begin
            @(negedge clk); reset = 1;
            repeat (2) @(negedge clk);
            for (j = 0; j < 10; j = j + 1) soc.rom[j] = 32'h00000013;
            soc.rom[0] = 32'h00002023;       // older sw x0,0(x0)
            soc.rom[1] = 32'h05500093;       // older addi x1,x0,85 in WB when fault reaches MEM
            soc.rom[2] = instruction;
            soc.rom[3] = 32'h00102223;       // younger sw x1,4(x0) must be killed
            soc.rom[4] = 32'h00100093;       // younger write to x1 must be killed
            if (expected_pc == 12) begin
                soc.rom[3] = 32'h00100073;   // land here after a non-taken branch
                soc.rom[4] = 32'h00102223;
            end
            soc.ram[0] = 32'hffffffff;
            soc.ram[1] = 32'hdecafbad;
            retired = 0; good_requests = 0; bad_requests = 0; ticks = 0;
            reset = 0;
            while (soc.trapped !== 1'b1 && ticks < 40) begin
                @(negedge clk); ticks = ticks + 1;
            end
            repeat (4) @(negedge clk);
            if (soc.trapped !== 1'b1 || soc.trap_pc !== expected_pc || soc.cause !== expected_cause)
                $fatal(1, "Insn %h: got trap %b PC %h cause %d, expected %h/%d",
                       instruction, soc.trapped, soc.trap_pc, soc.cause, expected_pc, expected_cause);
            if (retired != expected_retired || good_requests != 1 || bad_requests != expected_bad_requests)
                $fatal(1, "Insn %h: retire or bus access count mismatch", instruction);
            if (soc.ram[0] !== 0 || soc.ram[1] !== 32'hdecafbad || soc.dut.regfile.regs[1] !== 85)
                $fatal(1, "Insn %h: older or younger side effect mismatch", instruction);
            passed = passed + 1;
        end
    endtask

    initial begin
        check_fault(32'h00000073, 8, 8, 2, 0); // ECALL
        check_fault(32'h00100073, 8, 3, 2, 0); // EBREAK
        check_fault(32'hffffffff, 8, 2, 2, 0); // unknown opcode
        check_fault(32'h02000133, 8, 2, 2, 0); // MUL
        check_fault(32'h30002173, 8, 2, 2, 0); // CSRRS
        check_fault(32'h02001113, 8, 2, 2, 0); // invalid RV32 SLLI upper bits
        check_fault(32'h00003103, 8, 2, 2, 0); // invalid LOAD width
        check_fault(32'h00003023, 8, 2, 2, 0); // invalid STORE width
        check_fault(32'h00002063, 8, 2, 2, 0); // reserved branch funct3
        check_fault(32'h0000100f, 8, 2, 2, 0); // FENCE.I extension
        check_fault(32'h00101103, 8, 4, 2, 0); // LH at 1
        check_fault(32'h00202103, 8, 4, 2, 0); // LW at 2
        check_fault(32'h001010a3, 8, 6, 2, 0); // SH at 1
        check_fault(32'h00102123, 8, 6, 2, 0); // SW at 2
        check_fault(32'h002000ef, 8, 0, 2, 0); // JAL to PC+2
        check_fault(32'h002000e7, 8, 0, 2, 0); // JALR to address 2
        check_fault(32'h00000163, 8, 0, 2, 0); // taken BEQ to PC+2
        check_fault(32'h00001163, 12, 3, 3, 0); // untaken BNE to PC+2; EBREAK follows
        check_fault(32'hffc02103, 8, 5, 2, 1); // aligned out-of-range LW
        check_fault(32'hfe102e23, 8, 7, 2, 1); // aligned out-of-range SW
        check_fault(32'h3f80016f, 1024, 1, 3, 0); // JAL x2,+1016; next fetch faults
        $display("PASS %0d trap and reset scenarios", passed);
        $finish;
    end
endmodule
