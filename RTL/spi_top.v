
module spi_top (
    // APB interface
    input         PCLK,
    input         PRESET_n,
    input  [2:0]  PADDR_i,
    input         PWRITE_i,
    input         PSEL_i,
    input         PENABLE_i,
    input  [7:0]  PWDATA_i,
    output [7:0]  PRDATA_o,
    output        PREADY_o,
    output        PSLVERR_o,

    // SPI interface
    input         MISO_i,
    output        MOSI_o,
    output        SCLK_o,
    output        ss_o,

    // Interrupt
    output        spi_interrupt_request_o
);

    //================================================
    // INTERNAL SIGNALS
    //================================================

    wire        mstr;
    wire        cpol;
    wire        cpha;
    wire        lsbfe;
    wire        spiswai;

    wire [2:0]  sppr;
    wire [2:0]  spr;

    wire [1:0]  spi_mode;

    wire        send_data;
    wire [7:0]  mosi_data;

    wire [7:0]  miso_data;
    wire        receive_data;

    wire        tip;

    wire [11:0] baud_divisor;

    wire        miso_receive_sclk;
    wire        miso_receive_sclk0;
    wire        mosi_send_sclk;
    wire        mosi_send_sclk0;

    //================================================
    // APB SLAVE INTERFACE
    //================================================

    spi_apb_slave_interface U_APB (
        .PCLK                    (PCLK),
        .PRESET_n                (PRESET_n),

        .PADDR_i                 (PADDR_i),
        .PWRITE_i                (PWRITE_i),
        .PSEL_i                  (PSEL_i),
        .PENABLE_i               (PENABLE_i),
        .PWDATA_i                (PWDATA_i),

        .PRDATA_o                (PRDATA_o),
        .PREADY_o                (PREADY_o),
        .PSLVERR_o               (PSLVERR_o),

        .ss_i                    (ss_o),
        .miso_data_i             (miso_data),
        .receive_data_i          (receive_data),
        .tip_i                   (tip),

        .mstr_o                  (mstr),
        .cpol_o                  (cpol),
        .cpha_o                  (cpha),
        .lsbfe_o                 (lsbfe),
        .spiswai_o               (spiswai),

        .sppr_o                  (sppr),
        .spr_o                   (spr),

        .spi_interrupt_request_o (spi_interrupt_request_o),
        .send_data_o             (send_data),
        .mosi_data_o             (mosi_data),
        .spi_mode_o              (spi_mode)
    );

    //================================================
    // SPI BAUD GENERATOR
    //================================================

    spi_baud_generator U_BAUD (
        .PCLK                  (PCLK),
        .PRESET_n              (PRESET_n),

        .spi_mode_i            (spi_mode),
        .spiswai_i             (spiswai),

        .sppr_i                (sppr),
        .spr_i                 (spr),

        .cpol_i                (cpol),
        .cpha_i                (cpha),
        .ss_i                  (ss_o),

        .sclk_o                (SCLK_o),

        .miso_receive_sclk_o   (miso_receive_sclk),
        .miso_receive_sclk0_o  (miso_receive_sclk0),

        .mosi_send_sclk_o      (mosi_send_sclk),
        .mosi_send_sclk0_o     (mosi_send_sclk0),

        .BaudRateDivisor_o     (baud_divisor)
    );

    //================================================
    // SPI SHIFT REGISTER
    //================================================

    shift_reg U_SHIFT (
        .PCLK                 (PCLK),
        .PRESET_n             (PRESET_n),

        .ss_i                 (ss_o),

        .send_data_i          (send_data),
        .lsbfe_i              (lsbfe),
        .cpha_i               (cpha),
        .cpol_i               (cpol),

        .miso_receive_sclk_i  (miso_receive_sclk),
        .miso_receive_sclk0_i (miso_receive_sclk0),

        .mosi_send_sclk_i     (mosi_send_sclk),
        .mosi_send_sclk0_i    (mosi_send_sclk0),

        .data_mosi_i          (mosi_data),
        .miso_i               (MISO_i),

        .receive_data_i       (receive_data),

        .mosi_o               (MOSI_o),
        .data_miso_o          (miso_data)
    );

    //================================================
    // SPI SLAVE SELECT / TRANSFER CONTROL
    //================================================

    spi_slave_select U_SS (
        .PCLK               (PCLK),
        .PRESET_n           (PRESET_n),

        .mstr_i             (mstr),
        .spiswai_i          (spiswai),
        .spi_mode_i         (spi_mode),

        .send_data_i        (send_data),
        .BaudRateDivisor_i  (baud_divisor),

        .ss_o               (ss_o),
        .tip_o              (tip),
        .receive_data_o     (receive_data)
    );

endmodule
