`timescale 1ns/1ps
module tb;
    bit clk, rst_n, in_valid, in_last, relu, out_ready;
    reg signed [7:0] activation;
    reg [31:0] weights;
    reg [127:0] bias;
    reg [4:0] shift;
    wire in_ready, out_valid, base_ready, base_valid;
    wire [31:0] result, base_result;
    always #5 clk = ~clk;
    int8_accel dut(.*);
    int8_accel #(.ISOLATE(0)) baseline(
        .in_ready(base_ready), .out_valid(base_valid), .result(base_result), .*
    );

    integer fd, n, length, scale, use_relu, k, x, y, group_id;
    integer dense_flips, isolated_flips, issued, active_ops, seed, stalls;
    reg [31:0] expected, held, hidden, scores;
    reg [127:0] biases;
    reg [7:0] a;
    reg [31:0] w;
    bit frozen, measure;
    reg [63:0] previous_base, previous_dut;

    function automatic integer popcount(input [63:0] word);
        integer i;
        begin
            popcount = 0;
            for (i=0; i<64; i=i+1) popcount = popcount + word[i];
        end
    endfunction

    always @(posedge clk) begin
        if (rst_n) begin
            if (in_ready !== base_ready || out_valid !== base_valid ||
                (out_valid && result !== base_result)) $fatal(1,"baseline divergence");
            if (frozen && (!out_valid || result !== held)) $fatal(1,"stall violation");
            if (out_valid && !out_ready) stalls = stalls+1;
            frozen = out_valid && !out_ready;
            held = result;
        end else frozen = 0;
    end

    // Tasks enter and leave on falling edges. Sample operand registers after NBA.
    task automatic beat(input [7:0] value, input [31:0] column, input last);
        begin
            activation = value;
            weights = column;
            in_valid = 1;
            in_last = last;
            do @(posedge clk); while (!in_ready);
            @(negedge clk);
            in_valid = 0;
            if (measure) begin
                dense_flips = dense_flips + popcount(previous_base ^ {baseline.x_reg,baseline.w_reg});
                isolated_flips = isolated_flips + popcount(previous_dut ^ {dut.x_reg,dut.w_reg});
                previous_base = {baseline.x_reg,baseline.w_reg};
                previous_dut = {dut.x_reg,dut.w_reg};
                issued = issued+4;
                active_ops = active_ops + popcount({60'd0,dut.enabled});
            end
        end
    endtask

    task automatic receive(output [31:0] data, input integer wait_cycles);
        begin
            while (!out_valid) @(negedge clk);
            repeat (wait_cycles) @(negedge clk);
            data = result;
            out_ready = 1;
            @(negedge clk);
            out_ready = 0;
            if (out_valid) $fatal(1,"duplicate output");
        end
    endtask

    task automatic reset_core;
        begin
            rst_n = 0;
            repeat (2) @(negedge clk);
            if (out_valid || in_ready) $fatal(1,"reset failed");
            rst_n = 1;
        end
    endtask

    initial begin
        if (!$value$plusargs("seed=%d",seed)) seed = 17;
        if ($test$plusargs("waves")) begin
            $dumpfile("build/accelerator.vcd");
            $dumpvars(0,tb);
        end
        stalls = 0;
        reset_core();
        bias = 0;
        shift = 0;
        beat(7,32'h01010101,0);
        reset_core();
        beat(1,32'h01010101,1);
        @(negedge clk);
        if (!out_valid) $fatal(1,"expected blocked result");
        reset_core();

        // Back-to-back packets change bias and scaling on successive edges.
        out_ready = 1;
        beat(3,32'h02020202,1);
        bias = {4{32'd2}};
        shift = 1;
        beat(4,32'h01010101,1);
        if (!out_valid || result !== 32'h06060606) $fatal(1,"pipeline first");
        @(negedge clk);
        if (!out_valid || result !== 32'h03030303) $fatal(1,"pipeline second");
        @(negedge clk);
        out_ready = 0;
        fd = $fopen("build/vectors.txt","r");
        if (!fd) $fatal(1,"missing vectors");
        for (n=0; n<352; n=n+1) begin
            if (n>=256 && (n-256)%32==0) begin
                reset_core();
                measure = 1;
                dense_flips = 0;
                isolated_flips = 0;
                previous_base = 0;
                previous_dut = 0;
                active_ops = 0;
                issued = 0;
            end
            if ($fscanf(fd,"%d %d %d %h %h",length,scale,use_relu,biases,expected)!=5)
                $fatal(1,"bad header");
            bias = biases;
            shift = scale;
            relu = use_relu;
            for (k=0; k<length; k=k+1) begin
                if ($fscanf(fd,"%h %h",a,w)!=2) $fatal(1,"bad vector");
                if (!measure && (n+k+seed)%7==0) @(negedge clk);
                beat(a,w,k==length-1);
                if (out_valid) $fatal(1,"early result");
                bias = '1;
                shift = 0;
                relu = !use_relu;
            end
            receive(scores,measure ? 0 : n%4);
            if (scores !== expected) $fatal(1,"packet %0d got=%h expected=%h",n,scores,expected);
            if (measure && n%32==31) begin
                group_id = (n-256)/32;
                if (issued!=8192 || active_ops!=(8192 >> group_id)) $fatal(1,"bad MAC count");
                if (group_id==0 && isolated_flips!=dense_flips) $fatal(1,"dense control");
                if (group_id!=0 && isolated_flips>=dense_flips) $fatal(1,"no activity reduction");
                $display("ACTIVITY seed=%0d group=%0d active=%0d total=%0d base=%0d isolated=%0d",
                         seed,group_id,active_ops,issued,dense_flips,isolated_flips);
            end
        end
        $fclose(fd);
        measure = 0;
        // Two layers using the actual first-layer outputs as input activations.
        // Hidden = ReLU(x,-x,y,-y). Output logits = (abs(x),abs(y)).
        bias = 0;
        shift = 0;
        for (x=-4; x<=4; x=x+1) begin
            for (y=-4; y<=4; y=y+1) begin
                relu = 1;
                beat(x,32'h0000ff01,0);
                beat(y,32'hff010000,1);
                receive(hidden,0);
                relu = 0;
                for (k=0; k<4; k=k+1)
                    beat(hidden[8*k+:8],k<2 ? 32'h00000001 : 32'h00000100,k==3);
                receive(scores,0);
                if (scores[7:0] !== (x<0 ? -x : x) || scores[15:8] !== (y<0 ? -y : y)
                    || scores[31:16] !== 0) $fatal(1,"network mismatch");
            end
        end
        if (stalls < 384) $fatal(1,"insufficient backpressure");
        $display("PASS seed=%0d packets=352 network=81",seed);
        $finish;
    end
    initial #2000000 $fatal(1,"timeout");
endmodule
