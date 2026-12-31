`timescale 1ns/1ps

module moving_average_core (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       in_valid,
    output wire       in_ready,
    input  wire [7:0] sample_in,
    output wire       out_valid,
    output wire [7:0] sample_out
);
    wire load_sample, subtract_old, add_new, load_result;

    moving_average_controller controller (
        .clk(clk),
        .rst_n(rst_n),
        .in_valid(in_valid),
        .in_ready(in_ready),
        .load_sample(load_sample),
        .subtract_old(subtract_old),
        .add_new(add_new),
        .load_result(load_result),
        .out_valid(out_valid)
    );

    moving_average_datapath datapath (
        .clk(clk),
        .rst_n(rst_n),
        .sample_in(sample_in),
        .load_sample(load_sample),
        .subtract_old(subtract_old),
        .add_new(add_new),
        .load_result(load_result),
        .sample_out(sample_out)
    );
endmodule
