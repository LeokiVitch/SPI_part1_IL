`timescale 1ns/1ps

module tb_spi_master;
    reg sys_clk = 1'b0;
    reg sys_rst_n = 1'b0;
    reg spi_en = 1'b0;
    reg [7:0] clk_div = 8'd2;
    reg start = 1'b0;
    reg [15:0] tx_data = 16'h0000;
    reg miso = 1'b0;
    wire cs_n;
    wire sclk;
    wire mosi;
    wire [15:0] rx_data;
    wire busy;
    wire done;

    reg [15:0] peripheral_word;
    reg [15:0] expected_mosi;
    integer falling_edges;
    integer sampled_bits;
    integer frame_count = 0;
    integer half_period_ns;
    time selected_at;
    time last_edge_at;

    spi_master dut (
        .sys_clk(sys_clk), .sys_rst_n(sys_rst_n), .spi_en(spi_en),
        .clk_div(clk_div), .start(start), .tx_data(tx_data), .miso(miso),
        .cs_n(cs_n), .sclk(sclk), .mosi(mosi), .rx_data(rx_data),
        .busy(busy), .done(done)
    );

    always #10 sys_clk = ~sys_clk;

    task check;
        input condition;
        input [8*112-1:0] message;
        begin
            if (condition !== 1'b1) begin
                $display("FAIL tb_spi_master @ %0t: %0s", $time, message);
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

    always @(negedge cs_n) begin
        if (sys_rst_n) begin
            check(sclk && busy, "Chip select must assert while SCLK is idle high");
            frame_count   = frame_count + 1;
            falling_edges = 0;
            sampled_bits  = 0;
            selected_at   = $time;
        end
    end

    // Model the peripheral by changing MISO on SCLK falling edges.
    always @(negedge sclk) begin
        if (sys_rst_n) begin
            check(!cs_n && $time > selected_at, "Chip select must lead the first falling edge");
            check(falling_edges < 16 && falling_edges == sampled_bits,
                  "Unexpected extra or out-of-order falling edge");
            if (falling_edges > 0)
                check($time - last_edge_at == half_period_ns, "Incorrect SCLK high duration");
            miso          = peripheral_word[15 - falling_edges];
            falling_edges = falling_edges + 1;
            last_edge_at  = $time;
        end
    end

    always @(posedge sclk) begin
        if (sys_rst_n) begin
            check(!cs_n && falling_edges == sampled_bits + 1 && sampled_bits < 16,
                  "Unexpected extra or out-of-order rising edge");
            check($time - last_edge_at == half_period_ns, "Incorrect SCLK low duration");
            check(mosi == expected_mosi[15 - sampled_bits], "Incorrect MOSI bit or bit order");
            sampled_bits = sampled_bits + 1;
            last_edge_at = $time;
        end
    end

    always @(posedge cs_n) begin
        if (sys_rst_n)
            check(sclk && falling_edges == 16 && sampled_bits == 16 && $time > last_edge_at,
                  "Chip select must release after all 16 rising edges");
    end

    task check_idle;
        input integer cycles;
        integer cycle_index;
        begin
            for (cycle_index = 0; cycle_index < cycles; cycle_index = cycle_index + 1) begin
                tick;
                check(cs_n && sclk && !busy && !done, "Expected an idle SPI bus");
            end
        end
    endtask

    task run_frame;
        input [7:0] divider_value;
        input [15:0] transmit_word;
        input [15:0] receive_word;
        input inject_busy_start;
        input drop_spi_enable;
        integer previous_frame_count;
        begin
            previous_frame_count = frame_count;
            @(negedge sys_clk);
            clk_div         = divider_value;
            half_period_ns  = (divider_value + 1) * 20;
            tx_data         = transmit_word;
            expected_mosi   = transmit_word;
            peripheral_word = receive_word;
            spi_en          = 1'b1;
            start           = 1'b1;
            @(negedge sys_clk);
            start = 1'b0;

            if (inject_busy_start) begin
                repeat (4) @(posedge sclk);
                @(negedge sys_clk);
                check(busy, "Expected busy before injecting a second start");
                start = 1'b1;
                @(negedge sys_clk);
                start = 1'b0;
            end

            if (drop_spi_enable) begin
                repeat (4) @(posedge sclk);
                @(negedge sys_clk);
                spi_en = 1'b0;
            end

            @(posedge done);
            #1;
            check(sclk && !cs_n && busy && sampled_bits == 16,
                  "DONE must follow the 16th rising edge");
            tick;
            check(cs_n && !busy && !done, "Chip select and busy must clear after DONE");
            check(rx_data == receive_word, "Received word differs from the peripheral frame");
            check(frame_count == previous_frame_count + 1, "Expected exactly one frame");
            $display("  clk_div=%0d  MOSI=%04h  MISO=%04h", divider_value, transmit_word, rx_data);
        end
    endtask

    initial begin
        repeat (5) tick;
        @(negedge sys_clk);
        sys_rst_n = 1'b1;
        check_idle(1);
        check(!mosi && rx_data == 16'h0000, "MOSI and rx_data must reset to zero");

        run_frame(8'd2, 16'hA5C3, 16'h1940, 1'b0, 1'b0);
        check(rx_data[12:5] == 8'hCA, "The PMOD sample in bits [12:5] must be 0xCA");
        check_idle(5);

        run_frame(8'd2, 16'hA5C3, 16'h963B, 1'b1, 1'b0);
        check_idle(10);
        check(frame_count == 2, "A start while busy must not queue another frame");

        run_frame(8'd2, 16'h5A3C, 16'h00F1, 1'b0, 1'b1);
        check_idle(5);

        // Divider zero exercises the shortest chip-select setup and bit spacing.
        run_frame(8'd0, 16'h8001, 16'h4001, 1'b0, 1'b0);
        check_idle(5);

        @(negedge sys_clk);
        spi_en = 1'b0;
        start  = 1'b1;
        @(negedge sys_clk);
        start = 1'b0;
        check_idle(10);
        check(frame_count == 4, "A start while SPI is disabled must not open a frame");
        check(rx_data == 16'h4001, "Idle bus must hold the last receive word");

        $display("PASS tb_spi_master");
        $finish;
    end

    initial begin
        #25000;
        check(1'b0, "Timed out waiting for the integrated SPI master");
    end
endmodule
