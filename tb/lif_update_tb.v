// Checks the leaky bucket at the settings neuron_demo uses (100 steps/s):
// it leaks to empty, quick presses fire it, slow presses never do, draining
// stops at empty, and firing empties it.
module lif_update_tb;
    localparam THRESHOLD = 32000, WEIGHT = 14400;

    reg         [15:0] v = 0;
    reg  signed [16:0] current = 0;
    wire        [15:0] v_next;
    wire               fire;
    integer            failures = 0;

    lif_update #(.THRESHOLD(THRESHOLD)) dut (
        .v(v), .current(current), .v_next(v_next), .fire(fire)
    );

    task expect(input ok, input [8*40-1:0] what);
        if (!ok) begin
            $display("FAIL: %0s", what);
            failures = failures + 1;
        end
    endtask

    // From empty, wait `gap` steps before each of `presses` presses.
    task presses(input integer count, input integer gap, output reg fired);
        integer p, s;
        begin
            v = 0;
            fired = 0;
            for (p = 0; p < count; p = p + 1) begin
                current = 0;
                for (s = 0; s < gap; s = s + 1) begin
                    #1 v = v_next;
                end
                current = WEIGHT;
                #1 fired = fired | fire;
                v = v_next;
            end
        end
    endtask

    reg fired;
    integer s;

    initial begin
        v = 10000; current = 0; #1;
        expect(v_next < 10000 && v_next > 9800, "leaks a little each step");

        v = 3;
        for (s = 0; s < 5; s = s + 1) #1 v = v_next;
        expect(v == 0, "leaks all the way to empty");

        presses(3, 20, fired);
        expect(fired, "three presses 0.2 s apart fire");

        presses(10, 100, fired);
        expect(!fired, "presses 1 s apart never fire");

        v = 5000; current = -WEIGHT; #1;
        expect(v_next == 0 && !fire, "draining stops at empty");

        v = 31000; current = WEIGHT; #1;
        expect(fire && v_next == 0, "firing empties the bucket");

        if (failures) $fatal(1, "%0d check(s) failed", failures);
        $display("PASS lif_update");
        $finish;
    end
endmodule
