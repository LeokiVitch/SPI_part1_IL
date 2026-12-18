`timescale 1ns/1ps

module tb_spi_shift_reg;
    localparam [15:0] TX_WORD = 16'hA5C3;

    reg sys_clk = 1'b0;
    reg sys_rst_n = 1'b0;
    reg fall_en = 1'b0;
    reg rise_en = 1'b0;
    reg load = 1'b0;
    reg [15:0] tx_data = 16'h0000;
    reg miso = 1'b0;
    reg latch_rx = 1'b0;
    wire mosi;
    wire [15:0] rx_data;
    integer bit_index;

    spi_shift_reg dut (
        .sys_clk(sys_clk), .sys_rst_n(sys_rst_n), .fall_en(fall_en),
        .rise_en(rise_en), .load(load), .tx_data(tx_data), .miso(miso),
        .latch_rx(latch_rx), .mosi(mosi), .rx_data(rx_data)
    );

    always #10 sys_clk = ~sys_clk;

    task check;
        input condition;
        input [8*96-1:0] message;
        begin
            if (condition !== 1'b1) begin
                $display("FAIL tb_spi_shift_reg @ %0t: %0s", $time, message);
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
        check(!mosi && rx_data == 16'h0000, "Reset must clear MOSI and rx_data");

        @(negedge sys_clk);
        tx_data = TX_WORD;
        load = 1'b1;
        tick;
        check(!mosi, "Loading the transmit register must leave MOSI unchanged");

        for (bit_index = 15; bit_index >= 0; bit_index = bit_index - 1) begin
            @(negedge sys_clk);
            load = 1'b0;
            fall_en = 1'b1;
            rise_en = 1'b0;
            miso = (bit_index >= 8);
            tick;
            check(mosi == TX_WORD[bit_index], "MOSI must shift out MSB first");

            @(negedge sys_clk);
            fall_en = 1'b0;
            rise_en = 1'b1;
            tick;
            check(mosi == TX_WORD[bit_index], "MOSI changed at the sampling edge");
            check(rx_data == 16'h0000, "rx_data changed before latch_rx");
        end

        @(negedge sys_clk);
        rise_en = 1'b0;
        latch_rx = 1'b1;
        tick;
        check(rx_data == 16'hFF00, "The latched MISO word must be 0xFF00");

        @(negedge sys_clk);
        latch_rx = 1'b0;
        repeat (3) begin
            tick;
            check(rx_data == 16'hFF00 && mosi == TX_WORD[0],
                  "Receive word and MOSI must hold in the absence of enables");
        end

        // The transmit shift register is now empty, but MOSI still holds 1.
        @(negedge sys_clk);
        load = 1'b1;
        fall_en = 1'b1;
        tick;
        check(mosi == TX_WORD[0], "MOSI must hold when load takes priority");

        $display("PASS tb_spi_shift_reg");
        $finish;
    end
endmodule
