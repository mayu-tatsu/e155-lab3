//==============================================================================
// Module: keypad_register
// Description:
//   A synthesizable SystemVerilog module to detect a stable key press and
//   generate a single-cycle 'new key' pulse.
//   It handles key debouncing and ignores subsequent key presses until the
//   current key has been fully released.
//
//   This module uses a synchronous Finite State Machine (FSM) to control
//   the key detection process. It operates on a `key_valid` boolean signal
//   and a `key_code_in` from a keypad scanner.
//
// Parameters:
//   - CLK_FREQ_HZ: The frequency of the input clock signal in Hz.
//   - DEBOUNCE_TIME_MS: The desired debounce time in milliseconds.
//
// Inputs:
//   - clk:           System clock signal.
//   - rst_n:         Active-low asynchronous reset.
//   - key_valid:     Boolean signal indicating if any key is currently pressed.
//   - key_code_in:   4-bit key code from the scanner.
//
// Outputs:
//   - key_strobe:    Single-cycle pulse indicating a new key has been pressed.
//
// Author: Gemini
// Date: September 24, 2025
//==============================================================================

`default_nettype none

module keypad_register #(
    parameter CLK_FREQ_HZ      = 48_000_000,
    parameter DEBOUNCE_TIME_MS = 20
) (
    input  wire              clk,
    input  wire              rst_n,
    input  wire              key_valid,
    input  wire [3:0]        key_code_in,
    output logic             key_strobe
);

    //--------------------------------------------------------------------------
    // Local Parameters & Types
    //--------------------------------------------------------------------------

    localparam DEBOUNCE_CYCLES = (CLK_FREQ_HZ / 1000) * DEBOUNCE_TIME_MS;
    localparam CNT_WIDTH       = $clog2(DEBOUNCE_CYCLES);

    // FSM States
    typedef enum logic [2:0] {
        IDLE,             // Waiting for a new key press
        DEBOUNCE_PRESS,   // Debouncing a key press
        PRESSED_STABLE,   // Key press is stable, generate one-shot pulse
        WAIT_RELEASE,     // Key press registered, waiting for release
        DEBOUNCE_RELEASE  // Debouncing key release
    } state_t;

    //--------------------------------------------------------------------------
    // Internal Signals & Registers
    //--------------------------------------------------------------------------

    // State registers for FSM
    state_t current_state, next_state;

    // Debounce counter
    logic [CNT_WIDTH-1:0] debounce_cnt;

    // Registered output
    logic                 key_strobe_reg;

    //--------------------------------------------------------------------------
    // FSM State and counter updates (synchronous, on positive clock edge)
    //--------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            current_state  <= IDLE;
            debounce_cnt   <= '0;
            key_strobe_reg <= 1'b0;
        end else begin
            current_state <= next_state;

            // Update debounce counter
            if (current_state == DEBOUNCE_PRESS || current_state == DEBOUNCE_RELEASE) begin
                if (debounce_cnt < DEBOUNCE_CYCLES) begin
                    debounce_cnt <= debounce_cnt + 1'b1;
                end
            end else begin
                debounce_cnt <= '0; // Reset counter
            end

            // Update registered output based on state transitions
            if (next_state == PRESSED_STABLE) begin
                key_strobe_reg <= 1'b1;
            end else begin
                key_strobe_reg <= 1'b0;
            end
        end
    end

    //--------------------------------------------------------------------------
    // FSM next state logic (combinational)
    //--------------------------------------------------------------------------
    always_comb begin
        next_state = current_state; // Default is to stay in the current state

        case (current_state)
            IDLE: begin
                if (key_valid) begin
                    next_state = DEBOUNCE_PRESS;
                end
            end

            DEBOUNCE_PRESS: begin
                if (debounce_cnt == DEBOUNCE_CYCLES) begin
                    if (key_valid) begin
                        next_state = PRESSED_STABLE;
                    end else begin
                        next_state = IDLE; // Key released before stable
                    end
                end else if (!key_valid) begin
                    // Key released during debounce, go back to IDLE
                    next_state = IDLE;
                end
            end

            PRESSED_STABLE: begin
                next_state = WAIT_RELEASE;
            end

            WAIT_RELEASE: begin
                if (!key_valid) begin
                    next_state = DEBOUNCE_RELEASE;
                end
            end

            DEBOUNCE_RELEASE: begin
                if (debounce_cnt == DEBOUNCE_CYCLES) begin
                    if (!key_valid) begin
                        next_state = IDLE;
                    end else begin
                        // Key pressed again during debounce, wait for release again
                        next_state = WAIT_RELEASE;
                    end
                end else if (key_valid) begin
                    // Key pressed during debounce, go back to waiting for release
                    next_state = WAIT_RELEASE;
                end
            end
        endcase
    end

    //--------------------------------------------------------------------------
    // Output Assignments
    //--------------------------------------------------------------------------
    assign key_strobe = key_strobe_reg;

endmodule
`default_nettype wire