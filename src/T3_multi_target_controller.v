// ============================================================================
// T3_multi_target_controller : find + edit + verify ALL eligible targets.
// Scans positions 0..24 in order on the CURRENT genome (post-edit), so edits that
// change bases of a later window are taken into account (overlap handling).
// After editing at p the scan continues at p+1 (never re-scans p, so a replacement
// that still matches the guide cannot loop forever).
//
// Reuses T3_guide_matcher (window of current genome vs guide), T3_genome_editor and
// T3_edit_verifier.   FSM: IDLE -> SCAN -> EDIT -> WEDIT -> VER -> WVER -> (SCAN | FIN)
//   * Each edit is verified before the next position is examined.
//   * Editor reject or verify fail -> halt immediately, all_pass=0, counts at that point.
//   * No target -> all_done with all counts 0 and all_pass=0.
//   * all_pass = 1 only if >=1 target found and every edit verified.
//   * all_done is a level, high until the next accepted start (start ignored while busy).
// ============================================================================
module T3_multi_target_controller (
    input  wire        clk,
    input  wire        rst,            // active-high, synchronous
    input  wire        start,
    input  wire [63:0] genome,
    input  wire [15:0] guide,
    input  wire [7:0]  replacement,
    input  wire [1:0]  threshold,
    output reg  [63:0] final_genome,
    output reg  [4:0]  targets_found,
    output reg  [4:0]  edits_applied,
    output reg  [4:0]  edits_verified,
    output reg         all_done,
    output reg         all_pass
);
    localparam S_IDLE = 3'd0, S_SCAN = 3'd1, S_EDIT = 3'd2,
               S_WEDIT = 3'd3, S_VER = 3'd4, S_WVER = 3'd5;

    reg [2:0]  state;
    reg [63:0] cur;                    // current (cumulatively edited) genome
    reg [15:0] guide_r;
    reg [7:0]  rep_r;
    reg [1:0]  thr_r;
    reg [4:0]  pos;                    // window / edit position being processed

    // window of the current genome starting at base 'pos'
    wire [63:0] shifted = cur >> (7'd48 - {1'b0, pos, 1'b0});
    wire [15:0] win     = shifted[15:0];
    wire [3:0]  mm;
    wire        match;
    T3_guide_matcher u_match (.guide(guide_r), .window(win), .threshold(thr_r),
                              .mismatch_count(mm), .match(match));

    wire [63:0] ed_out;
    wire        ed_ok, ed_done;
    T3_genome_editor u_edit (
        .clk(clk), .rst(rst), .edit_request(state == S_EDIT),
        .genome_in(cur), .edit_position(pos), .replacement(rep_r),
        .genome_out(ed_out), .edit_success(ed_ok), .done(ed_done)
    );

    wire        ver_pass, ver_done;
    wire [5:0]  ver_mm;
    T3_edit_verifier u_ver (
        .clk(clk), .rst(rst), .verify_request(state == S_VER),
        .genome_original(cur), .genome_edited(ed_out),
        .edit_position(pos), .replacement(rep_r),
        .verify_pass(ver_pass), .mismatch_count(ver_mm), .done(ver_done)
    );

    always @(posedge clk) begin
        if (rst) begin
            state          <= S_IDLE;
            cur            <= 64'd0;
            guide_r        <= 16'd0;
            rep_r          <= 8'd0;
            thr_r          <= 2'd0;
            pos            <= 5'd0;
            final_genome   <= 64'd0;
            targets_found  <= 5'd0;
            edits_applied  <= 5'd0;
            edits_verified <= 5'd0;
            all_done       <= 1'b0;
            all_pass       <= 1'b0;
        end else begin
            case (state)
                S_IDLE: if (start) begin
                    cur            <= genome;
                    guide_r        <= guide;
                    rep_r          <= replacement;
                    thr_r          <= threshold;
                    pos            <= 5'd0;
                    final_genome   <= genome;
                    targets_found  <= 5'd0;
                    edits_applied  <= 5'd0;
                    edits_verified <= 5'd0;
                    all_done       <= 1'b0;
                    all_pass       <= 1'b0;
                    state          <= S_SCAN;
                end
                S_SCAN: begin
                    if (match) begin
                        targets_found <= targets_found + 5'd1;
                        state         <= S_EDIT;
                    end else if (pos == 5'd24) begin       // scan finished
                        final_genome <= cur;
                        all_pass     <= (targets_found != 5'd0) && (edits_verified == targets_found);
                        all_done     <= 1'b1;
                        state        <= S_IDLE;
                    end else
                        pos <= pos + 5'd1;
                end
                S_EDIT:  state <= S_WEDIT;
                S_WEDIT: if (ed_done) begin
                    if (ed_ok) begin
                        edits_applied <= edits_applied + 5'd1;
                        state         <= S_VER;
                    end else begin                          // edit rejected: halt
                        final_genome <= cur;
                        all_pass     <= 1'b0;
                        all_done     <= 1'b1;
                        state        <= S_IDLE;
                    end
                end
                S_VER:   state <= S_WVER;
                S_WVER:  if (ver_done) begin
                    if (ver_pass) begin
                        edits_verified <= edits_verified + 5'd1;
                        cur            <= ed_out;           // cumulative edit
                        if (pos == 5'd24) begin
                            final_genome <= ed_out;
                            all_pass     <= 1'b1;           // every edit verified
                            all_done     <= 1'b1;
                            state        <= S_IDLE;
                        end else begin
                            pos   <= pos + 5'd1;            // continue after this position
                            state <= S_SCAN;
                        end
                    end else begin                          // verify failed: halt
                        final_genome <= cur;
                        all_pass     <= 1'b0;
                        all_done     <= 1'b1;
                        state        <= S_IDLE;
                    end
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule