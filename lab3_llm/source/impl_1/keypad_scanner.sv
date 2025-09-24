//==============================================================================
// Module: keypad_scanner
// Description:
//   A synthesizable SystemVerilog module for scanning a 4x4 matrix keypad.
//   It sequentially drives each column low and samples the rows to detect
//   a key press. The module provides a stable key code and a 'key pressed'
//   indicator.
//
//   This module includes a clock divider to set the scan rate and uses
//   synchronous logic to ensure glitch-free outputs.
//
// Keypad Layout (Standard 4x4):
//           COL0  COL1  COL2  COL3
//          +-----+-----+-----+-----+
//   ROW0   | '1' | '2' | '3' | 'A' |  Key Codes: 0, 1, 2, 10
//   ROW1   | '4' | '5' | '6' | 'B' |  Key Codes: 3, 4, 5, 11
//   ROW2   | '7' | '8' | '9' | 'C' |  Key Codes: 6, 7, 8, 12
//   ROW3   | '*' | '0' | '#' | 'D' |  Key Codes: 14, 9, 15, 13
//          +-----+-----+-----+-----+
//
// Parameters:
//   - CLK_FREQ_HZ:      The frequency of the input clock in Hz.
//   - SCAN_FREQ_HZ:     The desired frequency to cycle through the columns.
//
// Inputs:
//   - clk:           System clock signal.
//   - rst_n:         Active-low asynchronous reset.
//   - row_in:        4-bit input from the keypad rows (active-low).
//
// Outputs:
//   - col_out:       4-bit output to the keypad columns (active-low, one-hot).
//   - key_pressed:   Boolean flag indicating if any key is currently pressed.
//   - key_code:      4-bit code for the detected key (0-15).
//
// Author: Gemini
// Date: September 24, 2025
//==============================================================================

`default_nettype none

module keypad_scanner #(
    parameter CLK_FREQ_HZ  = 25_000_000,
    parameter SCAN_FREQ_HZ = 1000
) (
    input  wire              clk,
    input  wire              rst_n,
    input  wire [3:0]        row_in,
    output logic [3:0]       col_out,
    output logic             key_pressed,
    output logic [3:0]       key_code
);

    //--------------------------------------------------------------------------
    // Local Parameters
    //--------------------------------------------------------------------------

    // Clock divider for scan rate
    localparam SCAN_DIV_CYCLES = CLK_FREQ_HZ / SCAN_FREQ_HZ;
    localparam DIV_CNT_WIDTH   = $clog2(SCAN_DIV_CYCLES);

    //--------------------------------------------------------------------------
    // Internal Signals & Registers
    //--------------------------------------------------------------------------

    // Clock divider counter and enable signal
    logic [DIV_CNT_WIDTH-1:0] div_cnt;
    logic                     scan_tick;

    // FSM state for column scanning
    logic [1:0]               scan_col_idx; // 0 to 3

    // Registered signals for stable outputs
    logic                     key_pressed_reg;
    logic [3:0]               key_code_reg;

    // Combinational logic for key code conversion
    logic [3:0]               key_code_comb;

    //--------------------------------------------------------------------------
    // Clock Divider
    //--------------------------------------------------------------------------

    // Synchronous clock divider to generate the scan_tick signal
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            div_cnt   <= '0;
            scan_tick <= 1'b0;
        end else begin
            if (div_cnt == SCAN_DIV_CYCLES - 1) begin
                div_cnt   <= '0;
                scan_tick <= 1'b1;
            end else begin
                div_cnt   <= div_cnt + 1'b1;
                scan_tick <= 1'b0;
            end
        end
    end

    //--------------------------------------------------------------------------
    // Column Scanner FSM
    //--------------------------------------------------------------------------

    // Synchronous logic to cycle through the columns on each scan_tick
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scan_col_idx <= 2'd0;
        end else if (scan_tick) begin
            scan_col_idx <= scan_col_idx + 1'b1; // Cycles from 0 to 3
        end
    end

    // Combinational logic to generate one-hot column output
    always_comb begin
        col_out = 4'b1111; // Default to high impedance (or high), all columns off
        case (scan_col_idx)
            2'd0: col_out = 4'b1110;
            2'd1: col_out = 4'b1101;
            2'd2: col_out = 4'b1011;
            2'd3: col_out = 4'b0111;
        endcase
    end

    //--------------------------------------------------------------------------
    // Key Detection & Code Generation
    //--------------------------------------------------------------------------

    // Combinational logic to check for a key press and determine the code
    always_comb begin
        key_pressed_reg = 1'b0;
        key_code_comb   = 4'd15; // Default code for 'no key'

        // Check for a low signal on any row
        if (~|row_in) begin
            key_pressed_reg = 1'b1;
            // The key code depends on the current column and the row
            case ({scan_col_idx, ~row_in}) // Concatenate to form a unique key identifier
                6'b00_0001: key_code_comb = 4'd0;  // 1
                6'b00_0010: key_code_comb = 4'd3;  // 4
                6'b00_0100: key_code_comb = 4'd6;  // 7
                6'b00_1000: key_code_comb = 4'd14; // *

                6'b01_0001: key_code_comb = 4'd1;  // 2
                6'b01_0010: key_code_comb = 4'd4;  // 5
                6'b01_0100: key_code_comb = 4'd7;  // 8
                6'b01_1000: key_code_comb = 4'd9;  // 0

                6'b10_0001: key_code_comb = 4'd2;  // 3
                6'b10_0010: key_code_comb = 4'd5;  // 6
                6'b10_0100: key_code_comb = 4'd8;  // 9
                6'b10_1000: key_code_comb = 4'd15; // #

                6'b11_0001: key_code_comb = 4'd10; // A
                6'b11_0010: key_code_comb = 4'd11; // B
                6'b11_0100: key_code_comb = 4'd12; // C
                6'b11_1000: key_code_comb = 4'd13; // D
                default:   key_code_comb = 4'd15; // Should not happen with single key
            endcase
        end else begin
            key_pressed_reg = 1'b0;
            key_code_comb   = 4'd15;
        end
    end

    // Synchronous registers for stable, glitch-free outputs
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_pressed_reg <= 1'b0;
            key_code_reg    <= 4'd15;
        end else if (scan_tick) begin
            // Sample and register the values on the scan tick
            key_pressed_reg <= key_pressed_reg;
            key_code_reg    <= key_code_comb;
        end
    end

    //--------------------------------------------------------------------------
    // Output Assignments
    //--------------------------------------------------------------------------
    assign key_pressed = key_pressed_reg;
    assign key_code    = key_code_reg;

endmodule
`default_nettype wire