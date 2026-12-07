`timescale 1ns/1ps
module basys3_top #(parameter ROM_FILE = "demo.mem") (
    input clk100, btnC, input [7:0] sw, output [15:0] led
);
    // Free-running power-of-two divider. All CPU/SoC registers share the BUFG clock.
    reg [1:0] divider = 2'b00;
    always @(posedge clk100) divider <= divider + 1'b1;
    wire clk;
    BUFG u_cpu_clock (.I(divider[1]), .O(clk));

    (* ASYNC_REG = "TRUE" *) reg [2:0] reset_sync = 3'b111;
    (* ASYNC_REG = "TRUE" *) reg [7:0] sw_meta = 0, sw_sync = 0;
    always @(posedge clk) begin
        reset_sync <= {reset_sync[1:0], btnC};
        sw_meta <= sw;
        sw_sync <= sw_meta;
    end

    wire [31:0] iaddr, insn, addr, wdata, rdata;
    wire req, ierror, derror, trap;
    wire [3:0] wstrb;
    rv32_core cpu (
        .clk(clk), .reset(reset_sync[2]), .imem_addr(iaddr), .imem_rdata(insn),
        .imem_fault(ierror), .dmem_valid(req), .dmem_addr(addr), .dmem_wdata(wdata),
        .dmem_wstrb(wstrb), .dmem_rdata(rdata), .dmem_fault(derror),
        .trapped(trap), .trap_pc(), .trap_cause(),
        .retire_valid(), .retire_pc(), .retire_we(), .retire_rd(), .retire_data()
    );

    // 1 KiB ROM and 1 KiB RAM occupy separate address spaces.
    reg [31:0] rom [0:255];
    (* ram_style = "distributed" *) reg [31:0] ram [0:255];
    initial $readmemh(ROM_FILE, rom);
    assign ierror = (iaddr[31:10] != 0);
    assign insn = rom[iaddr[9:2]];

    reg [14:0] led_value;
    wire ram_hit = (addr[31:10] == 0);
    wire sw_hit  = (addr[31:2] == (32'h40000000 >> 2));
    wire led_hit = (addr[31:2] == (32'h40000004 >> 2));
    wire writing = |wstrb;
    assign derror = !(ram_hit || led_hit || (sw_hit && !writing));
    assign rdata = ram_hit ? ram[addr[9:2]] : sw_hit ? {24'b0, sw_sync} :
                   led_hit ? {17'b0, led_value} : 32'b0;
    genvar lane;
    generate for (lane = 0; lane < 4; lane = lane + 1) begin : gen_ram_lane
        always @(posedge clk)
            if (req && ram_hit && wstrb[lane])
                ram[addr[9:2]][8*lane +: 8] <= wdata[8*lane +: 8];
    end endgenerate
    always @(posedge clk) begin
        if (reset_sync[2]) led_value <= 0;
        else if (req && led_hit) begin
            if (wstrb[0]) led_value[7:0] <= wdata[7:0];
            if (wstrb[1]) led_value[14:8] <= wdata[14:8];
        end
    end
    assign led = {trap, led_value};
endmodule
