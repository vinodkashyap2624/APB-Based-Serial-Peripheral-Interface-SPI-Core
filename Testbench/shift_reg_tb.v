
`timescale 1ns/1ps

module shift_reg_tb;

    // --------------------------------
    // INPUT REGISTERS
    // --------------------------------

    reg PCLK;
    reg PRESET_n;
    reg ss_i;
    reg send_data_i;
    reg lsbfe_i;
    reg cpha_i;
    reg cpol_i;

    reg miso_receive_sclk_i;
    reg miso_receive_sclk0_i;
    reg mosi_send_sclk_i;
    reg mosi_send_sclk0_i;

    reg [7:0] data_mosi_i;
    reg miso_i;
    reg receive_data_i;

    // --------------------------------
    // OUTPUT WIRES
    // --------------------------------

    wire mosi_o;
    wire [7:0] data_miso_o;

    integer errors;
    integer i;

    // --------------------------------
    // DUT INSTANTIATION
    // --------------------------------

    shift_reg DUT (
        .PCLK(PCLK),
        .PRESET_n(PRESET_n),
        .ss_i(ss_i),
        .send_data_i(send_data_i),
        .lsbfe_i(lsbfe_i),
        .cpha_i(cpha_i),
        .cpol_i(cpol_i),

        .miso_receive_sclk_i(miso_receive_sclk_i),
        .miso_receive_sclk0_i(miso_receive_sclk0_i),

        .mosi_send_sclk_i(mosi_send_sclk_i),
        .mosi_send_sclk0_i(mosi_send_sclk0_i),

        .data_mosi_i(data_mosi_i),
        .miso_i(miso_i),
        .receive_data_i(receive_data_i),

        .mosi_o(mosi_o),
        .data_miso_o(data_miso_o)
    );

    // --------------------------------
    // CLOCK GENERATION
    // --------------------------------

    initial
    begin
        PCLK = 1'b0;
        forever #5 PCLK = ~PCLK;
    end


    // --------------------------------
    // RESET TASK
    // --------------------------------

    task reset_dut;
    begin
        @(negedge PCLK);

        PRESET_n = 1'b0;

        send_data_i = 1'b0;
        receive_data_i = 1'b0;

        ss_i = 1'b1;

        mosi_send_sclk_i = 1'b0;
        mosi_send_sclk0_i = 1'b0;

        miso_receive_sclk_i = 1'b0;
        miso_receive_sclk0_i = 1'b0;

        miso_i = 1'b0;

        repeat (2) @(posedge PCLK);

        @(negedge PCLK);
        PRESET_n = 1'b1;

        @(posedge PCLK);
        #1;

        $display("--------------------------------");
        $display("RESET COMPLETED");
        $display("--------------------------------");
    end
    endtask


    // --------------------------------
    // MOSI TRANSMISSION TASK
    // --------------------------------

    task test_mosi;
        input [7:0] tx_data;
        input bit_order;
        input cp;
        input ch;

        integer j;
        integer bit_index;
        reg expected_bit;

    begin

        @(negedge PCLK);

        cpol_i = cp;
        cpha_i = ch;
        lsbfe_i = bit_order;

        ss_i = 1'b0;

        data_mosi_i = tx_data;

        send_data_i = 1'b1;

        @(posedge PCLK);
        #1;

        @(negedge PCLK);
        send_data_i = 1'b0;

        $display("");
        $display("MOSI TEST");
        $display("DATA = %b", tx_data);
        $display("LSBFE = %b CPOL = %b CPHA = %b",
                  bit_order, cp, ch);

        for (j = 0; j < 8; j = j + 1)
        begin

            if (bit_order)
                bit_index = j;
            else
                bit_index = 7-j;

            expected_bit = tx_data[bit_index];

            @(negedge PCLK);

            if (cp == ch)
                mosi_send_sclk_i = 1'b1;
            else
                mosi_send_sclk0_i = 1'b1;

            @(posedge PCLK);
            #1;

            if (mosi_o !== expected_bit)
            begin
                $display("MOSI ERROR: Bit %0d Expected=%b Actual=%b",
                         bit_index, expected_bit, mosi_o);

                errors = errors + 1;
            end
            else
            begin
                $display("MOSI PASS: Bit %0d = %b",
                         bit_index, mosi_o);
            end

            @(negedge PCLK);

            mosi_send_sclk_i = 1'b0;
            mosi_send_sclk0_i = 1'b0;

        end

        ss_i = 1'b1;

    end
    endtask


    // --------------------------------
    // MISO RECEPTION TASK
    // --------------------------------

    task test_miso;
        input [7:0] rx_data;
        input bit_order;
        input cp;
        input ch;

        integer j;
        integer bit_index;
        reg expected_bit;

    begin

        @(negedge PCLK);

        cpol_i = cp;
        cpha_i = ch;
        lsbfe_i = bit_order;

        ss_i = 1'b0;

        receive_data_i = 1'b0;

        $display("");
        $display("MISO TEST");
        $display("EXPECTED DATA = %b", rx_data);
        $display("LSBFE = %b CPOL = %b CPHA = %b",
                  bit_order, cp, ch);

        for (j = 0; j < 8; j = j + 1)
        begin

            if (bit_order)
                bit_index = j;
            else
                bit_index = 7-j;

            expected_bit = rx_data[bit_index];

            @(negedge PCLK);

            miso_i = expected_bit;

            if (cp == ch)
                miso_receive_sclk_i = 1'b1;
            else
                miso_receive_sclk0_i = 1'b1;

            @(posedge PCLK);
            #1;

            $display("MISO SAMPLE: Bit %0d = %b",
                     bit_index, miso_i);

            @(negedge PCLK);

            miso_receive_sclk_i = 1'b0;
            miso_receive_sclk0_i = 1'b0;

        end

        // Make received parallel data visible
        receive_data_i = 1'b1;

        #1;

        if (data_miso_o !== rx_data)
        begin
            $display("MISO ERROR: Expected=%b Actual=%b",
                     rx_data, data_miso_o);

            errors = errors + 1;
        end
        else
        begin
            $display("MISO PASS: Received data = %b",
                     data_miso_o);
        end

        // Acknowledge received byte
        @(posedge PCLK);

        @(negedge PCLK);

        receive_data_i = 1'b0;
        ss_i = 1'b1;

    end
    endtask


    // --------------------------------
    // MAIN TEST SEQUENCE
    // --------------------------------

    initial
    begin

        errors = 0;

        // Initialize inputs

        PRESET_n = 1'b1;

        ss_i = 1'b1;
        send_data_i = 1'b0;

        lsbfe_i = 1'b0;
        cpol_i = 1'b0;
        cpha_i = 1'b0;

        data_mosi_i = 8'b0;
        miso_i = 1'b0;

        receive_data_i = 1'b0;

        mosi_send_sclk_i = 1'b0;
        mosi_send_sclk0_i = 1'b0;

        miso_receive_sclk_i = 1'b0;
        miso_receive_sclk0_i = 1'b0;

        // Reset DUT

        reset_dut;

        // --------------------------------
        // MOSI TESTS
        // --------------------------------

        $display("");
        $display("================================");
        $display("STARTING MOSI TESTS");
        $display("================================");

        // LSB FIRST

        test_mosi(8'b10110010, 1'b1, 1'b0, 1'b0);
        test_mosi(8'b10110010, 1'b1, 1'b0, 1'b1);
        test_mosi(8'b10110010, 1'b1, 1'b1, 1'b0);
        test_mosi(8'b10110010, 1'b1, 1'b1, 1'b1);

        // MSB FIRST

        test_mosi(8'b10110010, 1'b0, 1'b0, 1'b0);
        test_mosi(8'b10110010, 1'b0, 1'b0, 1'b1);
        test_mosi(8'b10110010, 1'b0, 1'b1, 1'b0);
        test_mosi(8'b10110010, 1'b0, 1'b1, 1'b1);


        // --------------------------------
        // MISO TESTS
        // --------------------------------

        $display("");
        $display("================================");
        $display("STARTING MISO TESTS");
        $display("================================");

        // LSB FIRST

        test_miso(8'b11001010, 1'b1, 1'b0, 1'b0);
        test_miso(8'b11001010, 1'b1, 1'b0, 1'b1);
        test_miso(8'b11001010, 1'b1, 1'b1, 1'b0);
        test_miso(8'b11001010, 1'b1, 1'b1, 1'b1);

        // MSB FIRST

        test_miso(8'b11001010, 1'b0, 1'b0, 1'b0);
        test_miso(8'b11001010, 1'b0, 1'b0, 1'b1);
        test_miso(8'b11001010, 1'b0, 1'b1, 1'b0);
        test_miso(8'b11001010, 1'b0, 1'b1, 1'b1);


        // --------------------------------
        // FINAL RESULT
        // --------------------------------

        $display("");
        $display("================================");
        $display("SIMULATION COMPLETED");
        $display("TOTAL ERRORS = %0d", errors);
        $display("================================");

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("SOME TESTS FAILED");

        #20;
        $finish;

    end

endmodule
