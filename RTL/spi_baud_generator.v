module spi_baud_generator (
    input PCLK,
    input PRESET_n,

    input [1:0] spi_mode_i,
    input spiswai_i,

    input [2:0] sppr_i,
    input [2:0] spr_i,

    input cpol_i,
    input cpha_i,
    input ss_i,

    output reg sclk_o,

    output reg miso_receive_sclk_o,
    output reg miso_receive_sclk0_o,
    output reg mosi_send_sclk_o,
    output reg mosi_send_sclk0_o,

    output [11:0] BaudRateDivisor_o
);

    parameter [1:0] RUN_MODE  = 2'b00;
    parameter [1:0] WAIT_MODE = 2'b01;
    parameter [1:0] STOP_MODE = 2'b10;

    reg [11:0] count_s;

    wire [11:0] half_divisor;
    wire [11:0] miso_terminal_count;
    wire [11:0] mosi_terminal_count;

    wire spi_active;

    // Baud rate divisor
    // D = (SPPR + 1) * 2^(SPR + 1)

    assign BaudRateDivisor_o =
        ({9'b0, sppr_i} + 12'd1) *
        (12'd1 << ({9'b0, spr_i} + 12'd1));

    // Half-period count

    assign half_divisor = BaudRateDivisor_o >> 1;

    assign miso_terminal_count = half_divisor - 12'd1;

    assign mosi_terminal_count =
        (half_divisor > 12'd1) ?
        (half_divisor - 12'd2) : 12'd0;

    // SPI active condition

    assign spi_active =
        (!ss_i) &&
        ((spi_mode_i == RUN_MODE) ||
         ((spi_mode_i == WAIT_MODE) && !spiswai_i));

    // SCLK and flag generation

    always @(posedge PCLK or negedge PRESET_n) begin

        if (!PRESET_n) begin

            count_s <= 12'd0;
            sclk_o <= 1'b0;

            miso_receive_sclk_o  <= 1'b0;
            miso_receive_sclk0_o <= 1'b0;
            mosi_send_sclk_o     <= 1'b0;
            mosi_send_sclk0_o    <= 1'b0;

        end

        else begin

            // Clear flags by default
            miso_receive_sclk_o  <= 1'b0;
            miso_receive_sclk0_o <= 1'b0;
            mosi_send_sclk_o     <= 1'b0;
            mosi_send_sclk0_o    <= 1'b0;

            if (spi_active) begin

                // Modes 1 and 2
                if (cpol_i ^ cpha_i) begin

                    if (sclk_o == 1'b1) begin

                        if (count_s == mosi_terminal_count)
                            mosi_send_sclk0_o <= 1'b1;

                        if (count_s == miso_terminal_count)
                            miso_receive_sclk0_o <= 1'b1;

                    end

                end

                // Modes 0 and 3
                else begin

                    if (sclk_o == 1'b0) begin

                        if (count_s == mosi_terminal_count)
                            mosi_send_sclk_o <= 1'b1;

                        if (count_s == miso_terminal_count)
                            miso_receive_sclk_o <= 1'b1;

                    end

                end

                // Generate SCLK
                if (count_s == miso_terminal_count) begin

                    count_s <= 12'd0;
                    sclk_o <= ~sclk_o;

                end

                else begin

                    count_s <= count_s + 12'd1;

                end

            end

            else begin

                count_s <= 12'd0;
                sclk_o <= cpol_i;

            end

        end

    end

endmodule