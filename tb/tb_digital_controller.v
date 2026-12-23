// Self-checking testbench from Task 3, reused in Task 4.
// Changes since Task 3: the module under test can be chosen with -DDUT=<name>,
// the log header names the results folder, and evidence paths follow the +out folder.
// Run from the repository folder, because file paths are relative to it.
//
// Test groups
//   [PRACTICE]    16 supplied rows, compared with expected_output
//   [SYNTHETIC]   4 invalid records that must be rejected, not repaired
//   [TRANSITION]  all 240 changes from one input combination to another
//   [UNKNOWN]     x driven on the module inputs
//
// Every expected 0 or 1 in [PRACTICE] and [TRANSITION] is read from
// practice-data.csv. The testbench holds no second copy of the logic.
//
// Option: +out=<folder>  write the results somewhere other than output/

`timescale 1ns / 1ps

`ifndef DUT
    `define DUT digital_controller
`endif

module tb_digital_controller;

    localparam W = 8 * 32;                // text field: up to 32 characters
    localparam L = 8 * 200;               // log line and file path

    // Signals to and from the module under test
    reg  reset, enable, input_a, input_b;
    reg  expected;                        // shown next to out in the waveform
    wire out;

    `DUT dut (
        .reset(reset), .enable(enable),
        .input_a(input_a), .input_b(input_b), .out(out)
    );

    // Current CSV record: case_id, reset, enable, input_a, input_b, expected
    reg [W-1:0] field [0:5];
    reg [W-1:0] observed;
    reg         got_record, ok;
    integer     n_fields;

    // Expected output for each input combination, loaded from the CSV
    reg         table_out  [0:15];
    reg  [15:0] table_seen;

    // Results
    reg [W-1:0] syn_id [1:4], syn_exp [1:4], syn_obs [1:4];
    reg         practice_ok, missing_ok, value_ok, transition_ok, unknown_ok;
    reg         saw_0, saw_1;
    integer     practice_rows, practice_pass, syn_rows, syn_pass;
    integer     trans_rows, trans_pass, unknown_rows, unknown_pass;

    integer     log, csv, src, i, from, to;
    reg [L-1:0] dir, path, line;

    // ---------------------------------------------------------------- helpers

    function [8*4-1:0] verdict(input pass);
        verdict = pass ? "PASS" : "FAIL";
    endfunction

    function [W-1:0] shown(input [W-1:0] text);
        shown = (text == 0) ? "<empty>" : text;
    endfunction

    function is_bit(input [W-1:0] text);
        is_bit = (text == "0") || (text == "1");
    endfunction

    task say(input [L-1:0] text);         // screen and log file
        begin
            $display("%0s", text);
            $fdisplay(log, "%0s", text);
        end
    endtask

    task open_write(output integer fd, input [W-1:0] name);
        begin
            $sformat(path, "%0s/%0s", dir, name);
            fd = $fopen(path, "w");
            if (fd == 0) begin
                $display("FAIL: cannot write %0s. Run from the repository folder.", path);
                $finish(0);
            end
        end
    endtask

    // Read one non-blank line and split it on commas. Nothing is filled in.
    task read_record(input integer fd);
        integer c;
        integer n;
        reg     done;
        begin
            for (n = 0; n < 6; n = n + 1) field[n] = 0;
            n_fields = 1; got_record = 0; done = 0;
            while (!done) begin
                c = $fgetc(fd);
                if (c == -1) done = 1;
                else if (c == "\n") done = got_record;
                else if (c != 13) begin   // 13 = CR, for Windows line endings
                    got_record = 1;
                    if (c == ",") n_fields = n_fields + 1;
                    else if (n_fields <= 6)
                        field[n_fields-1] = (field[n_fields-1] << 8) | c[7:0];
                end
            end
        end
    endtask

    // Check the record, then drive the module only if all four inputs are valid.
    task apply_record;
        begin
            if      (field[1] == 0) observed = "INVALID_MISSING:reset";
            else if (field[2] == 0) observed = "INVALID_MISSING:enable";
            else if (field[3] == 0) observed = "INVALID_MISSING:input_a";
            else if (field[4] == 0) observed = "INVALID_MISSING:input_b";
            else if (!is_bit(field[1])) observed = "INVALID_VALUE:reset";
            else if (!is_bit(field[2])) observed = "INVALID_VALUE:enable";
            else if (!is_bit(field[3])) observed = "INVALID_VALUE:input_a";
            else if (!is_bit(field[4])) observed = "INVALID_VALUE:input_b";
            else begin
                reset    = (field[1] == "1");
                enable   = (field[2] == "1");
                input_a  = (field[3] == "1");
                input_b  = (field[4] == "1");
                expected = (field[5] == "1") ? 1'b1 : (field[5] == "0") ? 1'b0 : 1'bx;
                #5;                       // let the output settle, then sample
                if      (out === 1'b0) observed = "0";
                else if (out === 1'b1) observed = "1";
                else                   observed = "UNKNOWN";
                #5;
            end
            ok = (n_fields == 6) && (observed == field[5]);
        end
    endtask

    task report_record;
        begin
            $sformat(line, "  %0s  reset=%0s enable=%0s input_a=%0s input_b=%0s  expected=%0s observed=%0s  %0s",
                field[0], shown(field[1]), shown(field[2]), shown(field[3]), shown(field[4]),
                field[5], observed, verdict(ok));
            say(line);
            $fwrite(csv, "%0s,", field[0]);
            for (i = 1; i <= 4; i = i + 1)
                if (field[i] == 0) $fwrite(csv, ",");
                else               $fwrite(csv, "%0s,", field[i]);
            $fdisplay(csv, "%0s,%0s,%0s", field[5], observed, verdict(ok));
        end
    endtask

    // ------------------------------------------------------------ test groups

    task test_practice;
        begin
            say("[PRACTICE] expected_output from file vs output of the module");
            src = $fopen("input/original/practice-data.csv", "r");
            open_write(csv, "practice-data-results.csv");
            if (src == 0) begin
                say("FAIL: cannot open practice-data.csv. Run from the repository folder.");
                $finish(0);
            end
            $fdisplay(csv, "case_id,reset,enable,input_a,input_b,expected_output,observed_output,pass_fail");
            read_record(src);             // header
            read_record(src);
            while (got_record) begin
                apply_record;
                report_record;
                practice_rows = practice_rows + 1;
                if (ok) practice_pass = practice_pass + 1;
                if (observed == "0") saw_0 = 1;
                if (observed == "1") saw_1 = 1;
                if (is_bit(field[1]) && is_bit(field[2]) && is_bit(field[3]) &&
                    is_bit(field[4]) && is_bit(field[5])) begin
                    table_out [{reset, enable, input_a, input_b}] = expected;
                    table_seen[{reset, enable, input_a, input_b}] = 1'b1;
                end
                read_record(src);
            end
            $fclose(src); $fclose(csv);
            practice_ok = (practice_rows == 16) && (practice_pass == 16) && (&table_seen);
            $sformat(line, "  %0d of %0d rows match", practice_pass, practice_rows);
            say(line);
        end
    endtask

    task test_synthetic;
        begin
            say("[SYNTHETIC] invalid records must be rejected, not repaired");
            src = $fopen("input/synthetic/synthetic-cases.csv", "r");
            open_write(csv, "synthetic-results.csv");
            if (src == 0) begin
                say("FAIL: cannot open synthetic-cases.csv. Run from the repository folder.");
                $finish(0);
            end
            $fdisplay(csv, "case_id,reset,enable,input_a,input_b,expected_result,observed_result,pass_fail");
            read_record(src);
            read_record(src);
            while (got_record) begin
                apply_record;
                report_record;
                syn_rows = syn_rows + 1;
                if (ok) syn_pass = syn_pass + 1;
                if (syn_rows <= 4) begin
                    syn_id [syn_rows] = field[0];
                    syn_exp[syn_rows] = field[5];
                    syn_obs[syn_rows] = observed;
                end
                if (syn_rows <= 2) missing_ok = missing_ok && ok;
                else               value_ok   = value_ok && ok;
                read_record(src);
            end
            $fclose(src); $fclose(csv);
            missing_ok = missing_ok && (syn_rows == 4);
            value_ok   = value_ok   && (syn_rows == 4);
            $sformat(line, "  %0d of %0d records handled as expected", syn_pass, syn_rows);
            say(line);
        end
    endtask

    // The output must depend on the present inputs only, never on the past.
    task test_transitions;
        begin
            say("[TRANSITION] every change between two input combinations (reset enable a b)");
            open_write(csv, "transition-results.csv");
            $fdisplay(csv, "from_inputs,to_inputs,expected_output,observed_output,pass_fail");
            for (from = 0; from < 16; from = from + 1)
                for (to = 0; to < 16; to = to + 1)
                    if (from != to) begin
                        {reset, enable, input_a, input_b} = from[3:0];
                        expected = table_out[from];
                        #5;
                        {reset, enable, input_a, input_b} = to[3:0];
                        expected = table_out[to];
                        #5;
                        ok = table_seen[to] && (out === expected);
                        trans_rows = trans_rows + 1;
                        if (ok) trans_pass = trans_pass + 1;
                        else begin
                            $sformat(line, "  %b -> %b  expected=%b observed=%b  FAIL",
                                from[3:0], to[3:0], expected, out);
                            say(line);
                        end
                        $fdisplay(csv, "%b,%b,%b,%b,%0s", from[3:0], to[3:0], expected, out, verdict(ok));
                    end
            $fclose(csv);
            transition_ok = (trans_rows == 240) && (trans_pass == 240);
            $sformat(line, "  %0d of %0d transitions match", trans_pass, trans_rows);
            say(line);
        end
    endtask

    task check_unknown(input r, input e, input a, input b, input want);
        begin
            reset = r; enable = e; input_a = a; input_b = b; expected = want;
            #5;
            ok = (out === want);
            unknown_rows = unknown_rows + 1;
            if (ok) unknown_pass = unknown_pass + 1;
            $sformat(line, "  reset=%b enable=%b input_a=%b input_b=%b  expected=%b observed=%b  %0s",
                reset, enable, input_a, input_b, want, out, verdict(ok));
            say(line);
            #5;
        end
    endtask

    task write_template;
        begin
            open_write(csv, "validation-results.csv");
            $fdisplay(csv, "test_id,test_case,expected,observed,pass_fail,evidence");
            $fdisplay(csv, "T01,Normal input,16 of 16 practice rows match expected_output,%0d of %0d practice rows match expected_output,%0s,%0s/practice-data-results.csv; %0s/simulation-log.txt [PRACTICE]",
                practice_pass, practice_rows, verdict(practice_ok), dir, dir);
            $fdisplay(csv, "T02,Missing or empty input,%0s=%0s; %0s=%0s,%0s=%0s; %0s=%0s,%0s,%0s/synthetic-results.csv rows S01 and S02; %0s/simulation-log.txt [SYNTHETIC]",
                syn_id[1], syn_exp[1], syn_id[2], syn_exp[2],
                syn_id[1], syn_obs[1], syn_id[2], syn_obs[2], verdict(missing_ok), dir, dir);
            $fdisplay(csv, "T03,Constraint violation,%0s=%0s; %0s=%0s,%0s=%0s; %0s=%0s,%0s,%0s/synthetic-results.csv rows S03 and S04; %0s/simulation-log.txt [SYNTHETIC]",
                syn_id[3], syn_exp[3], syn_id[4], syn_exp[4],
                syn_id[3], syn_obs[3], syn_id[4], syn_obs[4], verdict(value_ok), dir, dir);
            $fclose(csv);
            say("[TEMPLATE] validation-template.csv, completed");
            say({"  T01  Normal input            ", verdict(practice_ok)});
            say({"  T02  Missing or empty input  ", verdict(missing_ok)});
            say({"  T03  Constraint violation    ", verdict(value_ok)});
        end
    endtask

    // ------------------------------------------------------------ main program

    initial begin
        dir = "output";
        if ($value$plusargs("out=%s", dir)) ;
        open_write(log, "simulation-log.txt");
        $sformat(path, "%0s/waveform.vcd", dir);
        $dumpfile(path);
        $dumpvars(0, reset, enable, input_a, input_b, expected, out);

        practice_rows = 0; practice_pass = 0; syn_rows = 0; syn_pass = 0;
        trans_rows = 0; trans_pass = 0; unknown_rows = 0; unknown_pass = 0;
        missing_ok = 1; value_ok = 1; table_seen = 0; saw_0 = 0; saw_1 = 0;
        for (i = 1; i <= 4; i = i + 1) begin
            syn_id[i] = "none"; syn_exp[i] = "none"; syn_obs[i] = "none";
        end

        say("SWYNEX Task 4 - functional simulation log");
        $sformat(line, "Results folder: %0s", dir);
        say(line);
        test_practice;
        test_synthetic;
        test_transitions;

        say("[UNKNOWN] x on a module input");
        check_unknown(1'b0, 1'b1, 1'b1, 1'bx, 1'bx);   // x reaches the output
        check_unknown(1'bx, 1'b1, 1'b1, 1'b1, 1'bx);
        check_unknown(1'b1, 1'bx, 1'bx, 1'bx, 1'b0);   // reset still forces 0
        unknown_ok = (unknown_pass == unknown_rows);

        say("[COVERAGE]");
        $sformat(line, "  input combinations %0d of 16, transitions %0d of 240, output seen at 0: %0s, at 1: %0s",
            table_seen[0]  + table_seen[1]  + table_seen[2]  + table_seen[3]  +
            table_seen[4]  + table_seen[5]  + table_seen[6]  + table_seen[7]  +
            table_seen[8]  + table_seen[9]  + table_seen[10] + table_seen[11] +
            table_seen[12] + table_seen[13] + table_seen[14] + table_seen[15] + 0,
            trans_rows, saw_0 ? "yes" : "no", saw_1 ? "yes" : "no");
        say(line);

        write_template;
        $sformat(line, "CHECKS %0d run, %0d failed",
            practice_rows + syn_rows + trans_rows + unknown_rows,
            practice_rows + syn_rows + trans_rows + unknown_rows
            - practice_pass - syn_pass - trans_pass - unknown_pass);
        say(line);
        say({"OVERALL ", verdict(practice_ok && missing_ok && value_ok && transition_ok && unknown_ok)});
        $fclose(log);
        $finish(0);
    end

endmodule
