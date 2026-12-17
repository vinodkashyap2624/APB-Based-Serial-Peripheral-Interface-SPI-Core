
`timescale 1ns/1ps

module spi_top_tb;

    //================================================
    // APB SIGNALS
    //================================================

    reg         PCLK;
    reg         PRESET_n;

    reg  [2:0]  PADDR_i;
    reg         PWRITE_i;
    reg         PSEL_i;
    reg         PENABLE_i;
    reg  [7:0]  PWDATA_i;

    wire [7:0]  PRDATA_o;
    wire        PREADY_o;
    wire        PSLVERR_o;

    //================================================
    // SPI SIGNALS
    //================================================

    reg         MISO_i;

    wire        MOSI_o;
    wire        SCLK_o;
    wire        ss_o;

    wire        spi_interrupt_request_o;

    //================================================
    // TESTBENCH VARIABLES
    //================================================

    integer sclk_edges;
    integer i;

    reg [7:0] received_pattern;

    //================================================
    // DUT
    //================================================

    spi_top DUT (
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

        .MISO_i                  (MISO_i),
        .MOSI_o                  (MOSI_o),
        .SCLK_o                  (SCLK_o),
        .ss_o                    (ss_o),

        .spi_interrupt_request_o (spi_interrupt_request_o)
    );

    //================================================
    // CLOCK GENERATION
    //================================================

    initial begin
        PCLK = 1'b0;
        forever #5 PCLK = ~PCLK;
    end

    //================================================
    // COUNT SPI CLOCK EDGES
    //================================================

    initial begin
        sclk_edges = 0;

        forever begin
            @(posedge SCLK_o);
            if (PRESET_n)
                sclk_edges = sclk_edges + 1;
        end
    end

    //================================================
    // APB WRITE TASK
    //================================================

    
task apb_write;
    input [2:0] address;
    input [7:0] data;

    begin
        // APB SETUP PHASE
        @(negedge PCLK);

        PSEL_i    = 1'b1;
        PENABLE_i = 1'b0;
        PWRITE_i  = 1'b1;
        PADDR_i   = address;
        PWDATA_i  = data;

        // APB ACCESS PHASE
        @(negedge PCLK);

        PENABLE_i = 1'b1;

        // Wait until slave is ready
        wait (PREADY_o == 1'b1);

        
        @(posedge PCLK);

        #1;

        // End APB transaction
        @(negedge PCLK);

        PSEL_i    = 1'b0;
        PENABLE_i = 1'b0;
        PWRITE_i  = 1'b0;
        PADDR_i   = 3'b000;
        PWDATA_i  = 8'h00;

    end
endtask


    
task apb_read;
    input [2:0] address;
    output [7:0] data;

    begin
        // APB SETUP PHASE
        @(negedge PCLK);

        PSEL_i    = 1'b1;
        PENABLE_i = 1'b0;
        PWRITE_i  = 1'b0;
        PADDR_i   = address;

        // APB ACCESS PHASE
        @(negedge PCLK);

        PENABLE_i = 1'b1;

        wait (PREADY_o == 1'b1);

        // Sample read data before ending access
        @(posedge PCLK);
        #1;
        data = PRDATA_o;

        @(negedge PCLK);

        PSEL_i    = 1'b0;
        PENABLE_i = 1'b0;
        PADDR_i   = 3'b000;

    end
endtask


    //================================================
    // DRIVE MISO DATA
    //
    // CPOL = 0, CPHA = 1:
    // Update MISO on rising SCLK edges so it is
    // stable before the opposite sampling edge.
    //================================================

    always @(posedge SCLK_o) begin
        if (!ss_o) begin
            MISO_i <= received_pattern[7];
            received_pattern <= {received_pattern[6:0], 1'b0};
        end
    end

    //================================================
    // MAIN TEST
    //================================================

    reg [7:0] read_data;

    initial begin

        // Initial values
        PRESET_n       = 1'b0;

        PADDR_i        = 3'b000;
        PWRITE_i       = 1'b0;
        PSEL_i         = 1'b0;
        PENABLE_i      = 1'b0;
        PWDATA_i       = 8'h00;

        MISO_i         = 1'b0;
        received_pattern = 8'h3C;

        read_data      = 8'h00;

        // Reset
        repeat (5) @(negedge PCLK);
        PRESET_n = 1'b1;

        repeat (3) @(negedge PCLK);

        $display("-------------------------------------");
        $display(" SPI TOP-LEVEL TEST STARTED");
        $display("-------------------------------------");

        //================================================
        // TEST 1: CONFIGURE BAUD RATE REGISTER
        // Address 2 = BR
        //================================================

        $display("TEST 1: Writing baud-rate register");

        apb_write(3'b010, 8'h00);

        //================================================
        // TEST 2: ENABLE SPI MASTER
        //
        // CR1:
        // SPIE  = 0
        // SPE   = 1
        // SPTIE = 0
        // MSTR  = 1
        // CPOL  = 0
        // CPHA  = 1
        // SSOE  = 0
        // LSBF  = 0
        //
        // CR1 = 8'h54
        // Address 0 = CR1
        //================================================

        $display("TEST 2: Enabling SPI master");

        apb_write(3'b000, 8'h54);

        repeat (3) @(negedge PCLK);

//================================================
// TEST 3: TRANSMIT DATA
//================================================

$display("TEST 3: Writing transmit data 8'hA5");

sclk_edges = 0;

$display("Before APB write");
$display("PREADY = %b", PREADY_o);

apb_write(3'b101, 8'hA5);

$display("After APB write");
$display("PREADY = %b", PREADY_o);
$display("send_data = %b", DUT.send_data);
$display("spi_mode = %b", DUT.spi_mode);
$display("baud_divisor = %d", DUT.baud_divisor);
$display("mstr = %b", DUT.mstr);

$display("Waiting for SS assertion");

wait (ss_o == 1'b0);

$display("SS asserted successfully");

wait (ss_o == 1'b1);

$display("SPI transfer completed");

        //================================================
        // TEST 4: READ RECEIVED DATA REGISTER
        // Address 5 = DR
        //================================================

        $display("TEST 4: Reading received data");

        apb_read(3'b101, read_data);

        $display("Received DR value = %h", read_data);

        //================================================
        // TEST 5: CHECK SPI INTERRUPT OUTPUT
        //================================================

        $display("TEST 5: Checking interrupt output");
        $display("SPI interrupt request = %b",
                 spi_interrupt_request_o);

        //================================================
        // END
        //================================================

        repeat (5) @(negedge PCLK);

        $display("-------------------------------------");
        $display(" SPI TOP-LEVEL TEST COMPLETED");
        $display("-------------------------------------");

        $finish;
    end

    //================================================
    // TIMEOUT
    //================================================

    initial begin
        #200000;
        $display("ERROR: Testbench timeout");
        $finish;
    end

endmodule
