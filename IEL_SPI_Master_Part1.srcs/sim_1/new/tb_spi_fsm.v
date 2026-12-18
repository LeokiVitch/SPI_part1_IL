`timescale 1ns/1ps

module tb_spi_fsm;
    reg sys_clk = 1'b0;
    reg sys_rst_n = 1'b0;
    reg spi_en = 1'b0;
    reg start = 1'b0;
    reg fall_en = 1'b0;
    reg rise_en = 1'b0;
    wire sclk;
    wire clk_div_en;
    wire load;
    wire latch_rx;
    wire assert_cs;
    wire deassert_cs;
    wire busy;
    wire done;

    integer half_count = 0;
    reg next_is_fall = 1'b1;
    integer bit_index;

    spi_fsm dut (
        .sys_clk(sys_clk), .sys_rst_n(sys_rst_n), .spi_en(spi_en),
        .start(start), .fall_en(fall_en), .rise_en(rise_en), .sclk(sclk),
        .clk_div_en(clk_div_en), .load(load), .latch_rx(latch_rx),
        .assert_cs(assert_cs), .deassert_cs(deassert_cs), .busy(busy), .done(done)
    );

    always #10 sys_clk = ~sys_clk;

    // Model the divider with alternating pulses three sys_clk cycles apart.
    always @(negedge sys_clk) begin
        fall_en <= 1'b0;
        rise_en <= 1'b0;
        if (!sys_rst_n || !clk_div_en) begin
            half_count   <= 0;
            next_is_fall <= 1'b1;
        end else if (half_count == 2) begin
            half_count   <= 0;
            next_is_fall <= !next_is_fall;
            fall_en      <= next_is_fall;
            rise_en      <= !next_is_fall;
        end else begin
            half_count <= half_count + 1;
        end
    end

    task check;
        input condition;
        input [8*96-1:0] message;
        begin
            if (condition !== 1'b1) begin
                $display("FAIL tb_spi_fsm @ %0t: %0s", $time, message);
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

    initial begin
        repeat (5) tick;
        @(negedge sys_clk);
        sys_rst_n = 1'b1;
        tick;
        check(sclk && !busy && !done && !load && !assert_cs &&
              !deassert_cs && !latch_rx && !clk_div_en, "Incorrect reset state");

        @(negedge sys_clk);
        spi_en = 1'b1;
        start = 1'b1;
        tick;
        check(busy && clk_div_en && load && assert_cs && sclk && !done,
              "Accepted start must assert busy, the divider, load, and assert_cs");

        @(negedge sys_clk);
        start = 1'b0;
        tick;
        check(!load && !assert_cs, "Start controls must last one cycle");

        for (bit_index = 0; bit_index < 16; bit_index = bit_index + 1) begin
            @(negedge sclk);
            #1;
            check(busy && clk_div_en && fall_en && !done, "Unexpected SCLK falling edge");

            // Issue another start while SPI is still enabled and busy.
            if (bit_index == 4) begin
                @(negedge sys_clk);
                start = 1'b1;
                tick;
                check(busy && !load && !assert_cs, "Busy start restarted the transfer");
                @(negedge sys_clk);
                start = 1'b0;
            end

            @(posedge sclk);
            #1;
            check(rise_en && busy, "Each SCLK rising edge must sample one bit while busy");
            if (bit_index < 15) begin
                check(clk_div_en && !done && !latch_rx && !deassert_cs,
                      "Transfer completed before the 16th sampled bit");
            end else begin
                check(done && latch_rx && deassert_cs && !clk_div_en,
                      "The 16th bit must start DONE and stop the divider");
            end
        end

        repeat (12) begin
            tick;
            check(sclk && !busy && !done && !load && !assert_cs &&
                  !latch_rx && !deassert_cs && !clk_div_en,
                  "DONE must be one cycle and a busy start must not be queued");
        end

        $display("PASS tb_spi_fsm");
        $finish;
    end

    initial begin
        #10000;
        check(1'b0, "Timed out waiting for the transfer");
    end
endmodule
