// tb_traffic_light.v
// Self-checking testbench for traffic_light_fsm.
// - Generates a clock and reset
// - Prints every light change with a timestamp
// - Drives enable, pedestrian request, and emergency mode
// - Checks simple safety rules
// - Dumps a VCD waveform for GTKWave

`timescale 1ns/1ps

module tb_traffic_light;

    reg clk;
    reg rst_n;
    reg enable;
    reg ped_request;
    reg emergency_mode;
    wire [1:0] ns_light, ew_light;
    wire ped_walk;

    // Small helper to print light names instead of raw bits
    function [47:0] light_name;
        input [1:0] code;
        begin
            case (code)
                2'b00: light_name = "RED   ";
                2'b01: light_name = "YELLOW";
                2'b10: light_name = "GREEN ";
                default: light_name = "UNK   ";
            endcase
        end
    endfunction

    // Small parameters for fast simulation
    traffic_light_fsm #(
        .GREEN_TIME   (8),
        .YELLOW_TIME  (3),
        .ALL_RED_TIME (2),
        .PED_TIME     (4)
    ) dut (
        .clk            (clk),
        .rst_n          (rst_n),
        .enable         (enable),
        .ped_request    (ped_request),
        .emergency_mode (emergency_mode),
        .ns_light       (ns_light),
        .ew_light       (ew_light),
        .ped_walk       (ped_walk)
    );

    // 10ns clock period (100 MHz, arbitrary for simulation)
    always #5 clk = ~clk;

    reg [1:0] prev_ns, prev_ew;
    reg       prev_ped_walk;
    integer   i;
    integer   error_count;
    integer   ped_seen;
    integer   emergency_seen;

    task wait_cycles;
        input integer cycles;
        begin
            for (i = 0; i < cycles; i = i + 1)
                @(posedge clk);
        end
    endtask

    task pulse_ped_request;
        begin
            @(negedge clk);
            ped_request = 1'b1;
            @(negedge clk);
            ped_request = 1'b0;
        end
    endtask

    task pulse_emergency;
        input integer cycles;
        begin
            @(negedge clk);
            emergency_mode = 1'b1;
            wait_cycles(cycles);
            @(negedge clk);
            emergency_mode = 1'b0;
        end
    endtask

    initial begin
        $dumpfile("traffic_light.vcd");
        $dumpvars(0, tb_traffic_light);

        clk            = 0;
        rst_n          = 0;
        enable         = 1;
        ped_request    = 0;
        emergency_mode = 0;
        error_count    = 0;
        ped_seen       = 0;
        emergency_seen = 0;

        #12;          // hold reset for a bit
        rst_n = 1;

        prev_ns       = ns_light;
        prev_ew       = ew_light;
        prev_ped_walk = ped_walk;

        $display("time\tNS\t\tEW\t\tPED");
        $display("----\t--\t\t--\t\t---");

        wait_cycles(20);
        pulse_ped_request();
        wait_cycles(40);
        pulse_emergency(5);
        wait_cycles(20);

        // Check that enable=0 holds the light outputs stable.
        @(negedge clk);
        enable = 0;
        prev_ns       = ns_light;
        prev_ew       = ew_light;
        prev_ped_walk = ped_walk;
        wait_cycles(5);
        if (ns_light !== prev_ns || ew_light !== prev_ew || ped_walk !== prev_ped_walk) begin
            $display("ERROR at time %0t: outputs changed while enable was low", $time);
            error_count = error_count + 1;
        end
        @(negedge clk);
        enable = 1;

        wait_cycles(80);

        if (!ped_seen) begin
            $display("ERROR: pedestrian request was never served");
            error_count = error_count + 1;
        end

        if (!emergency_seen) begin
            $display("ERROR: emergency mode was never observed");
            error_count = error_count + 1;
        end

        if (error_count == 0)
            $display("\nPASS: all directed checks passed.");
        else
            $display("\nFAIL: %0d check(s) failed.", error_count);

        $finish;
    end

    // Print changes after the DUT updates its registers.
    always @(posedge clk) begin
        #1;
        if (rst_n && (ns_light !== prev_ns || ew_light !== prev_ew || ped_walk !== prev_ped_walk)) begin
            $display("%0t\t%s\t%s\t%b", $time, light_name(ns_light), light_name(ew_light), ped_walk);
            prev_ns       = ns_light;
            prev_ew       = ew_light;
            prev_ped_walk = ped_walk;
        end
    end

    // Safety checks sampled after the DUT updates its registers.
    always @(posedge clk) begin
        #1;

        if (rst_n && ns_light == 2'b10 && ew_light == 2'b10) begin
            $display("ERROR at time %0t: NS and EW both GREEN simultaneously!", $time);
            error_count = error_count + 1;
        end

        if (rst_n && ped_walk && (ns_light != 2'b00 || ew_light != 2'b00)) begin
            $display("ERROR at time %0t: pedestrian walk active while traffic light is not RED/RED", $time);
            error_count = error_count + 1;
        end

        if (rst_n && emergency_mode && (ns_light != 2'b00 || ew_light != 2'b00)) begin
            $display("ERROR at time %0t: emergency mode did not force RED/RED", $time);
            error_count = error_count + 1;
        end

        if (ped_walk)
            ped_seen = 1;

        if (emergency_mode && ns_light == 2'b00 && ew_light == 2'b00)
            emergency_seen = 1;
    end

endmodule
