`timescale 1ns/1ps
module T3_multi_target_controller_tb;
  reg clk=0, rst=1, start=0; reg [63:0] genome; reg [15:0] guide; reg [7:0] rep; reg [1:0] thr;
  wire [63:0] fg; wire [4:0] tf, ea, ev; wire done, pass;
  integer errs=0, i, t, p, j, m, e_tf, e_ea;
  reg [63:0] cur, mk; reg [15:0] w;
  T3_multi_target_controller dut(.clk(clk),.rst(rst),.start(start),.genome(genome),.guide(guide),.replacement(rep),
     .threshold(thr),.final_genome(fg),.targets_found(tf),.edits_applied(ea),.edits_verified(ev),.all_done(done),.all_pass(pass));
  always #5 clk=~clk;
  task run(input [63:0] g, input [15:0] gd, input [7:0] r, input [1:0] th);
    begin
      genome=g; guide=gd; rep=r; thr=th;
      @(negedge clk); start=1; @(negedge clk); start=0;
      t=0; while(!done && t<2000) begin @(negedge clk); t=t+1; end
      // model: scan 0..24 on the current genome, edit in place
      cur=g; e_tf=0;
      for (p=0;p<=24;p=p+1) begin
        w=cur>>(48-2*p); m=0; for(j=0;j<8;j=j+1) if (w[2*j+:2]!==gd[2*j+:2]) m=m+1;
        if (m<=th) begin e_tf=e_tf+1; mk=64'hFF<<(56-2*p); cur=(cur&~mk)|({56'd0,r}<<(56-2*p)); end
      end
      if (!done || fg!==cur || tf!==e_tf || ea!==e_tf || ev!==e_tf || pass!==(e_tf>0)) begin
        errs=errs+1; $display("FAIL g=%h gd=%h r=%h th=%0d: tf=%0d ea=%0d ev=%0d pass=%b fg=%h | exp n=%0d fg=%h",
                              g,gd,r,th,tf,ea,ev,pass,fg,e_tf,cur);
      end else $display("ok  g=%h gd=%h r=%h th=%0d -> targets=%0d final=%h", g,gd,r,th,tf,fg);
      repeat(2) @(negedge clk);
    end
  endtask
  initial begin
    repeat(3) @(negedge clk); rst=0; @(negedge clk);
    run(64'h1B1B_0000_1B1B_0000, 16'h1B1B, 8'hFF, 0);   // 2 separate targets (pos 0 and 16)
    run(64'h0, 16'hFFFF, 8'h12, 2);                      // no target
    run(64'h0, 16'h0000, 8'h00, 0);                      // all-A, rep=AAAA: 25 targets
    run(64'h0, 16'h0000, 8'hFF, 0);                      // overlap: edit destroys later matches
    run(64'h0, 16'h0000, 8'hFF, 2);                      // overlap w/ threshold
    run(64'h1B1B_1B1B_1B1B_1B1B, 16'h1B1B, 8'h1B, 0);    // repeats, replacement keeps matching
    run(64'h0000_0000_0000_1B1B, 16'h1B1B, 8'hFF, 0);    // boundary target at pos 24
    for (i=0;i<300;i=i+1) begin
      genome={$random,$random}; guide=$random; rep=$random;
      if (i%2) begin p=$unsigned($random)%25; genome=(genome&~(64'hFFFF<<(48-2*p)))|({48'd0,guide}<<(48-2*p)); end
      if (i%3==0) begin guide={rep,rep}; end            // replacement similar to guide -> overlapping re-matches
      run(genome, guide, rep, $unsigned($random)%3);
    end
    if (errs==0) $display("T3_multi_target_controller: ALL TESTS PASSED"); else $display("T3_multi_target_controller: %0d FAILURES",errs);
    $finish;
  end
endmodule