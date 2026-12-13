`timescale 1ns/1ps
module tb;
    reg clk=0, rst_n=0, in_valid=0, in_last=0;
    reg signed [7:0] activation;
    reg [31:0] weights;
    wire in_ready,out_valid;
    wire [31:0] result;
    int8_accel dut(.clk(clk),.rst_n(rst_n),.activation(activation),.weights(weights),
        .bias(128'b0),.shift(5'd2),.relu(1'b0),.in_ready(in_ready),
        .in_valid(in_valid),.in_last(in_last),.out_valid(out_valid),.out_ready(1'b1),.result(result));
    always #5 clk=~clk;
    integer p,j,received=0;
    initial begin
        activation=0; weights=0;
        repeat(5) @(negedge clk);
        rst_n=1;
        $dumpfile("build/gate.vcd"); $dumpvars(0,dut);
        for(p=0;p<256;p=p+1) begin
            for(j=0;j<4;j=j+1) begin
                in_valid=1; in_last=j==3;
                activation=(j==p%4) ? 4 : 0;
                weights=32'h01010101*((p+j)%128);
                @(negedge clk);
                if (in_ready!==1) $fatal(1,"unexpected stall");
            end
        end
        in_valid=0;
        repeat(5) @(negedge clk);
        if (received!=256) $fatal(1,"missing outputs");
        $display("PASS gate-level packets=%0d",received);
        $finish;
    end
    always @(posedge clk) if (rst_n && out_valid) begin
        if (result!==32'h01010101*((received+received%4)%128)) $fatal(1,"mismatch %0d",received);
        received=received+1;
    end
endmodule
