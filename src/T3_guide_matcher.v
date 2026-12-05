module T3_guide_matcher( input wire [15:0]guide,
input wire [15:0] window,
input [1:0] threshold,
output wire [3:0] mismatch_count,
output wire match );

assign mismatch_count = (guide[15:14]!= window[15:14]) + (guide[13:12]!= window[13:12]) + (guide[11:10]!= window[11:10])  +(guide[9:8]!= window[9:8]) + (guide[7:6]!= window[7:6]) +(guide[5:4]!= window[5:4])+ (guide[3:2]!= window[3:2]) + (guide[1:0]!= window[1:0]) ;

assign match = (mismatch_count <= {2'b00, threshold})? 1'b1 : 1'b0 ;

 


endmodule