`timescale 1ns / 1ps

module calc_accumulator (
    input  wire       clk,          // 50 MHz onboard clock (Nexys 2 pin B8)
    input  wire       btn_step,     // Execute & save command (BTN0)
    input  wire       btn_reset,    // Reset accumulator to 0 (BTN1)
    input  wire [3:0] sw_num,       // 4-bit input number from DIP switches (SW3..SW0)
    input  wire [1:0] sw_cmd,       // 2-bit command (SW5..SW4)
    output reg        led_overflow, // Turns ON if answer > 15 or < 0 (LD0)
    output reg  [6:0] seg,          // 7-segment cathodes (a to g, active-LOW)
    output reg  [3:0] an            // 7-segment anodes (active-LOW)
);

    // =========================================================================
    // 1. ACCUMULATOR REGISTER (Two 2-bit flip-flops = 4 bits total)
    // =========================================================================
    reg [3:0] acc = 4'd0;           // Stores the "last answer" (0 to 15)
    reg [4:0] calc_result;          // 5 bits so we can detect overflow (> 15)

    // =========================================================================
    // 2. BUTTON EDGE DETECTOR (Prevents 1 press from running millions of times)
    // =========================================================================
    reg btn_prev = 1'b0;
    wire step_pulse = btn_step & ~btn_prev;

    // =========================================================================
    // 3. ALU / COMMAND LOGIC (5-bit result catches carry/borrow)
    // =========================================================================
    always @(*) begin
        case (sw_cmd)
            2'b00: calc_result = {1'b0, acc} + {1'b0, sw_num}; // 00: ADD
            2'b01: calc_result = {1'b0, acc} - {1'b0, sw_num}; // 01: SUBTRACT
            2'b10: calc_result = {acc, 1'b0};                  // 10: MULTIPLY BY 2
            2'b11: calc_result = {1'b0, 1'b0, acc[3:1]};       // 11: DIVIDE BY 2
            default: calc_result = {1'b0, acc};
        endcase
    end

    // =========================================================================
    // 4. SEQUENTIAL UPDATE (Save lower 4 bits + Overflow flag)
    // =========================================================================
    always @(posedge clk) begin
        btn_prev <= btn_step;

        if (btn_reset) begin
            acc          <= 4'd0;
            led_overflow <= 1'b0;
        end else if (step_pulse) begin
            acc          <= calc_result[3:0]; // Keep lower 4 bits (0 to 15)
            led_overflow <= calc_result[4];   // 5th bit is 1 if > 15 (or < 0 on sub)
        end
    end

    // =========================================================================
    // 5. SPLIT 4-BIT ANSWER INTO TENS & ONES (for 2-digit decimal display)
    // =========================================================================
    wire [3:0] tens = acc / 4'd10;  // 0 or 1
    wire [3:0] ones = acc % 4'd10;  // 0 to 9

    // =========================================================================
    // 6. 7-SEGMENT MULTIPLEXING (Rapidly switches between the 2 digits)
    // =========================================================================
    reg [15:0] refresh_cnt = 16'd0;
    always @(posedge clk) begin
        refresh_cnt <= refresh_cnt + 16'd1;
    end

    wire digit_sel = refresh_cnt[15];
    reg [3:0] current_digit;

    always @(*) begin
        if (digit_sel == 1'b0) begin
            an = 4'b1110;           // Turn ON rightmost display (AN0, ones)
            current_digit = ones;
        end else begin
            an = 4'b1101;           // Turn ON second display (AN1, tens)
            current_digit = tens;
        end
    end

    // =========================================================================
    // 7. BCD TO 7-SEGMENT DECODER (Active-LOW: 0=ON, 1=OFF)
    //    Order: seg = {g, f, e, d, c, b, a}
    // =========================================================================
    always @(*) begin
        case (current_digit)
            4'd0: seg = 7'b1000000; // 0
            4'd1: seg = 7'b1111001; // 1
            4'd2: seg = 7'b0100100; // 2
            4'd3: seg = 7'b0110000; // 3
            4'd4: seg = 7'b0011001; // 4
            4'd5: seg = 7'b0010010; // 5
            4'd6: seg = 7'b0000010; // 6
            4'd7: seg = 7'b1111000; // 7
            4'd8: seg = 7'b0000000; // 8
            4'd9: seg = 7'b0010000; // 9
            default: seg = 7'b1111111; // All segments OFF
        endcase
    end

endmodule

