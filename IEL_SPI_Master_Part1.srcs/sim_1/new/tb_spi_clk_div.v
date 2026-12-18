`timescale 1ns/1ps

module tb_spi_clk_div;
    reg sys_clk = 1'b0;
    reg sys_rst_n = 1'b0;
    reg [7:0] clk_div = 8'd2;
    reg en = 1'b0;
    wire fall_en;
    wire rise_en;

    spi_clk_div dut (
        .sys_clk(sys_clk), .sys_rst_n(sys_rst_n), .clk_div(clk_div),
        .en(en), .fall_en(fall_en), .rise_en(rise_en)
    );

    always #10 sys_clk = ~sys_clk;

    task check;
        input condition;
        input [8*96-1:0] message;
        begin
            if (condition !== 1'b1) begin
                $display("FAIL tb_spi_clk_div @ %0t: %0s", $time, message);
                $finish;
            end
        end
    endtask

    task tick;
        begin
            @(posedge sys_clk);
            #1;
        end
    endtask

    task check_pulses;
        input [7:0] divider_value;
        input integer pulse_total;
        integer pulse_index;
        integer gap_cycle;
        reg expect_fall;
        begin
            @(negedge sys_clk);
            clk_div = divider_value;
            en = 1'b1;
            expect_fall = 1'b1;
            for (pulse_index = 0; pulse_index < pulse_total; pulse_index = pulse_index + 1) begin
                for (gap_cycle = 0; gap_cycle < divider_value; gap_cycle = gap_cycle + 1) begin
                    tick;
                    check(!fall_en && !rise_en, "Pulse arrived before the half-period ended");
                end
                tick;
                check(fall_en == expect_fall && rise_en == !expect_fall,
                      "Expected one pulse, alternating from fall_en");
                expect_fall = !expect_fall;
            end

            @(negedge sys_clk);
            en = 1'b0;
            #1;
            check(!fall_en && !rise_en, "Pulses must be suppressed when disabled");
            repeat (3) begin
                tick;
                check(!fall_en && !rise_en && dut.counter == 0 && dut.phase == 0,
                      "Disabled divider must hold count and phase at zero");
            end
        end
    endtask

    initial begin
        repeat (5) begin
            tick;
            check(!fall_en && !rise_en, "Reset must clear both pulses");
        end
        @(negedge sys_clk);
        sys_rst_n = 1'b1;
        tick;
        check(!fall_en && !rise_en, "Disabled divider pulsed after reset");

        check_pulses(8'd2, 6);
        check_pulses(8'd0, 6);
        check_pulses(8'd255, 2);

        @(negedge sys_clk);
        clk_div = 8'd8;
        en = 1'b1;
        repeat (4) tick;
        @(negedge sys_clk);
        clk_div = 8'd2;
        tick;
        check(fall_en && !rise_en && dut.counter == 0,
              "Lowering clk_div below the current count must cause a wrap");

        $display("PASS tb_spi_clk_div");
        $finish;
    end
endmodule
