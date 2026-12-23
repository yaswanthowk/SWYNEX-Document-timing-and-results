// Delay model of digital_controller. Simulation only, not a design file.
//
// The three cells and their connections are the ones Yosys produced from
// rtl/digital_controller.v in Task 2. The delay is ASSUMED: 1 ns for every
// cell, with no wire delay. It is not taken from any cell library or device.

`timescale 1ns / 1ps

module digital_controller_delay (
    input  wire reset,
    input  wire enable,
    input  wire input_a,
    input  wire input_b,
    output wire out
);

    parameter CELL_NS = 1;                // assumed, illustrative value

    wire n0, n1;
    assign #(CELL_NS) n0  = enable & ~reset;     // cell 1
    assign #(CELL_NS) n1  = ~(n0 & input_a);     // cell 2
    assign #(CELL_NS) out = input_b & ~n1;       // cell 3

endmodule
