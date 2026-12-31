`timescale 1ns/1ps

module moving_average_datapath (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sample_in,
    input  wire       load_sample,
    input  wire       subtract_old,
    input  wire       add_new,
    input  wire       load_result,
    output reg  [7:0] sample_out
);
    reg [31:0] history;
    reg [9:0]  sum;
    reg [7:0]  pending_sample;

    always @(posedge clk) begin
        if (!rst_n) begin
            history        <= 32'd0;
            sum            <= 10'd0;
            pending_sample <= 8'd0;
            sample_out     <= 8'd0;
        end else begin
            if (load_sample)
                pending_sample <= sample_in;

            if (subtract_old)
                sum <= sum - {2'b00, history[31:24]};
            else if (add_new) begin
                sum     <= sum + {2'b00, pending_sample};
                history <= {history[23:0], pending_sample};
            end

            // Four unsigned bytes sum to at most 1020. Truncate after division by four.
            if (load_result)
                sample_out <= sum[9:2];
        end
    end
endmodule
