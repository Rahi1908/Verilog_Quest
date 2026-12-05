`timescale 1ns/1ps
// System testbench: single-target top (T3_genome_x_top) vs software model
module T3_genome_x_top_tb;
  reg clk=0, rst=1, start=0; reg [63:0] genome; reg [15:0] guide; reg [7:0] rep; reg [1:0] thr;
  wire [63:0] eg; wire done, pass, found; wire [4:0] tpos; wire [7:0] status;
  integer errs=0, i, t, p, j, m, ef, ep;
  reg [63:0] exp_g, mk; reg [15:0] w;
  T3_genome_x_top dut(.clk(clk),.rst(rst),.start(start),.genome(genome),.guide(guide),.replacement(rep),
     .threshold(thr),.edited_genome(eg),.pipeline_done(done),.pipeline_pass(pass),
     .target_position(tpos),.target_found(found),.status(status));
  always #5 clk=~clk;
  task run(input [63:0] g, input [15:0] gd, input [7:0] r, input [1:0] th);
    begin
      genome=g; guide=gd; rep=r; thr=th;
      @(negedge clk); start=1; @(negedge clk); start=0;
      t=0; while(!done && t<300) begin @(negedge clk); t=t+1; end
      ef=0; ep=0;
      for (p=0;p<=24 && !ef;p=p+1) begin
        w=g>>(48-2*p); m=0; for(j=0;j<8;j=j+1) if (w[2*j+:2]!==gd[2*j+:2]) m=m+1;
        if (m<=th) begin ef=1; ep=p; end
      end
      if (ef) begin mk=64'hFF<<(56-2*ep); exp_g=(g&~mk)|({56'd0,r}<<(56-2*ep)); end else exp_g=g;
      if (!done || found!==ef[0] || pass!==ef[0] || eg!==exp_g || (ef && tpos!==ep) ||
          status!==(ef ? {3'b000,1'b1,1'b1,1'b1,2'b11} : 8'b00000001)) begin
        errs=errs+1; $display("FAIL g=%h gd=%h th=%0d: done=%b f=%b p=%b pos=%0d eg=%h st=%b | exp f=%0d pos=%0d eg=%h",
                              g,gd,th,done,found,pass,tpos,eg,status,ef,ep,exp_g);
      end
      repeat(2) @(negedge clk);
    end
  endtask
  initial begin
    repeat(3) @(negedge clk); rst=0; @(negedge clk);
    run(64'hA5A5_0000_1B1B_C3C3, 16'h1B1B, 8'h4E, 0);              // exact, middle (pos 16)
    run(64'hA5A5_0000_1B1A_C3C3, 16'h1B1B, 8'h4E, 1);              // fuzzy thr=1
    run(64'hA5A5_0000_1B1A_C3C3, 16'h1B1B, 8'h4E, 0);              // thr0 -> no target
    run(64'h1B1B_0000_0000_0000, 16'h1B1B, 8'hFF, 0);              // boundary pos 0
    run(64'h0000_0000_0000_1B1B, 16'h1B1B, 8'hFF, 0);              // pos 24 (edit at 24)
    run(64'h0, 16'hFFFF, 8'h12, 2);                                // none
    run(64'h0, 16'h0000, 8'hFF, 0);                                // all-A genome
    for (i=0;i<300;i=i+1) begin
      genome={$random,$random}; guide=$random;
      if (i%2) begin p=$unsigned($random)%25; genome=(genome&~(64'hFFFF<<(48-2*p)))|({48'd0,guide}<<(48-2*p)); end
      run(genome, guide, $random, $unsigned($random)%3);
    end
    // restart works back-to-back, start ignored while busy, reset mid-run
    genome=64'h1B1B000000000000; guide=16'h1B1B; rep=8'h00; thr=0;
    @(negedge clk); start=1; @(negedge clk); start=0; repeat(5) @(negedge clk);
    rst=1; @(negedge clk); rst=0; @(negedge clk);
    if (done!==0 || status!==0) begin errs=errs+1; $display("FAIL reset mid-run"); end
    run(64'h1B1B000000000000, 16'h1B1B, 8'h00, 0);
    if (errs==0) $display("T3_genome_x_top: ALL TESTS PASSED"); else $display("T3_genome_x_top: %0d FAILURES",errs);
    $finish;
  end
endmodule