module ahb_burst_ctrl(
    input  wire       hclk,
    input  wire       hresetn,
    input  wire       start,            input  wire       hready,
    input  wire [2:0] hburst,
    input  wire [2:0] fsm_state,
    input  wire [2:0] next,         
    output wire       burst_done
);

localparam NONSEQ = 3'b001;
localparam SEQ    = 3'b010;

reg [4:0] total_beat;
reg [4:0] beat_idx;                 
wire active = (fsm_state == NONSEQ) || (fsm_state == SEQ);

always @(*) begin
    case (hburst)
        3'b000       :        total_beat = 5'd1;    // SINGLE
        3'b010,3'b011:        total_beat = 5'd4;    // WRAP4 / INCR4
        3'b100,3'b101:        total_beat = 5'd8;    // WRAP8 / INCR8
        3'b110,3'b111:        total_beat = 5'd16;   // WRAP16 / INCR16
        default      :        total_beat = 5'd1;    // INCR (undefined length) treated as 1 beat
    endcase
end

assign burst_done = active && hready && (beat_idx == total_beat - 5'd1);

always @(posedge hclk or negedge hresetn) begin
    if (!hresetn)
        beat_idx <= 5'd0;
    else if (active) begin
        if (hready)
            beat_idx <= burst_done ? 5'd0 : beat_idx + 5'd1;
    end
    else
        beat_idx <= 5'd0;
end

endmodule
