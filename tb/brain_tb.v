// Runs the chip's brain through the same schedule as tools/brain_model.py
// (30 steps each of touch, rest, food, rest) and checks that exactly the
// same cells fire on every step, in the same order.
`timescale 1ns/1ns
module brain_tb;
    localparam STEPS = 120;

    reg clk = 0;
    always #5 clk = ~clk;

    reg        step = 0, touch = 0, food = 0;
    wire       busy, updated, fired, backward, forward;
    wire [8:0] cell_id;
    wire [3:0] glow;

    brain dut (
        .clk(clk), .step(step), .touch(touch), .food(food), .busy(busy),
        .updated(updated), .cell_id(cell_id), .fired(fired), .glow(glow),
        .role(), .backward(backward), .forward(forward)
    );

    // Per step: how many cells fire, then which. Written by the model.
    reg [9:0] expected [0:65535];
    integer   pos = 0, left = 0, s = 0, total = 0, failures = 0;

    task fail(input [8*64-1:0] what);
        begin
            if (failures < 10) $display("FAIL step %0d: %0s", s, what);
            failures = failures + 1;
        end
    endtask

    always @(posedge clk)
        if (updated && fired) begin
            if (left == 0)
                fail("an extra cell fired");
            else if (expected[pos] !== cell_id)
                fail("a different cell fired");
            pos   = pos + (left != 0);
            left  = left - (left != 0);
            total = total + 1;
        end

    initial begin
        $readmemh("build/brain/expected.hex", expected);
        for (s = 0; s < STEPS; s = s + 1) begin
            touch = s < 30;
            food  = s >= 60 && s < 90;
            left  = expected[pos];
            pos   = pos + 1;
            @(negedge clk) step = 1;
            @(negedge clk) step = 0;
            wait (!busy);
            @(negedge clk);
            if (left != 0) begin
                fail("an expected cell didn't fire");
                pos = pos + left;
            end
        end
        if (failures) $fatal(1, "brain: %0d mismatch(es) with the model", failures);
        $display("PASS brain: %0d spikes over %0d steps match the model", total, STEPS);
        $finish;
    end
endmodule
