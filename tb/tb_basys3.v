`timescale 1ns/1ps
// Icarus model for the only Xilinx primitive. Exclude this file from synthesis.
module BUFG(input I, output O);
    assign O = I;
endmodule

module tb_basys3;
    reg clk100 = 0, btnC = 1;
    reg [7:0] sw = 0;
    wire [15:0] led;
    always #5 clk100 = ~clk100;
    basys3_top #(.ROM_FILE("firmware/demo.mem")) board(.clk100(clk100), .btnC(btnC), .sw(sw), .led(led));

    task check_switches;
        input [7:0] n;
        integer wanted, ticks;
        begin
            @(negedge clk100);
            sw = n;
            wanted = n * (n + 1) / 2;
            ticks = 0;
            while (led !== wanted[15:0] && ticks < 4000) begin
                @(negedge board.clk);
                ticks = ticks + 1;
                if (led[15] === 1'b1) $fatal(1, "CPU trap for switch input %0d", n);
            end
            if (led !== wanted[15:0]) $fatal(1, "SW=%0d gave LEDs %h, expected %h", n, led, wanted);
        end
    endtask

    initial begin
        repeat (8) @(negedge board.clk);
        btnC = 0;
        check_switches(5);
        check_switches(1);
        check_switches(0);
        check_switches(16);
        check_switches(255);
        @(negedge clk100); btnC = 1;
        repeat (8) @(negedge board.clk);
        if (led !== 0) $fatal(1, "Reset did not clear LED output");
        btnC = 0;
        check_switches(7);
        $display("PASS Basys 3: six switch settings, LED output, reset and restart");
        $finish;
    end
    initial begin
        #1000000;
        $fatal(1, "Board clock/demo timeout");
    end
endmodule
