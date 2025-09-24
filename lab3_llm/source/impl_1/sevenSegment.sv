//==============================================================================
// Module: sevenSegment
// Description:
//   A combinational module that decodes a 4-bit hexadecimal input into
//   a 7-segment display output.
//
//   This module assumes a common-cathode display (active-low segments).
//   Output:
//     `seg_out`: 7-bit output for segments (a-g). `seg_out[6]` is segment `a`,
//     `seg_out[5]` is `b`, etc.
//
// Inputs:
//   - hex_in:     4-bit hexadecimal value (0-15).
//
// Outputs:
//   - seg_out:    7-bit output for the 7-segments (active-low).
//
// Author: Gemini
// Date: September 24, 2025
//==============================================================================

`default_nettype none

module sevenSegment (
    input  wire [3:0] hex_in,
    output wire [6:0] seg_out // a, b, c, d, e, f, g
);

    //                                       a
    //                                     -----
    //                                   f | g | b
    //                                     -----
    //                                   e |   | c
    //                                     -----
    //                                       d

    // Map: hex value -> segment bits
    // Segments:  a, b, c, d, e, f, g
    // Indices:   6, 5, 4, 3, 2, 1, 0
    // Active low (0 = ON)
    
    // a b c d e f g
    assign seg_out =
        (hex_in == 4'h0) ? 7'b0000001 : // 0
        (hex_in == 4'h1) ? 7'b1001111 : // 1
        (hex_in == 4'h2) ? 7'b0010010 : // 2
        (hex_in == 4'h3) ? 7'b0000110 : // 3
        (hex_in == 4'h4) ? 7'b1001100 : // 4
        (hex_in == 4'h5) ? 7'b0100100 : // 5
        (hex_in == 4'h6) ? 7'b0100000 : // 6
        (hex_in == 4'h7) ? 7'b0001111 : // 7
        (hex_in == 4'h8) ? 7'b0000000 : // 8
        (hex_in == 4'h9) ? 7'b0000100 : // 9
        (hex_in == 4'hA) ? 7'b0001000 : // A
        (hex_in == 4'hB) ? 7'b1100000 : // b
        (hex_in == 4'hC) ? 7'b0110001 : // C
        (hex_in == 4'hD) ? 7'b1000010 : // d
        (hex_in == 4'hE) ? 7'b0110000 : // E
        (hex_in == 4'hF) ? 7'b0111000 : // F
        7'b1111111;                     // Default (all off)

endmodule
`default_nettype wire