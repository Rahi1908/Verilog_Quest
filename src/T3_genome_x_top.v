// ============================================================================
// T3_genome_x_top : single-target pipeline  search -> edit -> verify
// Uses Round-1 modules: T3_target_locator (which contains T3_genome_window_generator
// and T3_guide_matcher), T3_genome_editor, T3_edit_verifier.
//
// FSM:  IDLE -> SSTART -> SEARCH -> EDIT -> WEDIT -> VER -> WVER -> IDLE
//   * start is only accepted in IDLE (ignored while busy); inputs are latched on start.
//   * pipeline_done is a level: goes high when results are valid and stays high
//     until the next accepted start (so it is always >= 1 cycle wide).
//   * No target found  -> Edit/Verify skipped, done=1, pass=0, edited_genome=original.
//   * Editor rejects   -> error=1, done=1, pass=0.
//   * Locator always ends (max window 24), editor/verifier always answer in 1 clk,
//     so the pipeline cannot stall. rst returns to IDLE at any time.
// status = {2'b00, error, verify_pass, edit_success, target_found, phase[1:0]}
//   phase while running: 01 search, 10 edit, 11 verify. When finished it keeps the
//   last phase reached (00 only when idle after reset / nothing started).
// ============================================================================
module T3_genome_x_top (
    input  wire        clk,
    input  wire        rst,            // active-high, synchronous
    input  wire        start,
    input  wire [63:0] genome,
    input  wire [15:0] guide,
    input  wire [7:0]  replacement,
    input  wire [1:0]  threshold,
    output reg  [63:0] edited_genome,
    output reg         pipeline_done,
    output reg         pipeline_pass,
    output reg  [4:0]  target_position,
    output reg         target_found,
    output reg  [7:0]  status
);
    localparam S_IDLE   = 3'd0,
               S_SSTART = 3'd1,
               S_SEARCH = 3'd2,
               S_EDIT   = 3'd3,
               S_WEDIT  = 3'd4,
               S_VER    = 3'd5,
               S_WVER   = 3'd6;

    reg [2:0]  state;
    reg [63:0] g_r;
    reg [15:0] guide_r;
    reg [7:0]  rep_r;
    reg [1:0]  thr_r;
    reg [1:0]  phase;
    reg        f_edit, f_ver, f_err;

    // ---------------- Round-1 module instances ----------------
    wire        loc_found, loc_done;
    wire [4:0]  loc_pos;
    wire [3:0]  loc_mm;
    T3_target_locator u_loc (
        .clk(clk), .rst(rst), .start(state == S_SSTART),
        .genome(g_r), .guide(guide_r), .threshold(thr_r),
        .target_found(loc_found), .target_position(loc_pos),
        .mismatch_count(loc_mm), .done(loc_done)
    );

    wire [63:0] ed_out;
    wire        ed_ok, ed_done;
    T3_genome_editor u_edit (
        .clk(clk), .rst(rst), .edit_request(state == S_EDIT),
        .genome_in(g_r), .edit_position(target_position), .replacement(rep_r),
        .genome_out(ed_out), .edit_success(ed_ok), .done(ed_done)
    );

    wire        ver_pass, ver_done;
    wire [5:0]  ver_mm;
    T3_edit_verifier u_ver (
        .clk(clk), .rst(rst), .verify_request(state == S_VER),
        .genome_original(g_r), .genome_edited(ed_out),
        .edit_position(target_position), .replacement(rep_r),
        .verify_pass(ver_pass), .mismatch_count(ver_mm), .done(ver_done)
    );

    // ---------------- control FSM ----------------
    always @(posedge clk) begin
        if (rst) begin
            state           <= S_IDLE;
            g_r             <= 64'd0;
            guide_r         <= 16'd0;
            rep_r           <= 8'd0;
            thr_r           <= 2'd0;
            phase           <= 2'b00;
            f_edit          <= 1'b0;
            f_ver           <= 1'b0;
            f_err           <= 1'b0;
            edited_genome   <= 64'd0;
            pipeline_done   <= 1'b0;
            pipeline_pass   <= 1'b0;
            target_position <= 5'd0;
            target_found    <= 1'b0;
        end else begin
            case (state)
                S_IDLE: if (start) begin
                    g_r             <= genome;
                    guide_r         <= guide;
                    rep_r           <= replacement;
                    thr_r           <= threshold;
                    edited_genome   <= 64'd0;
                    pipeline_done   <= 1'b0;
                    pipeline_pass   <= 1'b0;
                    target_position <= 5'd0;
                    target_found    <= 1'b0;
                    f_edit          <= 1'b0;
                    f_ver           <= 1'b0;
                    f_err           <= 1'b0;
                    phase           <= 2'b01;
                    state           <= S_SSTART;
                end
                S_SSTART: state <= S_SEARCH;           // locator latches inputs on this edge
                S_SEARCH: if (loc_done) begin
                    if (loc_found) begin
                        target_found    <= 1'b1;
                        target_position <= loc_pos;
                        phase           <= 2'b10;
                        state           <= S_EDIT;
                    end else begin                      // nothing to edit: skip edit/verify
                        edited_genome   <= g_r;
                        pipeline_done   <= 1'b1;
                        state           <= S_IDLE;
                    end
                end
                S_EDIT: state <= S_WEDIT;               // edit_request is high this cycle
                S_WEDIT: if (ed_done) begin
                    if (ed_ok) begin
                        f_edit <= 1'b1;
                        phase  <= 2'b11;
                        state  <= S_VER;
                    end else begin                      // editor rejected the position
                        f_err         <= 1'b1;
                        edited_genome <= g_r;
                        pipeline_done <= 1'b1;
                        state         <= S_IDLE;
                    end
                end
                S_VER: state <= S_WVER;                 // verify_request is high this cycle
                S_WVER: if (ver_done) begin
                    f_ver         <= ver_pass;
                    f_err         <= ~ver_pass;
                    pipeline_pass <= ver_pass;
                    edited_genome <= ed_out;
                    pipeline_done <= 1'b1;
                    state         <= S_IDLE;
                end
                default: state <= S_IDLE;
            endcase
        end
    end

    always @(*) status = {2'b00, f_err, f_ver, f_edit, target_found, phase};
endmodule