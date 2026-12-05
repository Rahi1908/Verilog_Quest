module T3_target_locator(input wire clk,
input wire rst,
input wire start,
input wire [63:0] genome,
input wire [15:0] guide,
input wire [1:0] threshold,
output reg target_found,
output reg [4:0]target_position,
output reg [3:0] mismatch_count,
output reg done
);

// genome is fed as 4 fragments -> window generator -> guide matcher
// window index counted on every window_valid; first match = leftmost target
reg [63:0] g_r;
reg [15:0] guide_r;
reg [1:0] thr_r;
reg running;
reg [5:0] t;
reg [4:0] win_idx;

wire start_pulse = start & ~running;
wire gen_rst = rst | start_pulse;
wire frag_valid = running && (t[2:0] == 3'd0) && (t < 6'd32);
wire [15:0] frag = g_r >> (48 - 16*t[4:3]);

wire [15:0] win;
wire win_valid;
wire [3:0] mm;
wire match;

T3_genome_window_generator u_gen (.clk(clk), .rst(gen_rst), .fragment(frag), .fragment_valid(frag_valid), .window(win), .window_valid(win_valid));

T3_guide_matcher u_match (.guide(guide_r), .window(win), .threshold(thr_r), .mismatch_count(mm), .match(match));

always @(posedge clk)
begin
if(rst) begin
target_found <= 1'b0;
target_position <= 5'd0;
mismatch_count <= 4'd0 ;
done <= 1'b0;
running <= 1'b0;
t <= 0;
win_idx <= 0;
g_r <= 0;
guide_r <= 0;
thr_r <= 0;
end

else if(start_pulse) begin
g_r <= genome;
guide_r <= guide;
thr_r <= threshold;
running <= 1'b1;
t <= 0;
win_idx <= 0;
target_found <= 1'b0;
target_position <= 5'd0;
mismatch_count <= 4'd0;
done <= 1'b0;
end

else if(running) begin
t <= t + 1;
if(win_valid) begin
win_idx <= win_idx + 1;
if(match) begin
target_found <= 1'b1;
target_position <= win_idx;
mismatch_count <= mm;
done <= 1'b1;
running <= 1'b0;
end
else if(win_idx == 5'd24) begin
done <= 1'b1;
running <= 1'b0;
end
end
end

end

endmodule