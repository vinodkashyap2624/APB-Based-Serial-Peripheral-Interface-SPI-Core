module spi_slave_select (

    input           PCLK,
    input           PRESET_n,

    input           mstr_i,
    input           spiswai_i,
    input  [1:0]    spi_mode_i,
    input           send_data_i,
    input  [11:0]   BaudRateDivisor_i,

    output reg      ss_o,
    output          tip_o,
    output reg      receive_data_o

);

    //================================================
    // SPI MODE DEFINITIONS
    //================================================

    localparam SPI_RUN  = 2'b00;
    localparam SPI_WAIT = 2'b01;
    localparam SPI_STOP = 2'b10;

    //================================================
    // INTERNAL REGISTERS AND WIRES
    //================================================

    reg  [15:0] count_s;
    reg         rcv_s;

    wire [15:0] target_s;

    //================================================
    // BAUD RATE BASED TARGET COUNT
    //================================================

    assign target_s = BaudRateDivisor_i * 16'd16;

    //================================================
    // TRANSFER IN PROGRESS
    //================================================

    assign tip_o = ~ss_o;

    //================================================
    // SLAVE SELECT GENERATION
    //================================================

    always @(posedge PCLK or negedge PRESET_n)
    begin

        if (!PRESET_n)
        begin
            count_s <= 16'hFFFF;
            ss_o    <= 1'b1;
            rcv_s   <= 1'b0;
        end

        else if (mstr_i &&
                ((spi_mode_i == SPI_RUN) ||
                 ((spi_mode_i == SPI_WAIT) && !spiswai_i)))
        begin

            // Start a new SPI transfer
            if (send_data_i && (BaudRateDivisor_i != 12'd0))
            begin
                ss_o    <= 1'b0;
                count_s <= 16'd0;
                rcv_s   <= 1'b0;
            end

            // Counter is running
            else if ((count_s != 16'hFFFF) &&
                     (count_s < (target_s - 16'd1)))
            begin
                ss_o    <= 1'b0;
                count_s <= count_s + 1'b1;
                rcv_s   <= 1'b0;
            end

            // Target count reached
            else if ((count_s != 16'hFFFF) &&
                     (count_s == (target_s - 16'd1)))
            begin
                ss_o    <= 1'b0;
                count_s <= 16'hFFFF;
                rcv_s   <= 1'b1;
            end

            // Return to idle
            else
            begin
                ss_o    <= 1'b1;
                count_s <= 16'hFFFF;
                rcv_s   <= 1'b0;
            end

        end

        // Master disabled, STOP mode or wait-to-stop
        else
        begin
            ss_o    <= 1'b1;
            count_s <= 16'hFFFF;
            rcv_s   <= 1'b0;
        end

    end

    //================================================
    // RECEIVE DATA COMPLETION
    //================================================

    always @(posedge PCLK or negedge PRESET_n)
    begin

        if (!PRESET_n)
        begin
            receive_data_o <= 1'b0;
        end

        else
        begin
            receive_data_o <= rcv_s;
        end

    end

endmodule