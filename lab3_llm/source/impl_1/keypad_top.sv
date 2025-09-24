//==============================================================================
// Module: keypad_top
// Description:
//   Top-level module for a keypad-driven two-digit hexadecimal display system.
//   It integrates the scanner and one-shot modules, implements a two-key
//   shift register, and drives a multiplexed dual 7-segment display.
//
//   Target Device: Lattice iCE40 UP5K
//   Clock Source: Internal 48 MHz oscillator (SB_HFOSC)
//
// Inputs:
//   - rst_n:         Active-low asynchronous reset.
//   - row_in:        4-bit input from the keypad rows (active-low).
//
// Outputs:
//   - seg_out:       7-bit output for the 7-segment display (active-low).
//   - digit_sel:     2-bit output to select which digit is active (active-low).
//   - col_out:       4-bit output to the keypad columns (active-low).
//
// Author: Gemini
// Date: September 24, 2025
//==============================================================================

`default_nettype none

// Include sub-modules for instantiation
`include "keypad_scanner.sv"
`include "keypad_register.sv"
`include "sevenSegment.sv"

module keypad_top (
    input  wire              rst_n,
    input  wire [3:0]        row_in,
    output wire [6:0]        seg_out,
    output wire [1:0]        digit_sel,
    output wire [3:0]        col_out
);

    //--------------------------------------------------------------------------
    // Local Parameters
    //--------------------------------------------------------------------------
    localparam CLK_FREQ_HZ      = 48_000_000;
    localparam SCAN_FREQ_HZ     = 1_000;  // Scan rate for keypad
    localparam MUX_FREQ_HZ      = 2_000;  // Multiplexing rate for display (2 kHz per digit)
    localparam MUX_DIV_CYCLES   = CLK_FREQ_HZ / MUX_FREQ_HZ;
    localparam MUX_CNT_WIDTH    = $clog2(MUX_DIV_CYCLES);

    //--------------------------------------------------------------------------
    // Internal Signals
    //--------------------------------------------------------------------------

    // Clock and reset signals
    wire                     clk;
    wire                     por_rst;

    // Signals from keypad_scanner
    wire                     key_pressed;
    wire [3:0]               key_code;

    // Signals from keypad_register
    wire                     key_strobe;

    // Key history registers
    logic [3:0]              last_key;
    logic [3:0]              current_key;

    // Multiplexing logic
    logic [MUX_CNT_WIDTH-1:0] mux_cnt;
    logic                     mux_tick;
    logic [0:0]               digit_select_reg; // 0 for right digit, 1 for left

    // Signals for seven-segment decoder
    wire [3:0]               display_key_code;
    wire [6:0]               seg_out_comb;

    //--------------------------------------------------------------------------
    // Clock Generation and Reset
    //--------------------------------------------------------------------------
    // Internal 48 MHz high-frequency oscillator
    SB_HFOSC U_SB_HFOSC (.CLKHFEN(1'b1), .CLKHF(clk));

    // Power-on reset for synchronous logic
    // Using a simple shift register to generate a pulse
    logic [7:0] por_shift;
    assign por_rst = !por_shift[7];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            por_shift <= '0;
        end else begin
            por_shift <= {por_shift[6:0], 1'b1};
        end
    end

    //--------------------------------------------------------------------------
    // Instance Declarations
    //--------------------------------------------------------------------------

    // Keypad Scanner Module
    keypad_scanner #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .SCAN_FREQ_HZ(SCAN_FREQ_HZ)
    ) U_KEYPAD_SCANNER (
        .clk(clk),
        .rst_n(!por_rst),
        .row_in(row_in),
        .col_out(col_out),
        .key_pressed(key_pressed),
        .key_code(key_code)
    );

    // Keypad One-Shot Register Module
    // Note: The `key_valid` and `key_code_in` are outputs from the scanner.
    keypad_register #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .DEBOUNCE_TIME_MS(20)
    ) U_KEYPAD_REGISTER (
        .clk(clk),
        .rst_n(!por_rst),
        .key_valid(key_pressed),
        .key_code_in(key_code),
        .key_strobe(key_strobe)
    );

    // Seven-Segment Decoder Module
    sevenSegment U_SEVEN_SEGMENT (
        .hex_in(display_key_code),
        .seg_out(seg_out_comb)
    );

    //--------------------------------------------------------------------------
    // Key History Register
    //--------------------------------------------------------------------------

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            last_key    <= 4'd15;
            current_key <= 4'd15;
        end else if (key_strobe) begin
            // Shift the key codes when a new key is registered
            last_key    <= current_key;
            current_key <= key_code;
        end
    end

    //--------------------------------------------------------------------------
    // Display Multiplexing Logic
    //--------------------------------------------------------------------------

    // Clock divider to control the multiplexing rate
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mux_cnt <= '0;
            mux_tick <= 1'b0;
        end else begin
            if (mux_cnt == MUX_DIV_CYCLES - 1) begin
                mux_cnt  <= '0;
                mux_tick <= 1'b1;
            end else begin
                mux_cnt  <= mux_cnt + 1'b1;
                mux_tick <= 1'b0;
            end
        end
    end

    // Cycle through the two digits on each mux_tick
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            digit_select_reg <= 1'b0;
        end else if (mux_tick) begin
            digit_select_reg <= ~digit_select_reg;
        end
    end

    // Assign the correct key code and digit select based on the mux state
    assign digit_sel = (digit_select_reg) ? 2'b10 : 2'b01; // Active-low digit select
    assign display_key_code = (digit_select_reg) ? last_key : current_key;

    // Final output assignment (multiplexed 7-segment output)
    assign seg_out = seg_out_comb;

endmodule
`default_nettype wire
`default_nettype wire