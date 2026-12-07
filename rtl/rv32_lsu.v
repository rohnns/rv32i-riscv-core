`timescale 1ns/1ps
// Little-endian byte lanes. Byte enables and write data match the aligned bus word.
module rv32_lsu (
    input [2:0] funct3, input [1:0] offset,
    input [31:0] store_value, bus_rdata,
    output reg [3:0] store_mask, output [31:0] bus_wdata, output reg [31:0] load_value
);
    wire [4:0] shift = {offset, 3'b000};
    wire [31:0] lane_data = bus_rdata >> shift;
    assign bus_wdata = store_value << shift;
    always @* begin
        case (funct3[1:0])
            0: store_mask = 4'b0001 << offset;
            1: store_mask = 4'b0011 << offset;
            default: store_mask = 4'b1111;
        endcase
        case (funct3)
            3'b000: load_value = {{24{lane_data[7]}}, lane_data[7:0]};
            3'b001: load_value = {{16{lane_data[15]}}, lane_data[15:0]};
            3'b100: load_value = {24'b0, lane_data[7:0]};
            3'b101: load_value = {16'b0, lane_data[15:0]};
            default: load_value = bus_rdata;            // aligned LW
        endcase
    end
endmodule
