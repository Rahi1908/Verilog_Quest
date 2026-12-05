module T3_genome_window_generator ( input clk, input rst, input [15:0]fragment, input fragment_valid, output reg [15:0]window, output reg window_valid);

// 1st fragment : window = fragment (genome pos 0), valid 1 clk later
// next fragments: 8 windows, 1 per clk, starting 1 clk after fragment is taken
//                 (offsets 1..8 of {prev,current}) -> crosses fragment boundary
// 4 fragments -> 1+8+8+8 = 25 windows (pos 0..24). Fragments must be >=8 clk apart.
// rst starts a new stream.
reg [15:0] prev;
reg have_prev;
reg [31:0] pair;
reg [3:0] cnt;
reg busy;

always @(posedge clk)
begin
if(rst)
begin
window_valid <= 1'b0;
window <= 0;
prev <= 0;
have_prev <= 1'b0;
pair <= 0;
cnt <= 0;
busy <= 1'b0;
end
else
begin
window_valid <= 1'b0;
if(busy)
begin
window <= pair >> (16 - 2*cnt);
window_valid <= 1'b1;
if(cnt == 4'd8)
busy <= 1'b0;
cnt <= cnt + 1;
end
else if(fragment_valid)
begin
prev <= fragment;
if(!have_prev)
begin
have_prev <= 1'b1;
window <= fragment;
window_valid <= 1'b1;
end
else
begin
pair <= {prev, fragment};
window <= {prev, fragment} >> 14;
window_valid <= 1'b1;
cnt <= 4'd2;
busy <= 1'b1;
end
end
end
end

endmodule