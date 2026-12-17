module shift_reg (
    input PCLK,
    input PRESET_n,
    input ss_i,
    input send_data_i,
    input lsbfe_i,
    input cpha_i,
    input cpol_i,

    input miso_receive_sclk_i,
    input miso_receive_sclk0_i,
    input mosi_send_sclk_i,
    input mosi_send_sclk0_i,

    input [7:0] data_mosi_i,
    input miso_i,
    input receive_data_i,

    output reg mosi_o,
    output [7:0] data_miso_o
);

    // --------------------------------
    // INTERNAL REGISTERS
    // --------------------------------

    reg [7:0] shift_register;
    reg [7:0] temp_reg;

    reg [2:0] count;
    reg [2:0] count1;
    reg [2:0] count2;
    reg [2:0] count3;

    // Additional completion control
    reg tx_active;
    reg rx_done;

    // Clock event selection
    wire mosi_event;
    wire miso_event;

    assign mosi_event =
        (cpha_i == cpol_i) ?
        mosi_send_sclk_i : mosi_send_sclk0_i;

    assign miso_event =
        (cpha_i == cpol_i) ?
        miso_receive_sclk_i : miso_receive_sclk0_i;

    // Received parallel data
    assign data_miso_o =
        receive_data_i ? temp_reg : 8'b0;


    // --------------------------------
    // MOSI TRANSMISSION
    // --------------------------------

    always @(posedge PCLK or negedge PRESET_n)
    begin
        if (!PRESET_n)
        begin
            shift_register <= 8'b0;
            mosi_o <= 1'b0;

            count <= 3'd0;
            count1 <= 3'd7;

            tx_active <= 1'b0;
        end

        // Load transmit data
        else if (send_data_i)
        begin
            shift_register <= data_mosi_i;

            count <= 3'd0;
            count1 <= 3'd7;

            tx_active <= 1'b1;
        end

        // Transmit only when selected and active
        else if (!ss_i && tx_active && mosi_event)
        begin
            // LSB FIRST
            if (lsbfe_i)
            begin
                mosi_o <= shift_register[count];

                if (count == 3'd7)
                begin
                    count <= 3'd0;
                    tx_active <= 1'b0;
                end
                else
                begin
                    count <= count + 1'b1;
                end
            end

            // MSB FIRST
            else
            begin
                mosi_o <= shift_register[count1];

                if (count1 == 3'd0)
                begin
                    count1 <= 3'd7;
                    tx_active <= 1'b0;
                end
                else
                begin
                    count1 <= count1 - 1'b1;
                end
            end
        end
    end


    // --------------------------------
    // MISO RECEPTION
    // --------------------------------

    always @(posedge PCLK or negedge PRESET_n)
    begin
        if (!PRESET_n)
        begin
            temp_reg <= 8'b0;

            count2 <= 3'd0;
            count3 <= 3'd7;

            rx_done <= 1'b0;
        end

        // Received byte acknowledged
        else if (receive_data_i)
        begin
            count2 <= 3'd0;
            count3 <= 3'd7;

            rx_done <= 1'b0;
        end

        // Wait until slave is selected
        else if (!ss_i && !rx_done && miso_event)
        begin
            // LSB FIRST
            if (lsbfe_i)
            begin
                temp_reg <=
                    {miso_i, temp_reg[7:1]};

                if (count2 == 3'd7)
                begin
                    count2 <= 3'd0;
                    rx_done <= 1'b1;
                end
                else
                begin
                    count2 <= count2 + 1'b1;
                end
            end

            // MSB FIRST
            else
            begin
                temp_reg <=
                    {temp_reg[6:0], miso_i};

                if (count3 == 3'd0)
                begin
                    count3 <= 3'd7;
                    rx_done <= 1'b1;
                end
                else
                begin
                    count3 <= count3 - 1'b1;
                end
            end
        end

        // Slave deselected
        else if (ss_i)
        begin
            count2 <= 3'd0;
            count3 <= 3'd7;

            rx_done <= 1'b0;
        end
    end

endmodule
