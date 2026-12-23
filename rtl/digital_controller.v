// Digital controller (simulated practice project), Task 2
// Implements the logic specified in Task 1.
//
//   reset = 1               RESET     out = 0
//   reset = 0, enable = 0   DISABLED  out = 0
//   reset = 0, enable = 1   ACTIVE    out = input_a AND input_b
//
// Combinational: the supplied data defines no clock.
// Synthesizable Verilog-2001.

`timescale 1ns / 1ps
`default_nettype none

module digital_controller (
    input  wire reset,    // active-high, highest priority
    input  wire enable,   // active-high
    input  wire input_a,
    input  wire input_b,
    output wire out
);

    // One continuous assignment: no latch is possible, and an unknown
    // input gives an unknown output unless another input forces 0.
    assign out = ~reset & enable & input_a & input_b;

endmodule

`default_nettype wire
