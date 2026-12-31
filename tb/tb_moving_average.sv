`timescale 1ns/1ps

module tb_moving_average;
    logic clk = 0;
    logic rst_n = 0;
    logic in_valid = 0;
    logic in_ready;
    logic [7:0] sample_in = 0;
    logic out_valid;
    logic [7:0] sample_out;

    moving_average_core dut (.*);
    always #20 clk = ~clk;

    int cycle = 0;
    int due_cycle = -1;
    logic [7:0] pending_expected;
    logic [7:0] last_output = 0;
    int checked = 0;
    int canceled = 0;
    int busy_requests = 0;
`ifndef GATE_LEVEL
    int state_visits [4];
    int transitions [4][4];
    int resets_from [4];
`endif
    int scenarios = 0;
    int scenario_checked = 0;
    int scenario_canceled = 0;
    reg [8*32-1:0] scenario_name = 0;

`ifndef GATE_LEVEL
    function automatic int state_index(input logic [1:0] state);
        case (state)
            dut.controller.IDLE:    return 0;
            dut.controller.SUB_OLD: return 1;
            dut.controller.ADD_NEW: return 2;
            dut.controller.OUTPUT:  return 3;
            default:     return -1;
        endcase
    endfunction
`endif

    task automatic fail(input string reason);
        $fatal(1, "FAIL [%0s, cycle %0d] %s", scenario_name, cycle, reason);
    endtask

    task automatic run_cycle(
        input bit release_reset,
        input bit valid,
        input logic [7:0] data,
        input logic [7:0] expected,
        output bit accepted
    );
`ifndef GATE_LEVEL
        int before_state, after_state, expected_state;
`endif

        @(negedge clk);
        rst_n = release_reset;
        in_valid = valid;
        sample_in = data;

        @(posedge clk);
        cycle++;
`ifndef GATE_LEVEL
        before_state = state_index(dut.controller.state);
`endif
        accepted = rst_n && in_valid && in_ready;

        if (!rst_n) begin
            if (due_cycle >= 0) canceled++;
            due_cycle = -1;
            last_output = 0;
`ifndef GATE_LEVEL
            if (before_state >= 0) resets_from[before_state]++;
            expected_state = 0;
`endif
        end else begin
            if (in_ready !== (due_cycle < 0)) fail("incorrect input-ready timing");
            if (in_valid && !in_ready) busy_requests++;
            if (accepted) begin
                due_cycle = cycle + 3;
                pending_expected = expected;
            end

`ifndef GATE_LEVEL
            case (before_state)
                0: expected_state = accepted ? 1 : 0;
                1: expected_state = 2;
                2: expected_state = 3;
                3: expected_state = 0;
                default: fail("invalid FSM state");
            endcase
`endif
        end

        #1;
`ifndef GATE_LEVEL
        after_state = state_index(dut.controller.state);
        if (after_state != expected_state) fail("incorrect FSM transition");
        state_visits[after_state]++;
        if (rst_n) transitions[before_state][after_state]++;
`endif

        if (out_valid !== (due_cycle == cycle)) fail("incorrect output-valid timing");
        if (due_cycle == cycle) begin
            if (sample_out !== pending_expected)
                fail($sformatf("expected %0d, got %0d", pending_expected, sample_out));
            last_output = pending_expected;
            checked++;
            due_cycle = -1;
        end else if (sample_out !== last_output) begin
            fail("output changed outside a valid cycle or did not clear on reset");
        end
    endtask

    task automatic finish_scenario;
        if (due_cycle >= 0) fail("scenario ended with a pending sample");
        if (scenario_name != 0) begin
            $display("PASS %0s: %0d outputs, %0d reset cancellations",
                     scenario_name, checked - scenario_checked, canceled - scenario_canceled);
            scenarios++;
        end
    endtask

    initial begin : test_sequence
        int vectors_file, fields, value, expected, wait_attempts;
        reg [8*128-1:0] line;
        reg [8*32-1:0] action, label_text;
        bit accepted;

        $dumpfile("tb/waveform.vcd");
        $dumpvars(2, tb_moving_average);
`ifndef GATE_LEVEL
        $dumpvars(1, dut.controller, dut.datapath);
`endif

`ifndef GATE_LEVEL
        for (int i = 0; i < 4; i++) begin
            state_visits[i] = 0;
            resets_from[i] = 0;
            for (int j = 0; j < 4; j++) transitions[i][j] = 0;
        end
`endif

        vectors_file = $fopen("tb/test_vectors.txt", "r");
        if (!vectors_file) fail("could not open tb/test_vectors.txt");
        while ($fgets(line, vectors_file)) begin
            fields = $sscanf(line, "%s %d %d %s", action, value, expected, label_text);
            if (fields != 4) fail("malformed test vector");
            case (action)
                "scenario": begin
                    finish_scenario();
                    scenario_name = label_text;
                    scenario_checked = checked;
                    scenario_canceled = canceled;
                end
                "reset": run_cycle(0, 0, '0, '0, accepted);
                "idle": repeat (value) run_cycle(1, 0, '0, '0, accepted);
                "sample": begin
                    if (value < 0 || value > 255 || expected < 0 || expected > 255)
                        fail("sample or expected result is outside the 8-bit range");
                    accepted = 0;
                    for (wait_attempts = 0; wait_attempts < 4 && !accepted; wait_attempts++) begin
                        run_cycle(1, 1, value[7:0], expected[7:0], accepted);
                    end
                    if (!accepted) fail("timed out waiting for input-ready");
                end
                default: fail("unknown test vector action");
            endcase
        end
        $fclose(vectors_file);
        finish_scenario();

        if (scenarios == 0 || checked == 0 || busy_requests == 0)
            fail("missing scenario, sample, or backpressure coverage");
`ifndef GATE_LEVEL
        if (state_visits[0] == 0 || state_visits[1] == 0 ||
            state_visits[2] == 0 || state_visits[3] == 0 ||
            transitions[0][0] == 0 || transitions[0][1] == 0 ||
            transitions[1][2] == 0 || transitions[2][3] == 0 || transitions[3][0] == 0 ||
            resets_from[1] == 0 || resets_from[2] == 0 || resets_from[3] == 0)
            fail("missing FSM coverage");

        $display("States IDLE=%0d SUB_OLD=%0d ADD_NEW=%0d OUTPUT=%0d",
                 state_visits[0], state_visits[1], state_visits[2], state_visits[3]);
        $display("Transitions IDLE->IDLE=%0d IDLE->SUB_OLD=%0d SUB_OLD->ADD_NEW=%0d ADD_NEW->OUTPUT=%0d OUTPUT->IDLE=%0d",
                 transitions[0][0], transitions[0][1], transitions[1][2],
                 transitions[2][3], transitions[3][0]);
        $display("Reset from SUB_OLD=%0d ADD_NEW=%0d OUTPUT=%0d",
                 resets_from[1], resets_from[2], resets_from[3]);
`endif
        $display("PASS: %0d scenarios; %0d outputs checked; %0d reset cancellations; %0d busy cycles with input valid",
                 scenarios, checked, canceled, busy_requests);
        $finish;
    end
endmodule
