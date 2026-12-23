// Drives the chip's body with the motor spike counts that tools/worm_sim.py
// recorded from its closed-loop run, and checks the body's whole state after
// every step. After a few steps it also draws the body and checks every
// pixel of the picture against the model's.
`timescale 1ns/1ns
module body_tb;
    localparam STEPS  = 3000;
    localparam PIXELS = 240 * 136;

    reg clk = 0;
    always #5 clk = ~clk;

    reg        go = 0, draw = 0;
    reg  [4:0] back = 0, fwd = 0, dorsal = 0, ventral = 0;
    wire       done, wall, busy, drawing_back, worm;
    wire signed [17:0] x, y;
    wire [5:0] seg, base;
    wire [7:0] seg_dir, phase;
    wire signed [15:0] turn;
    wire signed [9:0]  speed, progress;

    body dut (
        .clk(clk), .go(go), .back(back), .fwd(fwd), .dorsal(dorsal),
        .ventral(ventral), .done(done), .x(x), .y(y), .seg(seg),
        .seg_dir(seg_dir), .wall(wall), .base(base), .turn(turn),
        .phase(phase), .speed(speed), .progress(progress)
    );

    worm_render render (
        .clk(clk), .draw(draw), .frame_start(1'b0), .head_x(x), .head_y(y),
        .seg(seg), .seg_dir(seg_dir), .busy(busy), .back(drawing_back),
        .de(1'b0), .x(10'd0), .y(10'd0), .worm(worm)
    );

    reg [31:0] inputs [0:STEPS-1];
    reg [19:0] states [0:STEPS*8-1];
    reg [15:0] frames [0:4*PIXELS/16-1];
    integer s, k, w, frame = 0, failures = 0;
    reg [19:0] got [0:7];
    reg [15:0] word;
    reg [14:0] idx;

    task fail(input [8*48-1:0] what, input integer index);
        begin
            if (failures < 10) $display("FAIL step %0d: %0s %0d", s, what, index);
            failures = failures + 1;
        end
    endtask

    initial begin
        $readmemh("build/body/body_in.hex", inputs);
        $readmemh("build/body/body_out.hex", states);
        $readmemh("build/body/frames.hex", frames);
        for (s = 0; s < STEPS; s = s + 1) begin
            {dorsal, ventral, fwd, back} = {inputs[s][28:24], inputs[s][20:16],
                                            inputs[s][12:8], inputs[s][4:0]};
            @(negedge clk) go = 1;
            @(negedge clk) go = 0;
            wait (done);
            @(negedge clk);
            got[0] = x[17:0];   got[1] = y[17:0];   got[2] = base;
            got[3] = turn[15:0]; got[4] = phase;     got[5] = speed[9:0];
            got[6] = progress[9:0]; got[7] = wall;
            for (k = 0; k < 8; k = k + 1)
                if (got[k] !== states[s * 8 + k]) fail("state word", k);

            // Same steps as FRAMES in tools/worm_sim.py.
            if (s == 1 || s == 500 || s == 1500 || s == 2999) begin
                @(negedge clk) draw = 1;
                @(negedge clk) draw = 0;
                wait (!busy);
                for (w = 0; w < PIXELS / 16; w = w + 1) begin
                    for (k = 0; k < 16; k = k + 1)
                    begin
                        idx = w * 16 + k;
                        word[k] = render.pic[{drawing_back, idx}];
                    end
                    if (word !== frames[frame * PIXELS / 16 + w]) fail("picture word", w);
                end
                frame = frame + 1;
            end
        end
        if (failures) $fatal(1, "body: %0d mismatch(es) with the model", failures);
        $display("PASS body: %0d steps and %0d pictures match the model", STEPS, frame);
        $finish;
    end
endmodule
