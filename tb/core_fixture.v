`timescale 1ns/1ps
// Separate instruction and data spaces. Uninitialized RAM helps expose bad dependencies.
module core_fixture(input clk, reset);
    reg [31:0] rom [0:255];
    reg [31:0] ram [0:1023];
    wire [31:0] iaddr, addr, wdata;
    wire valid, trapped, retired, write_rd;
    wire [31:0] trap_pc, pc, data;
    wire [4:0] rd;
    wire [3:0] strobe, cause;
    wire ierror = (iaddr[31:10] != 0);
    wire derror = (addr[31:12] != 0);
    rv32_core dut (
        .clk(clk), .reset(reset), .imem_addr(iaddr), .imem_rdata(rom[iaddr[9:2]]),
        .imem_fault(ierror), .dmem_valid(valid), .dmem_addr(addr), .dmem_wdata(wdata),
        .dmem_wstrb(strobe), .dmem_rdata(ram[addr[11:2]]), .dmem_fault(derror),
        .trapped(trapped), .trap_pc(trap_pc), .trap_cause(cause),
        .retire_valid(retired), .retire_pc(pc), .retire_we(write_rd), .retire_rd(rd),
        .retire_data(data)
    );
    integer i;
    always @(posedge clk)
        if (valid && !derror)
            for (i = 0; i < 4; i = i + 1)
                if (strobe[i]) ram[addr[11:2]][8*i +: 8] <= wdata[8*i +: 8];
endmodule
