`timescale 1ns/1ps

// Datapath enables are sampled on the rising edge. Synchronous reset
// takes priority over all enables in both the controller and datapath.
module moving_average_controller (
    input  wire clk,
    input  wire rst_n,
    input  wire in_valid,
    output wire in_ready,
    output wire load_sample,
    output wire subtract_old,
    output wire add_new,
    output wire load_result,
    output reg  out_valid
);
    localparam [1:0] IDLE    = 2'd0,
                     SUB_OLD = 2'd1,
                     ADD_NEW = 2'd2,
                     OUTPUT  = 2'd3;

    reg [1:0] state;

    assign in_ready     = (state == IDLE);
    assign load_sample  = in_ready && in_valid;
    assign subtract_old = (state == SUB_OLD);
    assign add_new      = (state == ADD_NEW);
    assign load_result  = (state == OUTPUT);

    always @(posedge clk) begin
        if (!rst_n) begin
            state     <= IDLE;
            out_valid <= 1'b0;
        end else begin
            // Align valid with the registered result, as the FSM returns to IDLE.
            out_valid <= load_result;
            case (state)
                IDLE:    if (in_valid) state <= SUB_OLD;
                SUB_OLD: state <= ADD_NEW;
                ADD_NEW: state <= OUTPUT;
                OUTPUT:  state <= IDLE;
                default: state <= IDLE;
            endcase
        end
    end
endmodule
