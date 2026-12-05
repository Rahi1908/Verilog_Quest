module T3_genome_editor (input clk, input rst, input edit_request, input [63:0]genome_in, input [4:0]edit_position, input [7:0]replacement, output reg [63:0]genome_out, output reg edit_success, output reg done);

reg [5:0]temp= 6'd0;
reg [63:0] new_g;
always @(*) begin
new_g = genome_in;
temp = edit_position<<1;
new_g[63-temp -: 8] = replacement;
end

always @ (posedge clk)
begin
if(rst)
begin
genome_out<= 0;
edit_success <= 0 ;
done <=0;
end

else if(edit_request)
begin
if(edit_position<5'd29)
begin
genome_out <= new_g;
edit_success <= 1'b1;
end
else
begin
genome_out <= genome_in;
edit_success <= 1'b0;
end
done <= 1'b1;
end
else
done <= 1'b0;
end


endmodule