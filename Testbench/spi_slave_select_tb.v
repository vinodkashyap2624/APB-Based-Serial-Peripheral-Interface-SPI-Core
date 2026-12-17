`timescale 1ns/1ps

module spi_slave_select_tb;

    //================================================
    // TESTBENCH SIGNALS
    //================================================

    reg         PCLK;
    reg         PRESET_n;

    reg         mstr_i;
    reg         spiswai_i;
    reg  [1:0]  spi_mode_i;
    reg         send_data_i;
    reg  [11:0] BaudRateDivisor_i;

    wire        ss_o;
    wire        tip_o;
    wire        receive_data_o;

    integer test_count;

    //================================================
    // DUT INSTANTIATION
    //================================================

    spi_slave_select DUT (

        .PCLK              (PCLK),
        .PRESET_n          (PRESET_n),

        .mstr_i            (mstr_i),
        .spiswai_i         (spiswai_i),
        .spi_mode_i        (spi_mode_i),
        .send_data_i       (send_data_i),
        .BaudRateDivisor_i (BaudRateDivisor_i),

        .ss_o              (ss_o),
        .tip_o             (tip_o),
        .receive_data_o    (receive_data_o)

    );

    //================================================
    // CLOCK GENERATION
    //================================================

    initial
    begin
        PCLK = 1'b0;
        forever #5 PCLK = ~PCLK;
    end

    //================================================
    // CHECK TASK
    //================================================

    task check_result;
        input condition;
        input [8*100:1] message;

        begin

            test_count = test_count + 1;

            if (condition)
            begin
                $display("PASS : %0s", message);
            end

            else
            begin
                $display("FAIL : %0s", message);
                $display("Simulation FAILED");
                $finish;
            end

        end
    endtask

    //================================================
    // CLOCK WAIT TASK
    //================================================

    task wait_clock;
        begin
            @(posedge PCLK);
            #1;
        end
    endtask

    //================================================
    // MAIN TEST SEQUENCE
    //================================================

    initial
    begin

        test_count = 0;

        // Initialize inputs
        PRESET_n          = 1'b0;

        mstr_i            = 1'b1;
        spiswai_i         = 1'b0;
        spi_mode_i        = 2'b00;
        send_data_i       = 1'b0;
        BaudRateDivisor_i = 12'd2;

        //================================================
        // TEST 1: ASYNCHRONOUS RESET
        //================================================

        #2;

        check_result(
            (ss_o == 1'b1) &&
            (tip_o == 1'b0) &&
            (receive_data_o == 1'b0),
            "Asynchronous reset"
        );

        PRESET_n = 1'b1;

        wait_clock;

        check_result(
            (ss_o == 1'b1) &&
            (tip_o == 1'b0),
            "Idle after reset"
        );

        //================================================
        // TEST 2: RUN MODE - START TRANSMISSION
        //================================================

        send_data_i = 1'b1;

        wait_clock;

        send_data_i = 1'b0;

        check_result(
            (ss_o == 1'b0) &&
            (tip_o == 1'b1),
            "RUN mode transfer started"
        );

        check_result(
            DUT.count_s == 16'd0,
            "Counter initialized to zero"
        );

        //================================================
        // TEST 3: COUNTER OPERATION
        //================================================

        wait_clock;

        check_result(
            DUT.count_s == 16'd1,
            "Counter incremented to one"
        );

        // BaudRateDivisor = 2
        // Target = 2 * 16 = 32
        // Terminal count = 31

        repeat (30)
            wait_clock;

        check_result(
            DUT.count_s == 16'd31,
            "Counter reached terminal count"
        );

        check_result(
            ss_o == 1'b0,
            "SS remains LOW at terminal count"
        );

        //================================================
        // TEST 4: TRANSFER COMPLETION
        //================================================

        wait_clock;

        check_result(
            DUT.rcv_s == 1'b1,
            "Internal receive completion asserted"
        );

        check_result(
            receive_data_o == 1'b0,
            "Receive output has one-cycle delay"
        );

        //================================================
        // TEST 5: SLAVE DESELECTION
        //================================================

        wait_clock;

        check_result(
            (ss_o == 1'b1) &&
            (tip_o == 1'b0),
            "SS deasserted after transfer"
        );

        check_result(
            receive_data_o == 1'b1,
            "Receive completion output asserted"
        );

        wait_clock;

        check_result(
            receive_data_o == 1'b0,
            "Receive completion pulse cleared"
        );

        //================================================
        // TEST 6: WAIT MODE - SPI ENABLED
        //================================================

        spi_mode_i = 2'b01;
        spiswai_i  = 1'b0;

        send_data_i = 1'b1;

        wait_clock;

        send_data_i = 1'b0;

        check_result(
            ss_o == 1'b0,
            "WAIT mode with spiswai low starts transfer"
        );

        //================================================
        // TEST 7: WAIT MODE - WAIT TO STOP
        //================================================

        spiswai_i = 1'b1;

        wait_clock;

        check_result(
            (ss_o == 1'b1) &&
            (tip_o == 1'b0),
            "WAIT mode with spiswai high stops transfer"
        );

        check_result(
            DUT.count_s == 16'hFFFF,
            "Counter reset in wait-to-stop"
        );

        //================================================
        // TEST 8: STOP MODE
        //================================================

        spi_mode_i = 2'b10;
        spiswai_i  = 1'b0;
        send_data_i = 1'b1;

        wait_clock;

        check_result(
            (ss_o == 1'b1) &&
            (tip_o == 1'b0),
            "STOP mode prevents transfer"
        );

        //================================================
        // TEST 9: MASTER DISABLED
        //================================================

        spi_mode_i = 2'b00;
        mstr_i     = 1'b0;

        wait_clock;

        check_result(
            (ss_o == 1'b1) &&
            (tip_o == 1'b0),
            "Master disabled"
        );

        //================================================
        // TEST 10: ZERO BAUD RATE DIVISOR
        //================================================

        mstr_i = 1'b1;

        BaudRateDivisor_i = 12'd0;

        send_data_i = 1'b1;

        wait_clock;

        send_data_i = 1'b0;

        check_result(
            (ss_o == 1'b1) &&
            (tip_o == 1'b0),
            "Zero baud divisor prevents transfer"
        );

        //================================================
        // FINAL RESULT
        //================================================

        $display("------------------------------------");
        $display("ALL TESTS PASSED");
        $display("Total tests passed = %0d", test_count);
        $display("------------------------------------");

        #20;
        $finish;

    end

endmodule