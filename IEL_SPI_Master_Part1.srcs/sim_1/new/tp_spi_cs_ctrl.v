`timescale 1ns/1ps

module tb_spi_cs_ctrl;
    reg sys_clk = 1'b0;
    reg sys_rst_n = 1'b0;
    reg assert_cs = 1'b0;
    reg deassert_cs = 1'b0;
    wire cs_n;

    spi_cs_ctrl dut (
        .sys_clk(sys_clk), .sys_rst_n(sys_rst_n), .assert_cs(assert_cs),
        .deassert_cs(deassert_cs), .cs_n(cs_n)
    );

    always #10 sys_clk = ~sys_clk;

    task check;
        input condition;
        input [8*96-1:0] message;
        begin
            if (condition !== 1'b1) begin
                $display("FAIL tb_spi_cs_ctrl @ %0t: %0s", $time, message);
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
        check(cs_n, "Reset must leave chip select high");

        @(negedge sys_clk);
        assert_cs = 1'b1;
        #1;
        check(cs_n, "Chip select must wait for sys_clk before asserting");
        tick;
        check(!cs_n, "assert_cs must pull chip select low");
        @(negedge sys_clk);
        assert_cs = 1'b0;
        repeat (3) begin
            tick;
            check(!cs_n, "Chip select must hold low with no request");
        end

        @(negedge sys_clk);
        deassert_cs = 1'b1;
        #1;
        check(!cs_n, "Chip select must wait for sys_clk before releasing");
        tick;
        check(cs_n, "deassert_cs must release chip select");
        @(negedge sys_clk);
        deassert_cs = 1'b0;
        repeat (3) begin
            tick;
            check(cs_n, "Chip select must hold high with no request");
        end

        @(negedge sys_clk);
        assert_cs = 1'b1;
        tick;
        check(!cs_n, "Chip select must assert again on the next request");
        @(negedge sys_clk);
        deassert_cs = 1'b1;
        tick;
        check(cs_n, "deassert_cs must take priority over assert_cs");

        $display("PASS tb_spi_cs_ctrl");
        $finish;
    end
endmodule
