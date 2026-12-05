module T3_edit_verifier (
input clk,
input rst,
input verify_request,
input [63:0] genome_original,
input [63:0] genome_edited,
input [4:0] edit_position,
input [7:0] replacement,
output reg verify_pass,
output reg [5:0] mismatch_count,
output reg done
);

reg [5:0]temp = 0;
reg [63:0] new_g;
reg [5:0] cnt;
integer i = 0;
always @(*) begin
new_g = genome_original;
temp = edit_position<<1;
if(edit_position < 5'd29)
new_g[63-temp -: 8] = replacement;
cnt = 0;
for(i = 0; i < 63; i = i + 2)
cnt = cnt + (new_g[i +: 2] != genome_edited[i +: 2]);
end

always @ (posedge clk)
begin
if(rst)
begin
verify_pass <= 0;
mismatch_count <= 0;
done <= 0; 
end

else if(verify_request)
begin
mismatch_count <= cnt;
verify_pass <= (cnt == 0);
done <= 1'b1;
end

else
done <= 1'b0;

end


endmodule