`timescale 1ns/1ps

module spi_baud_generator_tb;

    reg PCLK;
    reg PRESET_n;

    reg [1:0] spi_mode_i;
    reg spiswai_i;

    reg [2:0] sppr_i;
    reg [2:0] spr_i;

    reg cpol_i;
    reg cpha_i;
    reg ss_i;

    wire sclk_o;

    wire miso_receive_sclk_o;
    wire miso_receive_sclk0_o;
    wire mosi_send_sclk_o;
    wire mosi_send_sclk0_o;

    wire [11:0] BaudRateDivisor_o;

    integer errors;

    integer miso_count;
    integer miso0_count;
    integer mosi_count;
    integer mosi0_count;
    integer timeout_count;

    // DUT instantiation

    spi_baud_generator DUT (
        .PCLK(PCLK),
        .PRESET_n(PRESET_n),

        .spi_mode_i(spi_mode_i),
        .spiswai_i(spiswai_i),

        .sppr_i(sppr_i),
        .spr_i(spr_i),

        .cpol_i(cpol_i),
        .cpha_i(cpha_i),
        .ss_i(ss_i),

        .sclk_o(sclk_o),

        .miso_receive_sclk_o(miso_receive_sclk_o),
        .miso_receive_sclk0_o(miso_receive_sclk0_o),

        .mosi_send_sclk_o(mosi_send_sclk_o),
        .mosi_send_sclk0_o(mosi_send_sclk0_o),

        .BaudRateDivisor_o(BaudRateDivisor_o)
    );

    // Clock generation

    initial begin
        PCLK = 1'b0;
        forever #5 PCLK = ~PCLK;  //100MHz
    end

    // Reset task

    task reset_dut;
    begin
        PRESET_n = 1'b0;
        #20;
        PRESET_n = 1'b1;
        repeat (2) @(posedge PCLK);
        #1;
    end
    endtask

    // Divisor checking task

    task check_divisor;
        input [2:0] test_sppr;
        input [2:0] test_spr;
        input [11:0] expected_divisor;

    begin

        sppr_i = test_sppr;
        spr_i = test_spr;

        #1;

        if (BaudRateDivisor_o !== expected_divisor) begin

            $display("FAIL: SPPR=%d SPR=%d Expected=%d Actual=%d",
                     test_sppr, test_spr,
                     expected_divisor, BaudRateDivisor_o);

            errors = errors + 1;

        end

        else begin

            $display("PASS: SPPR=%d SPR=%d Divisor=%d",
                     test_sppr, test_spr, BaudRateDivisor_o);

        end

    end
    endtask

    // SPI mode checking task

    task check_spi_mode;
        input test_cpol;
        input test_cpha;

    begin

        $display("--------------------------------");
        $display("Testing CPOL=%b CPHA=%b",
                 test_cpol, test_cpha);

       
        ss_i = 1'b1;

        @(negedge PCLK);

        cpol_i = test_cpol;
        cpha_i = test_cpha;

        reset_dut;

        // Start transfer
        spi_mode_i = 2'b00;
        ss_i = 1'b0;

        miso_count = 0;
        miso0_count = 0;
        mosi_count = 0;
        mosi0_count = 0;

        timeout_count = 0;

       
        while (((miso_count + miso0_count) < 3) &&
               (timeout_count < 200)) begin

            @(posedge PCLK);
            #1;

            if (miso_receive_sclk_o)
                miso_count = miso_count + 1;

            if (miso_receive_sclk0_o)
                miso0_count = miso0_count + 1;

            if (mosi_send_sclk_o)
                mosi_count = mosi_count + 1;

            if (mosi_send_sclk0_o)
                mosi0_count = mosi0_count + 1;

            timeout_count = timeout_count + 1;

        end

        // Check mode 1 and 2 flags
        if (test_cpol ^ test_cpha) begin

            if ((miso_count != 0) ||
                (mosi_count != 0) ||
                (miso0_count == 0) ||
                (mosi0_count == 0)) begin

                $display("FAIL: Incorrect flags for Modes 1/2");
                errors = errors + 1;

            end

            else begin
                $display("PASS: Correct flags for Modes 1/2");
            end

        end

        // Check mode 0 and 3 flags
        else begin

            if ((miso0_count != 0) ||
                (mosi0_count != 0) ||
                (miso_count == 0) ||
                (mosi_count == 0)) begin

                $display("FAIL: Incorrect flags for Modes 0/3");
                errors = errors + 1;

            end

            else begin
                $display("PASS: Correct flags for Modes 0/3");
            end

        end

        // Stop transfer
        @(negedge PCLK);
        ss_i = 1'b1;

        @(posedge PCLK);
        #1;

        if (sclk_o !== cpol_i) begin
            $display("FAIL: Incorrect SCLK idle polarity");
            errors = errors + 1;
        end

        else begin
            $display("PASS: Correct SCLK idle polarity");
        end

    end
    endtask

    // Main test

    initial begin

        errors = 0;

        PRESET_n = 1'b0;

        spi_mode_i = 2'b00;
        spiswai_i = 1'b0;

        sppr_i = 3'd0;
        spr_i = 3'd0;

        cpol_i = 1'b0;
        cpha_i = 1'b0;

        ss_i = 1'b1;

        reset_dut;

        $display("");
        $display("========== DIVISOR TESTS ==========");

        check_divisor(3'd0, 3'd0, 12'd2);
        check_divisor(3'd1, 3'd0, 12'd4);
        check_divisor(3'd0, 3'd1, 12'd4);
        check_divisor(3'd1, 3'd2, 12'd16);
        check_divisor(3'd3, 3'd2, 12'd32);
        check_divisor(3'd7, 3'd7, 12'd2048);

        // Use divisor 32 for mode tests
        sppr_i = 3'd3;
        spr_i = 3'd2;

        $display("");
        $display("========== SPI MODE TESTS ==========");

        check_spi_mode(1'b0, 1'b0); // Mode 0
        check_spi_mode(1'b0, 1'b1); // Mode 1
        check_spi_mode(1'b1, 1'b0); // Mode 2
        check_spi_mode(1'b1, 1'b1); // Mode 3

        // Stop mode test
        $display("");
        $display("========== STOP MODE TEST ==========");

        spi_mode_i = 2'b10;
        ss_i = 1'b0;

        repeat (10) @(posedge PCLK);
        #1;

        if (sclk_o !== cpol_i) begin
            $display("FAIL: SCLK changed in STOP mode");
            errors = errors + 1;
        end

        else begin
            $display("PASS: SCLK remains idle in STOP mode");
        end

      

        $display("");
        $display("================================");
        $display("TOTAL ERRORS = %0d", errors);

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("TEST FAILED");

        $display("================================");

        #20;
        $finish;

    end

endmodule