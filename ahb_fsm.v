module ahb_master_fsm(
    input  wire        hclk,
    input  wire        hresetn,
    input  wire        burst_done,       input  wire        hgrant,
    input  wire [1:0]  hresp,
    input  wire [2:0]  hburst,       
    input  wire [31:0] hrdata,
    input  wire        hready,
    input  wire        start,
    input  wire        hwrite_in,
    input  wire [31:0] wr_data,

    output reg         hwrite,
    output reg  [1:0]  htrans,
    output reg  [31:0] hwdata,
    output reg  [2:0]  state,
    output reg  [2:0]  next,
    output reg  [31:0] rd_data
);

localparam IDLE   = 3'b000;
localparam NONSEQ = 3'b001;
localparam SEQ    = 3'b010;
localparam BUSY   = 3'b011;  
localparam ERROR  = 3'b100;

wire active = (state == NONSEQ) || (state == SEQ);
reg  rd_phase;                


always @(posedge hclk or negedge hresetn) begin
    if (!hresetn) state <= IDLE;
    else          state <= next;
end

always @(*) begin
    next = state;
    case (state)
        IDLE:   if (start && hgrant) next = NONSEQ;
        NONSEQ,SEQ: begin
            if (hresp == 2'b01)
				next = ERROR;
			else if (burst_done)
				next = IDLE;
			else if (state == NONSEQ && hready)
				next = SEQ; 
		end
        ERROR:  next = IDLE;
        default: next = IDLE;
    endcase
end

always @(*) begin
    case (state)
        NONSEQ:  htrans = 2'b10;
        SEQ:     htrans = 2'b11;
        BUSY:    htrans = 2'b01;
        default: htrans = 2'b00;
    endcase
end

always @(posedge hclk or negedge hresetn) begin
    if (!hresetn) hwrite <= 1'b0;
    else if (state == IDLE && start && hgrant) hwrite <= hwrite_in;
end

always @(posedge hclk or negedge hresetn) begin
    if (!hresetn) hwdata <= 32'd0;
    else if (active && hready && hwrite) hwdata <= wr_data;
end

always @(posedge hclk or negedge hresetn) begin
    if (!hresetn) begin
        rd_phase <= 1'b0;
        rd_data  <= 32'd0;
    end else if (hready) begin
        if (rd_phase && hresp == 2'b00) rd_data <= hrdata;
        rd_phase <= active && !hwrite;
    end
end

endmodule
