`timescale 1ns/1ps
module tb_core;
    reg clk = 0, reset = 1;
    always #5 clk = ~clk;
    core_fixture soc(clk, reset);
    reg [1023:0] image_path, trace_path;
    integer trace_fd, scanned, cycles = 0, retired = 0, stores_seen = 0, stores_expected = 0;
    integer stalls = 0, redirects = 0;
    reg [31:0] exp_pc, exp_data, exp_addr, exp_wdata;
    reg [7:0] exp_rd;
    reg [3:0] exp_mask, last_mask;
    reg [31:0] last_addr, last_wdata;
    reg was_stalled = 0, was_redirected = 0;
    reg [31:0] held_fetch_pc, held_decode_pc, held_insn, expected_target;
    integer lane;

    initial begin
        if (!$value$plusargs("image=%s", image_path) || !$value$plusargs("trace=%s", trace_path))
            $fatal(1, "Pass +image=... +trace=...");
        $readmemh(image_path, soc.rom);
        trace_fd = $fopen(trace_path, "r");
        if (trace_fd == 0) $fatal(1, "Cannot open %0s", trace_path);
        if ($test$plusargs("vcd")) begin
            $dumpfile("build/pipeline.vcd");
            $dumpvars(0, tb_core);
        end
        repeat (3) @(negedge clk);
        reset = 0;
    end

    always @(posedge clk) begin
        // Latch the MEM bus transaction so it lines up with that instruction in WB.
        last_mask <= (soc.valid && !soc.derror) ? soc.strobe : 4'b0;
        last_addr <= soc.addr;
        last_wdata <= soc.wdata;
        if (!reset) begin
            cycles = cycles + 1;
            if (cycles > 500) $fatal(1, "Timeout near fetch PC %h", soc.iaddr);
            if (was_stalled && (soc.iaddr !== held_fetch_pc || soc.dut.id_pc !== held_decode_pc ||
                    soc.dut.id_insn !== held_insn || soc.dut.ex_valid !== 1'b0))
                $fatal(1, "Load-use interlock failed at PC %h", held_decode_pc);
            if (was_redirected && (soc.iaddr !== expected_target ||
                    soc.dut.id_valid !== 1'b0 || soc.dut.ex_valid !== 1'b0))
                $fatal(1, "Redirect failed to flush both younger stages, target %h", expected_target);
            was_stalled = soc.dut.load_use_stall && !soc.dut.mem_fault;
            was_redirected = soc.dut.redirect && !soc.dut.mem_fault;
            if (was_stalled) begin
                stalls = stalls + 1; held_fetch_pc = soc.iaddr;
                held_decode_pc = soc.dut.id_pc; held_insn = soc.dut.id_insn;
            end
            if (was_redirected) begin
                redirects = redirects + 1; expected_target = soc.dut.target;
            end
            if (soc.valid && !soc.derror && |soc.strobe) stores_seen = stores_seen + 1;
            if (soc.retired || soc.trapped) begin
                scanned = $fscanf(trace_fd, "%h %h %h %h %h %h", exp_pc, exp_rd,
                                  exp_data, exp_mask, exp_addr, exp_wdata);
                if (scanned != 6) $fatal(1, "Trace ended early after %0d retirements", retired);
                if (soc.trapped) begin
                    if (exp_rd !== 8'hff || soc.cause !== 4'd3 || soc.trap_pc !== exp_pc)
                        $fatal(1, "Unexpected trap %0d at %h; expected PC %h", soc.cause, soc.trap_pc, exp_pc);
                    if (stores_expected != stores_seen) $fatal(1, "Extra data-bus store");
                    if ($test$plusargs("hazards") && (stalls != 4 || redirects != 2))
                        $fatal(1, "Expected 4 stalls / 2 redirects, got %0d / %0d", stalls, redirects);
                    $display("PASS %0s: %0d retirements, %0d stalls, %0d redirects", image_path, retired, stalls, redirects);
                    $finish;
                end else begin
                    retired = retired + 1;
                    if (exp_rd == 8'hff || soc.pc !== exp_pc || soc.write_rd !== (exp_rd != 0))
                        $fatal(1, "Retirement mismatch at step %0d: PC %h, expected %h", retired, soc.pc, exp_pc);
                    if (soc.write_rd && (soc.rd !== exp_rd[4:0] || soc.data !== exp_data))
                        $fatal(1, "PC %h wrote x%0d=%h, expected x%0d=%h", soc.pc, soc.rd, soc.data, exp_rd, exp_data);
                    if (last_mask !== exp_mask) $fatal(1, "Wrong store mask at PC %h", soc.pc);
                    if (exp_mask != 0) begin
                        stores_expected = stores_expected + 1;
                        if (last_addr !== exp_addr) $fatal(1, "Wrong store address at PC %h", soc.pc);
                        for (lane = 0; lane < 4; lane = lane + 1)
                            if (exp_mask[lane] && last_wdata[8*lane +: 8] !== exp_wdata[8*lane +: 8])
                                $fatal(1, "Wrong store lane %0d at PC %h", lane, soc.pc);
                    end
                end
            end
        end
    end
endmodule
