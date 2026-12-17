module spi_apb_slave_interface
(
    input PCLK,
    input PRESET_n,

    input [2:0] PADDR_i,
    input PWRITE_i,
    input PSEL_i,
    input PENABLE_i,
    input [7:0] PWDATA_i,

    output reg [7:0] PRDATA_o,
    output reg PREADY_o,
    output reg PSLVERR_o,

    input ss_i,
    input [7:0] miso_data_i,
    input receive_data_i,
    input tip_i,

    output reg mstr_o,
    output reg cpol_o,
    output reg cpha_o,
    output reg lsbfe_o,
    output reg spiswai_o,

    output reg [2:0] sppr_o,
    output reg [2:0] spr_o,

    output reg spi_interrupt_request_o,

    output reg send_data_o,
    output reg [7:0] mosi_data_o,

    output reg [1:0] spi_mode_o
);

    //================================================
    // STATE DEFINITIONS
    //================================================

    localparam IDLE   = 2'b00;
    localparam SETUP  = 2'b01;
    localparam ENABLE = 2'b10;

    localparam spi_run  = 2'b00;
    localparam spi_wait = 2'b01;
    localparam spi_stop = 2'b10;

    //================================================
    // INTERNAL REGISTERS
    //================================================

    reg [1:0] state;
    reg [1:0] next_state;

    reg [1:0] spi_state;
    reg [1:0] next_spi_state;

    reg [7:0] SPI_CR_1;
    reg [7:0] SPI_CR_2;
    reg [7:0] SPI_BR;
    reg [7:0] SPI_DR;

    reg spif_flag;

    wire [7:0] SPI_SR;

    //================================================
    // CONTROL SIGNALS
    //================================================

    wire SPIE;
    wire SPE;
    wire SPTIE;
    wire SSOE;
    wire MODFEN;

    wire SPIF;
    wire SPTEF;
    wire MODF;

    wire wr_en;
    wire rd_en;

    wire spi_dr_write;

    //================================================
    // APB FSM - SEQUENTIAL
    //================================================

    always @(posedge PCLK or negedge PRESET_n)
    begin
        if (!PRESET_n)
            state <= IDLE;
        else
            state <= next_state;
    end

    //================================================
    // APB FSM - NEXT STATE
    //================================================

    always @(*)
    begin
        next_state = state;

        case (state)

            IDLE:
            begin
                if (PSEL_i && !PENABLE_i)
                    next_state = SETUP;
                else
                    next_state = IDLE;
            end

            SETUP:
            begin
                if (PSEL_i && PENABLE_i)
                    next_state = ENABLE;
                else if (!PSEL_i)
                    next_state = IDLE;
                else
                    next_state = SETUP;
            end

            ENABLE:
            begin
                if (PSEL_i && !PENABLE_i)
                    next_state = SETUP;
                else
                    next_state = IDLE;
            end

            default:
                next_state = IDLE;

        endcase
    end

    //================================================
    // APB READY AND ERROR
    //================================================

    always @(*)
    begin
        PREADY_o  = 1'b0;
        PSLVERR_o = 1'b0;

        if ((state == ENABLE) && PSEL_i && PENABLE_i)
        begin
            PREADY_o = 1'b1;

            if (!tip_i)
                PSLVERR_o = 1'b1;
        end
    end

    //================================================
    // APB WRITE AND READ ENABLE
    //================================================

    assign wr_en =
        (state == ENABLE) &&
        PSEL_i &&
        PENABLE_i &&
        PWRITE_i &&
        PREADY_o;

    assign rd_en =
        (state == ENABLE) &&
        PSEL_i &&
        PENABLE_i &&
        !PWRITE_i &&
        PREADY_o;

    assign spi_dr_write =
        wr_en && (PADDR_i == 3'b101);

    //================================================
    // SPI CONTROL REGISTERS
    //================================================

    always @(posedge PCLK or negedge PRESET_n)
    begin
        if (!PRESET_n)
        begin
            SPI_CR_1 <= 8'h04;
            SPI_CR_2 <= 8'h00;
            SPI_BR   <= 8'h00;
        end

        else if (wr_en)
        begin
            case (PADDR_i)

                3'b000:
                    SPI_CR_1 <= PWDATA_i;

                3'b001:
                    SPI_CR_2 <=
                        PWDATA_i & 8'b00011011;

                3'b010:
                    SPI_BR <=
                        PWDATA_i & 8'b01110111;

                default:
                begin
                    SPI_CR_1 <= SPI_CR_1;
                    SPI_CR_2 <= SPI_CR_2;
                    SPI_BR   <= SPI_BR;
                end

            endcase
        end
    end

    //================================================
    // SPI DATA REGISTER
    //
    // APB WRITE:
    // PWDATA_i -> SPI_DR
    //
    // SPI RECEIVE:
    // miso_data_i -> SPI_DR
    //================================================

    always @(posedge PCLK or negedge PRESET_n)
    begin
        if (!PRESET_n)
        begin
            SPI_DR <= 8'h00;
        end

        else if (spi_dr_write)
        begin
            SPI_DR <= PWDATA_i;
        end

        else if (receive_data_i)
        begin
            SPI_DR <= miso_data_i;
        end
    end

    //================================================
    // MOSI TRANSMIT REGISTER AND SEND REQUEST
    //
    // send_data_o is asserted for one PCLK cycle
    // following a valid APB write to SPI_DR.
    //
    // mosi_data_o holds the transmitted byte.
    //================================================

    always @(posedge PCLK or negedge PRESET_n)
    begin
        if (!PRESET_n)
        begin
            send_data_o <= 1'b0;
            mosi_data_o <= 8'h00;
        end

        else
        begin
            // Default: one-cycle pulse

            send_data_o <= 1'b0;

            if (spi_dr_write)
            begin
                mosi_data_o <= PWDATA_i;
                send_data_o <= 1'b1;
            end
        end
    end

    //================================================
    // SPI RECEIVE FLAG
    //================================================

    always @(posedge PCLK or negedge PRESET_n)
    begin
        if (!PRESET_n)
        begin
            spif_flag <= 1'b0;
        end

        else if (receive_data_i)
        begin
            spif_flag <= 1'b1;
        end

        else if (rd_en && (PADDR_i == 3'b101))
        begin
            spif_flag <= 1'b0;
        end
    end

    //================================================
    // APB READ DATA MULTIPLEXER
    //================================================

    always @(*)
    begin
        PRDATA_o = 8'h00;

        if (rd_en)
        begin
            case (PADDR_i)

                3'b000:
                    PRDATA_o = SPI_CR_1;

                3'b001:
                    PRDATA_o = SPI_CR_2;

                3'b010:
                    PRDATA_o = SPI_BR;

                3'b011:
                    PRDATA_o = SPI_SR;

                3'b101:
                    PRDATA_o = SPI_DR;

                default:
                    PRDATA_o = 8'h00;

            endcase
        end
    end

    //================================================
    // CONTROL REGISTER FIELD DECODING
    //================================================

    assign SPIE   = SPI_CR_1[7];
    assign SPE    = SPI_CR_1[6];
    assign SPTIE  = SPI_CR_1[5];

    assign SSOE   = SPI_CR_1[1];

    assign MODFEN = SPI_CR_2[4];

    //================================================
    // SPI CONFIGURATION OUTPUTS
    //================================================

    always @(*)
    begin
        mstr_o  = SPI_CR_1[4];
        cpol_o  = SPI_CR_1[3];
        cpha_o  = SPI_CR_1[2];
        lsbfe_o = SPI_CR_1[0];

        spiswai_o = SPI_CR_2[1];

        sppr_o = SPI_BR[6:4];
        spr_o  = SPI_BR[2:0];
    end

    //================================================
    // SPI MODE FSM
    //================================================

    always @(posedge PCLK or negedge PRESET_n)
    begin
        if (!PRESET_n)
            spi_state <= spi_run;
        else
            spi_state <= next_spi_state;
    end

    always @(*)
    begin
        next_spi_state = spi_state;

        case (spi_state)

            spi_run:
            begin
                if (!SPE)
                    next_spi_state = spi_wait;
                else
                    next_spi_state = spi_run;
            end

            spi_wait:
            begin
                if (SPE)
                    next_spi_state = spi_run;
                else if (spiswai_o)
                    next_spi_state = spi_stop;
                else
                    next_spi_state = spi_wait;
            end

            spi_stop:
            begin
                if (SPE)
                    next_spi_state = spi_run;
                else if (!spiswai_o)
                    next_spi_state = spi_wait;
                else
                    next_spi_state = spi_stop;
            end

            default:
                next_spi_state = spi_run;

        endcase
    end

    always @(*)
    begin
        spi_mode_o = spi_state;
    end

    //================================================
    // MODE FAULT DETECTION
    //================================================

    assign MODF =
        (!ss_i) &&
        mstr_o &&
        MODFEN &&
        (!SSOE);

    //================================================
    // STATUS FLAGS
    //================================================

    assign SPIF  = spif_flag;
    assign SPTEF = (SPI_DR == 8'h00);

    assign SPI_SR =
        {SPIF, 1'b0, SPTEF, MODF, 4'b0000};

    //================================================
    // INTERRUPT REQUEST
    //================================================

    always @(*)
    begin
        spi_interrupt_request_o =

            (!SPIE && !SPTIE) ? 1'b0 :

            (SPIE && !SPTIE) ?
                (SPIF || MODF) :

            (!SPIE && SPTIE) ?
                SPTEF :

            (SPIF || SPTEF || MODF);
    end

endmodule
