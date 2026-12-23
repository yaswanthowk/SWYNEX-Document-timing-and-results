// Timing study for SWYNEX Task 4. Run from the repository folder.
//
// Compares the zero-delay design with the assumed 1 ns-per-cell delay model.
//   [PATHS]     delay from each input to the output, rising and falling
//   [SETTLING]  240 input changes: slowest settling time and glitches
//   [SAMPLING]  what happens if the output is read too early
// Expected values come from the zero-delay design, which the functional
// testbench has already checked against practice-data.csv.
//
// These numbers describe the assumed model only. They are not signoff timing.

`timescale 1ns / 1ps

module tb_timing;

    localparam CELL_NS  = 1;              // assumed delay of each cell
    localparam SAMPLE   = 5;              // when the functional testbench reads out

    reg  reset, enable, input_a, input_b;
    wire out_rtl, out_delay;
    reg  mark_delay, mark_glitch;         // mark the windows used in the figures

    digital_controller rtl (
        .reset(reset), .enable(enable),
        .input_a(input_a), .input_b(input_b), .out(out_rtl)
    );
    digital_controller_delay #(.CELL_NS(CELL_NS)) model (
        .reset(reset), .enable(enable),
        .input_a(input_a), .input_b(input_b), .out(out_delay)
    );

    // Record every change of the delayed output
    real    t_start, t_last;
    integer changes;
    always @(out_delay) begin
        t_last  = $realtime;
        changes = changes + 1;
    end

    integer log, csv, from, to, k, needed;
    integer total, glitches, shown, early [0:5];
    real    settle, slowest;
    reg     before, ok, all_ok, paths_ok, settle_ok, sampling_ok;
    reg [8*160-1:0] line;

    task say(input [8*160-1:0] text);
        begin
            $display("%0s", text);
            $fdisplay(log, "%0s", text);
        end
    endtask

    function [8*4-1:0] verdict(input pass);
        verdict = pass ? "PASS" : "FAIL";
    endfunction

    // Change one input while the others let it reach the output
    task measure(input [8*8-1:0] name, input [3:0] v1, input [3:0] v2, input integer cells);
        begin
            {reset, enable, input_a, input_b} = v1; #10;
            changes = 0; t_start = $realtime;
            {reset, enable, input_a, input_b} = v2; #10;
            settle = t_last - t_start;
            ok = (changes == 1) && (settle == cells * CELL_NS) && (out_delay === out_rtl);
            paths_ok = paths_ok && ok;
            $sformat(line, "  %0s -> out %0s  cells=%0d expected=%0d ns observed=%0.0f ns  %0s",
                name, out_delay ? "rising " : "falling", cells, cells * CELL_NS, settle, verdict(ok));
            say(line);
            $fdisplay(csv, "%0s,%0s,%0d,%0d,%0.0f,%0s", name, out_delay ? "rising" : "falling",
                cells, cells * CELL_NS, settle, verdict(ok));
        end
    endtask

    initial begin
        log = $fopen("output/timing-log.txt", "w");
        if (log == 0) begin
            $display("FAIL: cannot write to output/. Run from the repository folder.");
            $finish(0);
        end
        $dumpfile("output/timing.vcd");
        $dumpvars(0, reset, enable, input_a, input_b, out_rtl, out_delay, mark_delay, mark_glitch);
        mark_delay = 0; mark_glitch = 0; changes = 0;
        paths_ok = 1; settle_ok = 1; sampling_ok = 1;

        say("SWYNEX Task 4 - timing study log");
        say("Assumed model: 1 ns per cell, no wire delay. Not signoff timing.");

        // Figure 1: the 16 input combinations in practice-data order
        for (to = 0; to < 16; to = to + 1) begin
            {reset, enable, input_a, input_b} = to[3:0]; #10;
        end

        // 1. Delay of each input-to-output path
        say("[PATHS] delay from each input to the output");
        csv = $fopen("output/path-delays.csv", "w");
        $fdisplay(csv, "input,output_edge,cells_in_path,expected_ns,observed_ns,pass_fail");
        measure("reset",   4'b1111, 4'b0111, 3);
        measure("reset",   4'b0111, 4'b1111, 3);
        measure("enable",  4'b0011, 4'b0111, 3);
        measure("enable",  4'b0111, 4'b0011, 3);
        measure("input_a", 4'b0101, 4'b0111, 2);
        measure("input_a", 4'b0111, 4'b0101, 2);
        measure("input_b", 4'b0110, 4'b0111, 1);
        measure("input_b", 4'b0111, 4'b0110, 1);
        $fclose(csv);

        // Figure 2, left: enable to out
        {reset, enable, input_a, input_b} = 4'b0011; #10;
        mark_delay = 1; #2 enable = 1; #8 mark_delay = 0;

        // Figure 2, right: a change that glitches
        {reset, enable, input_a, input_b} = 4'b0110; #10;
        mark_glitch = 1; #2 {reset, input_b} = 2'b11; #8 mark_glitch = 0;

        // 2 and 3. All 240 changes, read at several times
        total = 0; glitches = 0; slowest = 0; shown = 0;
        for (k = 0; k <= 5; k = k + 1) early[k] = 0;
        csv = $fopen("output/glitches.csv", "w");
        $fdisplay(csv, "from_inputs,to_inputs,output_before,output_after,output_changes,settling_ns");
        for (from = 0; from < 16; from = from + 1)
            for (to = 0; to < 16; to = to + 1)
                if (from != to) begin
                    {reset, enable, input_a, input_b} = from[3:0]; #10;
                    before = out_delay; changes = 0; t_start = $realtime; t_last = t_start;
                    {reset, enable, input_a, input_b} = to[3:0];
                    #0.5;                 // read half-way between possible changes
                    for (k = 0; k <= 5; k = k + 1) begin
                        if (out_delay !== out_rtl) early[k] = early[k] + 1;
                        #1;
                    end
                    #3.5;
                    total  = total + 1;
                    settle = t_last - t_start;
                    if (settle > slowest) slowest = settle;
                    settle_ok = settle_ok && (out_delay === out_rtl);
                    needed = (before !== out_delay) ? 1 : 0;
                    if (changes > needed) begin
                        glitches = glitches + 1;
                        $fdisplay(csv, "%b,%b,%b,%b,%0d,%0.0f",
                            from[3:0], to[3:0], before, out_delay, changes, settle);
                    end
                end
        $fclose(csv);

        say("[SETTLING] all changes between two input combinations");
        settle_ok = settle_ok && (total == 240) && (slowest == 3 * CELL_NS);
        $sformat(line, "  %0d changes, final output correct in all: %0s", total, verdict(settle_ok));
        say(line);
        $sformat(line, "  slowest settling expected=%0d ns observed=%0.0f ns, margin before the %0d ns read=%0.0f ns",
            3 * CELL_NS, slowest, SAMPLE, SAMPLE - slowest);
        say(line);
        $sformat(line, "  changes with a glitch: %0d of %0d (listed in output/glitches.csv)", glitches, total);
        say(line);

        say("[SAMPLING] wrong readings if the output is read too early");
        csv = $fopen("output/sampling-sweep.csv", "w");
        $fdisplay(csv, "read_after_ns,wrong_readings,out_of,expected,pass_fail");
        for (k = 0; k <= 5; k = k + 1) begin
            // Before 3 ns errors must appear; after 3 ns there must be none
            ok = (k < 3 * CELL_NS) ? (early[k] > 0) : (early[k] == 0);
            sampling_ok = sampling_ok && ok;
            $sformat(line, "  read after %0d.5 ns: %0d of %0d wrong, expected %0s  %0s", k, early[k], total,
                (k < 3 * CELL_NS) ? "some" : "none", verdict(ok));
            say(line);
            $fdisplay(csv, "%0d.5,%0d,%0d,%0s,%0s", k, early[k], total,
                (k < 3 * CELL_NS) ? "some" : "none", verdict(ok));
        end
        $fclose(csv);

        all_ok = paths_ok && settle_ok && sampling_ok;
        $sformat(line, "TIMING STUDY %0s", verdict(all_ok));
        say(line);
        $fclose(log);
        $finish(0);
    end

endmodule
