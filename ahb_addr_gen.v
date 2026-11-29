module ahb_addr_gen(
    input  wire        hclk,
    input  wire        start,        
	input  wire        hresetn,
    input  wire [2:0]  state,
    input  wire [31:0] base_addr,
    input  wire        hready,
    input  wire [2:0]  hburst,
    input  wire [2:0]  hsize,
    input  wire        burst_done,
    output wire [31:0] haddr
);

localparam IDLE   = 3'b000;
localparam NONSEQ = 3'b001;
localparam SEQ    = 3'b010;

wire [31:0] num_bytes = (32'h1 << hsize);

reg [4:0] burst_length;
reg       wrap;

always @(*) begin
    wrap         = 1'b0;
    burst_length = 5'd1;
    case (hburst)
        3'b010: begin burst_length = 5'd4;  wrap = 1'b1; end   // WRAP4
        3'b011: begin burst_length = 5'd4;               end   // INCR4
        3'b100: begin burst_length = 5'd8;  wrap = 1'b1; end   // WRAP8
        3'b101: begin burst_length = 5'd8;               end   // INCR8
        3'b110: begin burst_length = 5'd16; wrap = 1'b1; end   // WRAP16
        3'b111: begin burst_length = 5'd16;              end   // INCR16
        default: begin burst_length = 5'd1;              end   // SINGLE / INCR
    endcase
end

reg  [31:0] current_addr;
wire [31:0] wrap_bound = (num_bytes * burst_length) - 32'd1;
wire [31:0] incr_addr  = current_addr + num_bytes;
wire [31:0] next_addr  = wrap ? ((current_addr & ~wrap_bound) | (incr_addr & wrap_bound))
                              : incr_addr;

always @(posedge hclk or negedge hresetn) begin
    if (!hresetn)
        current_addr <= 32'd0;
   	else if (state == IDLE && start)
    	current_addr <= base_addr;
	else if ((state == NONSEQ || state == SEQ) && hready && !burst_done)
        current_addr <= next_addr;
end

assign haddr = current_addr;

endmodule
