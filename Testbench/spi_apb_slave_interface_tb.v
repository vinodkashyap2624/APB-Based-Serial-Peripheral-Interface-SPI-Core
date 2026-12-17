
`timescale 1ns/1ps

module spi_apb_slave_interface_tb;

    //================================================
    // APB SIGNALS
    //================================================

    reg PCLK;
    reg PRESET_n;

    reg [2:0] PADDR_i;
    reg PWRITE_i;
    reg PSEL_i;
    reg PENABLE_i;
    reg [7:0] PWDATA_i;

    wire [7:0] PRDATA_o;
    wire PREADY_o;
    wire PSLVERR_o;

    //================================================
    // SPI SIGNALS
    //================================================

    reg ss_i;
    reg [7:0] miso_data_i;
    reg receive_data_i;
    reg tip_i;

    wire mstr_o;
    wire cpol_o;
    wire cpha_o;
    wire lsbfe_o;
    wire spiswai_o;

    wire [2:0] sppr_o;
    wire [2:0] spr_o;

    wire spi_interrupt_request_o;

    wire send_data_o;
    wire [7:0] mosi_data_o;

    wire [1:0] spi_mode_o;

    //================================================
    // TEST VARIABLES
    //================================================

    reg [7:0] read_data;

    integer pass_count;
    integer fail_count;

    reg send_data_seen;

    //================================================
    // DUT
    //================================================

    spi_apb_slave_interface DUT
    (
        .PCLK(PCLK),
        .PRESET_n(PRESET_n),

        .PADDR_i(PADDR_i),
        .PWRITE_i(PWRITE_i),
        .PSEL_i(PSEL_i),
        .PENABLE_i(PENABLE_i),
        .PWDATA_i(PWDATA_i),

        .PRDATA_o(PRDATA_o),
        .PREADY_o(PREADY_o),
        .PSLVERR_o(PSLVERR_o),

        .ss_i(ss_i),
        .miso_data_i(miso_data_i),
        .receive_data_i(receive_data_i),
        .tip_i(tip_i),

        .mstr_o(mstr_o),
        .cpol_o(cpol_o),
        .cpha_o(cpha_o),
        .lsbfe_o(lsbfe_o),
        .spiswai_o(spiswai_o),

        .sppr_o(sppr_o),
        .spr_o(spr_o),

        .spi_interrupt_request_o(spi_interrupt_request_o),

        .send_data_o(send_data_o),
        .mosi_data_o(mosi_data_o),

        .spi_mode_o(spi_mode_o)
    );

    //================================================
    // CLOCK GENERATION
    //================================================

    initial
    begin
        PCLK = 0;
        forever #5 PCLK = ~PCLK;
    end

    //================================================
    // MONITOR TRANSMIT REQUEST
    //================================================

    always @(posedge PCLK or negedge PRESET_n)
    begin
        if (!PRESET_n)
            send_data_seen <= 1'b0;
        else if (send_data_o)
            send_data_seen <= 1'b1;
    end

    //================================================
    // CHECK TASK
    //================================================

    task check_result;

        input [255:0] test_name;
        input [7:0] actual;
        input [7:0] expected;

        begin
            if (actual === expected)
            begin
                $display("[PASS] %0s | Actual=%h Expected=%h",
                         test_name, actual, expected);
                pass_count = pass_count + 1;
            end
            else
            begin
                $display("[FAIL] %0s | Actual=%h Expected=%h",
                         test_name, actual, expected);
                fail_count = fail_count + 1;
            end
        end

    endtask

    //================================================
    // BIT CHECK TASK
    //================================================

    task check_bit;

        input [255:0] test_name;
        input actual;
        input expected;

        begin
            if (actual === expected)
            begin
                $display("[PASS] %0s | Actual=%b Expected=%b",
                         test_name, actual, expected);
                pass_count = pass_count + 1;
            end
            else
            begin
                $display("[FAIL] %0s | Actual=%b Expected=%b",
                         test_name, actual, expected);
                fail_count = fail_count + 1;
            end
        end

    endtask

    //================================================
    // ORIGINAL APB WRITE TASK
    //================================================

    task apb_write;

        input [2:0] address;
        input [7:0] data;

        begin

            $display("");
            $display("------------------------------------");
            $display("APB WRITE");
            $display("ADDRESS = %b", address);
            $display("DATA    = %h", data);

            // SETUP PHASE

            @(negedge PCLK);

            PSEL_i    = 1'b1;
            PENABLE_i = 1'b0;
            PWRITE_i  = 1'b1;

            PADDR_i  = address;
            PWDATA_i = data;

            @(posedge PCLK);

            // ACCESS PHASE

            @(negedge PCLK);

            PENABLE_i = 1'b1;

            @(posedge PCLK);

            #1;

            if (PREADY_o !== 1'b1)
            begin
                $display("[FAIL] PREADY not asserted");
                fail_count = fail_count + 1;
            end
            else
            begin
                $display("[PASS] PREADY asserted");
                pass_count = pass_count + 1;
            end

            @(posedge PCLK);

            #1;

            if (address == 3'b101)
            begin
                if (DUT.SPI_DR === data)
                begin
                    $display("[PASS] SPI_DR WRITE = %h",
                             DUT.SPI_DR);
                    pass_count = pass_count + 1;
                end
                else
                begin
                    $display("[FAIL] SPI_DR WRITE");
                    $display("Actual   = %h", DUT.SPI_DR);
                    $display("Expected = %h", data);
                    fail_count = fail_count + 1;
                end
            end

            // END TRANSACTION

            @(negedge PCLK);

            PSEL_i    = 1'b0;
            PENABLE_i = 1'b0;
            PWRITE_i  = 1'b0;

            PWDATA_i = 8'h00;

            @(posedge PCLK);

        end

    endtask

    //================================================
    // APB CONFIGURATION REGISTER WRITE TASK
    //================================================

    task apb_write_reg;

        input [2:0] address;
        input [7:0] data;

        begin

            $display("");
            $display("APB REGISTER WRITE");
            $display("ADDRESS = %b DATA = %h", address, data);

            @(negedge PCLK);

            PSEL_i    = 1'b1;
            PENABLE_i = 1'b0;
            PWRITE_i  = 1'b1;

            PADDR_i  = address;
            PWDATA_i = data;

            @(posedge PCLK);

            @(negedge PCLK);

            PENABLE_i = 1'b1;

            @(posedge PCLK);

            #1;

            check_bit("Register write PREADY",
                      PREADY_o, 1'b1);

            @(posedge PCLK);

            #1;

            @(negedge PCLK);

            PSEL_i    = 1'b0;
            PENABLE_i = 1'b0;
            PWRITE_i  = 1'b0;
            PWDATA_i  = 8'h00;

            @(posedge PCLK);

        end

    endtask

    //================================================
    // ORIGINAL SPI RECEPTION TASK
    //================================================

    task spi_receive;

        input [7:0] received_data;

        begin

            $display("");
            $display("------------------------------------");
            $display("SPI RECEPTION");
            $display("RECEIVED DATA = %h", received_data);

            @(negedge PCLK);

            miso_data_i    = received_data;
            receive_data_i = 1'b1;

            @(posedge PCLK);

            #1;

            if (DUT.SPI_DR === received_data)
            begin
                $display("[PASS] SPI reception");
                $display("SPI_DR = %h", DUT.SPI_DR);
                pass_count = pass_count + 1;
            end
            else
            begin
                $display("[FAIL] SPI reception");
                $display("Actual   = %h", DUT.SPI_DR);
                $display("Expected = %h", received_data);
                fail_count = fail_count + 1;
            end

            @(negedge PCLK);

            receive_data_i = 1'b0;
            miso_data_i    = 8'h00;

        end

    endtask

    //================================================
    // ORIGINAL APB READ TASK
    //================================================

    task apb_read;

        input [2:0] address;
        input [7:0] expected_data;

        begin

            $display("");
            $display("------------------------------------");
            $display("APB READ");
            $display("ADDRESS = %b", address);

            // SETUP PHASE

            @(negedge PCLK);

            PSEL_i    = 1'b1;
            PENABLE_i = 1'b0;
            PWRITE_i  = 1'b0;

            PADDR_i = address;

            @(posedge PCLK);

            // ACCESS PHASE

            @(negedge PCLK);

            PENABLE_i = 1'b1;

            @(posedge PCLK);

            @(negedge PCLK);

            #1;

            $display("PREADY = %b", PREADY_o);
            $display("PRDATA = %h", PRDATA_o);
            $display("SPI_DR = %h", DUT.SPI_DR);

            if (PREADY_o !== 1'b1)
            begin
                $display("[FAIL] Read PREADY");
                fail_count = fail_count + 1;
            end

            else if (PRDATA_o === expected_data)
            begin
                read_data = PRDATA_o;

                $display("[PASS] APB READ");
                $display("Actual   = %h", read_data);
                $display("Expected = %h", expected_data);

                pass_count = pass_count + 1;
            end

            else
            begin
                read_data = PRDATA_o;

                $display("[FAIL] APB READ");
                $display("Actual   = %h", read_data);
                $display("Expected = %h", expected_data);

                fail_count = fail_count + 1;
            end

            @(posedge PCLK);

            @(negedge PCLK);

            PSEL_i    = 1'b0;
            PENABLE_i = 1'b0;

            @(posedge PCLK);

        end

    endtask

    //================================================
    // ADDITIONAL APB REGISTER READ TASK
    //================================================

    task apb_read_check;

        input [2:0] address;
        input [7:0] expected_data;

        begin

            $display("");
            $display("APB REGISTER READ");
            $display("ADDRESS = %b", address);

            @(negedge PCLK);

            PSEL_i    = 1'b1;
            PENABLE_i = 1'b0;
            PWRITE_i  = 1'b0;

            PADDR_i = address;

            @(posedge PCLK);

            @(negedge PCLK);

            PENABLE_i = 1'b1;

            @(posedge PCLK);

            @(negedge PCLK);

            #1;

            check_bit("Register read PREADY",
                      PREADY_o, 1'b1);

            check_result("APB register read",
                         PRDATA_o, expected_data);

            @(posedge PCLK);

            @(negedge PCLK);

            PSEL_i    = 1'b0;
            PENABLE_i = 1'b0;

            @(posedge PCLK);

        end

    endtask

    //================================================
    // APB ERROR RESPONSE TASK
    //================================================

    task apb_error_check;

        begin

            $display("");
            $display("APB ERROR RESPONSE TEST");

            tip_i = 1'b0;

            @(negedge PCLK);

            PSEL_i    = 1'b1;
            PENABLE_i = 1'b0;
            PWRITE_i  = 1'b0;
            PADDR_i   = 3'b101;

            @(posedge PCLK);

            @(negedge PCLK);

            PENABLE_i = 1'b1;

            @(posedge PCLK);

            #1;

            check_bit("Error test PREADY",
                      PREADY_o, 1'b1);

            check_bit("PSLVERR asserted",
                      PSLVERR_o, 1'b1);

            @(posedge PCLK);

            @(negedge PCLK);

            PSEL_i    = 1'b0;
            PENABLE_i = 1'b0;

            tip_i = 1'b1;

            @(posedge PCLK);

        end

    endtask

    //================================================
    // MAIN TEST SEQUENCE
    //================================================

    initial
    begin

        // INITIALIZATION

        PRESET_n = 1'b0;

        PADDR_i   = 3'b000;
        PWRITE_i  = 1'b0;
        PSEL_i    = 1'b0;
        PENABLE_i = 1'b0;
        PWDATA_i  = 8'h00;

        ss_i           = 1'b1;
        miso_data_i    = 8'h00;
        receive_data_i = 1'b0;
        tip_i          = 1'b1;

        read_data = 8'h00;

        pass_count = 0;
        fail_count = 0;
        send_data_seen = 0;

        $display("");
        $display("====================================");
        $display(" SPI APB SLAVE INTERFACE TESTBENCH");
        $display("====================================");

        //================================================
        // RESET
        //================================================

        repeat(3)
            @(posedge PCLK);

        #1;

        check_result("SPI_DR RESET",
                     DUT.SPI_DR, 8'h00);

        check_result("SPI_CR_1 RESET",
                     DUT.SPI_CR_1, 8'h04);

        check_result("SPI_CR_2 RESET",
                     DUT.SPI_CR_2, 8'h00);

        check_result("SPI_BR RESET",
                     DUT.SPI_BR, 8'h00);

        @(negedge PCLK);

        PRESET_n = 1'b1;

        repeat(2)
            @(posedge PCLK);

        //================================================
        // TEST 1: WRITE A5 AND READ A5
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 1: DATA A5");
        $display("====================================");

        apb_write(3'b101, 8'hA5);

        apb_read(3'b101, 8'hA5);

        //================================================
        // TEST 2: WRITE 5A AND READ 5A
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 2: DATA 5A");
        $display("====================================");

        apb_write(3'b101, 8'h5A);

        apb_read(3'b101, 8'h5A);

        //================================================
        // TEST 3: WRITE FF AND READ FF
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 3: DATA FF");
        $display("====================================");

        apb_write(3'b101, 8'hFF);

        apb_read(3'b101, 8'hFF);

        //================================================
        // TEST 4: WRITE 00 AND READ 00
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 4: DATA 00");
        $display("====================================");

        apb_write(3'b101, 8'h00);

        apb_read(3'b101, 8'h00);

        //================================================
        // TEST 5: SPI RECEIVE A5
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 5: SPI RECEIVE A5");
        $display("====================================");

        spi_receive(8'hA5);

        apb_read(3'b101, 8'hA5);

        //================================================
        // TEST 6: SPI RECEIVE 5A
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 6: SPI RECEIVE 5A");
        $display("====================================");

        spi_receive(8'h5A);

        apb_read(3'b101, 8'h5A);

        //================================================
        // TEST 7: SPI RECEIVE FF
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 7: SPI RECEIVE FF");
        $display("====================================");

        spi_receive(8'hFF);

        apb_read(3'b101, 8'hFF);

        //================================================
        // TEST 8: SPI_CR_1 WRITE AND READ
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 8: SPI_CR_1");
        $display("====================================");

        apb_write_reg(3'b000, 8'h5D);

        apb_read_check(3'b000, 8'h5D);

        //================================================
        // TEST 9: SPI_CR_1 OUTPUT DECODING
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 9: SPI CONFIGURATION OUTPUTS");
        $display("====================================");

        check_bit("Master mode", mstr_o, 1'b1);
        check_bit("CPOL", cpol_o, 1'b1);
        check_bit("CPHA", cpha_o, 1'b1);
        check_bit("LSBFE", lsbfe_o, 1'b1);

        //================================================
        // TEST 10: SPI_CR_2 WRITE AND READ
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 10: SPI_CR_2");
        $display("====================================");

        apb_write_reg(3'b001, 8'hFF);

        // Only bits 4, 3, 1 and 0 are writable.
        // Expected masked value = 00011011.

        apb_read_check(3'b001, 8'h1B);

        check_bit("SPISWAI output",
                  spiswai_o, 1'b1);

        //================================================
        // TEST 11: SPI_BR WRITE AND READ
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 11: SPI BR");
        $display("====================================");

        apb_write_reg(3'b010, 8'hFF);

        // Expected masked value = 01110111.

        apb_read_check(3'b010, 8'h77);

        check_result("SPPR output",
                     {5'b00000, sppr_o}, 8'h07);

        check_result("SPR output",
                     {5'b00000, spr_o}, 8'h07);

        //================================================
        // TEST 12: MOSI TRANSMISSION
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 12: MOSI TRANSMISSION");
        $display("====================================");

        send_data_seen = 1'b0;

        apb_write(3'b101, 8'hA6);

        #1;

        check_result("MOSI transmitted data",
                     mosi_data_o, 8'hA6);

        check_bit("Send data request generated",
                  send_data_seen, 1'b1);

        //================================================
        // TEST 13: SPI RECEIVE FLAG
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 13: SPI RECEIVE FLAG");
        $display("====================================");

        spi_receive(8'hC3);

        check_bit("SPIF asserted after reception",
                  DUT.spif_flag, 1'b1);

        //================================================
        // TEST 14: SPI STATUS REGISTER
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 14: SPI STATUS REGISTER");
        $display("====================================");

        // SPIF = bit 7
        // SPI_DR is nonzero, therefore SPTEF = 0.
        // MODF = 0.
        // Expected status = 10000000.

        apb_read_check(3'b011, 8'h80);

        // Read SPI_DR and clear SPIF.

        apb_read_check(3'b101, 8'hC3);

        check_bit("SPIF cleared after SPI_DR read",
                  DUT.spif_flag, 1'b0);

        apb_read_check(3'b011, 8'h00);

        //================================================
        // TEST 15: TRANSMIT EMPTY INTERRUPT
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 15: TRANSMIT INTERRUPT");
        $display("====================================");

        // Enable SPE and SPTIE.
        // SPIE = 0, SPTIE = 1.

        apb_write_reg(3'b000, 8'h60);

        // SPI_DR currently contains C3.
        // Therefore SPTEF should be zero.

        check_bit("No TX empty interrupt when DR occupied",
                  spi_interrupt_request_o, 1'b0);

        // Write zero into SPI_DR.
        // This makes SPTEF = 1.

        apb_write(3'b101, 8'h00);

        check_bit("SPTEF asserted when DR is zero",
                  DUT.SPTEF, 1'b1);

        check_bit("TX empty interrupt",
                  spi_interrupt_request_o, 1'b1);

        //================================================
        // TEST 16: MODE FAULT DETECTION
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 16: MODE FAULT DETECTION");
        $display("====================================");

        // SPI_CR_1:
        // SPIE = 1
        // SPE  = 1
        // MSTR = 1
        // SSOE = 0

        apb_write_reg(3'b000, 8'hD0);

        // SPI_CR_2:
        // MODFEN = 1

        apb_write_reg(3'b001, 8'h10);

        ss_i = 1'b1;

        #1;

        check_bit("No mode fault when SS is high",
                  DUT.MODF, 1'b0);

        ss_i = 1'b0;

        #1;

        check_bit("Mode fault asserted",
                  DUT.MODF, 1'b1);

        check_bit("MODF interrupt generated",
                  spi_interrupt_request_o, 1'b1);

        // SPI_SR:
        // SPIF = 0
        // SPTEF = 1 because SPI_DR is zero
        // MODF = 1
        // Expected = 00110000.

        apb_read_check(3'b011, 8'h30);

        // Remove mode fault.

        ss_i = 1'b1;

        #1;

        check_bit("Mode fault cleared",
                  DUT.MODF, 1'b0);

        check_bit("MODF interrupt cleared",
                  spi_interrupt_request_o, 1'b0);

        //================================================
        // TEST 17: INVALID ADDRESS READ
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 17: INVALID ADDRESS");
        $display("====================================");

        apb_read_check(3'b111, 8'h00);

        //================================================
        // TEST 18: APB ERROR RESPONSE
        //================================================

        $display("");
        $display("====================================");
        $display("TEST 18: APB ERROR RESPONSE");
        $display("====================================");

        apb_error_check();

        //================================================
        // FINAL SUMMARY
        //================================================

        $display("");
        $display("====================================");
        $display("       VERIFICATION SUMMARY");
        $display("====================================");

        $display("TOTAL PASSED = %0d", pass_count);
        $display("TOTAL FAILED = %0d", fail_count);

        if (fail_count == 0)
            $display("RESULT = ALL TESTS PASSED");
        else
            $display("RESULT = TESTS FAILED");

        $display("====================================");

        #20;

        $finish;

    end

endmodule
