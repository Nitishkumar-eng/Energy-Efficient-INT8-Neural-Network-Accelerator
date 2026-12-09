`timescale 1ns/1ps
module tb_network;
    bit clk, rst_n, cfg_valid, in_valid, out_ready;
    reg [31:0] cfg_data, features, expected, hidden;
    wire cfg_ready, in_ready, out_valid;
    wire [31:0] scores;
    int8_network dut(.*);
    always #5 clk = ~clk;

    wire [2:0] state = dut.state;
    wire [1:0] column = dut.column;
    wire [7:0] activation = dut.activation;
    wire [3:0] enabled = dut.tile.enabled;
    wire [31:0] operands = dut.tile.x_reg;
    wire tile_valid = dut.tile_valid;
    wire [31:0] vector_reg = dut.vector_reg;
    integer fd, m, i, n, count, total, cycles;
    reg [31:0] words[0:17];
    bit demo;

    task automatic configure;
        begin
            for (i=0; i<18; i=i+1) begin
                cfg_data = words[i];
                cfg_valid = 1;
                @(posedge clk);
                if (!cfg_ready || in_ready) $fatal(1,"configuration arbitration");
                @(negedge clk);
                cfg_valid = 0;
                if (i==6) begin
                    @(posedge clk);
                    if (in_ready) $fatal(1,"partial model visible");
                    @(negedge clk);
                end
            end
        end
    endtask

    initial begin
        demo = $test$plusargs("demo");
        fd = $fopen("build/network.txt","r");
        if (!fd) $fatal(1,"no network vectors");
        total = 0;
        repeat (2) @(negedge clk);
        rst_n = 1;
        for (m=0; m<17; m=m+1) begin
            if ($fscanf(fd,"%d",count)!=1) $fatal(1,"missing count");
            for (i=0; i<18; i=i+1)
                if ($fscanf(fd,"%h",words[i])!=1) $fatal(1,"missing model");
            configure();
            if (m==0 && !demo) begin
                in_valid = 1;
                features = 32'hff008002;
                @(negedge clk);
                in_valid = 0;
                repeat (3) @(negedge clk);
                rst_n = 0;
                @(negedge clk);
                rst_n = 1;
                @(negedge clk);
                if (out_valid || in_ready) $fatal(1,"reset retained stale model");
                configure();
            end
            for (n=0; n<count; n=n+1) begin
                if ($fscanf(fd,"%h %h %h",features,hidden,expected)!=3) $fatal(1,"missing data");
                if (demo) begin
                    $dumpfile("build/inference.vcd");
                    $dumpvars(0,clk,rst_n,in_valid,in_ready,features,state,column,activation,
                              enabled,operands,tile_valid,vector_reg,out_valid,out_ready,scores);
                end
                in_valid = 1;
                @(posedge clk);
                if (!in_ready) $fatal(1,"input rejected");
                @(negedge clk);
                in_valid = 0;
                features = 0;
                cycles = 0;
                while (!out_valid) begin
                    if (cfg_ready || in_ready) $fatal(1,"busy transaction accepted");
                    if (state==2 && tile_valid && scores!==hidden) $fatal(1,"hidden mismatch");
                    @(negedge clk);
                    cycles = cycles+1;
                end
                if (cycles!=11 || scores!==expected)
                    $fatal(1,"model=%0d sample=%0d cycles=%0d got=%h expected=%h",m,n,cycles,scores,expected);
                repeat (n==0 ? 3 : n%4) begin
                    @(negedge clk);
                    if (!out_valid || scores!==expected || cfg_ready || in_ready)
                        $fatal(1,"unstable stalled result");
                end
                out_ready = 1;
                @(negedge clk);
                out_ready = 0;
                if (out_valid) $fatal(1,"duplicate result");
                total = total+1;
                if (demo) begin
                    $display("DEMO hidden=%h scores=%h",hidden,expected);
                    $finish;
                end
            end
        end
        if (total!=337) $fatal(1,"unexpected count");
        $display("PASS network models=17 inferences=337 latency=11");
        $finish;
    end
    initial #200000 $fatal(1,"timeout");
endmodule
