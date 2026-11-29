module ahb_sva (
    input wire        hclk,
    input wire        hresetn,

    // Master control inputs
    input wire        start,
    input wire        hgrant,
    input wire        hwrite_in,
    input wire [31:0] base_addr,
    input wire [31:0] wr_data,

    // Slave side inputs
    input wire        hready,
    input wire [1:0]  hresp,
    input wire [31:0] hrdata,

    // AHB master outputs
    input wire [31:0] haddr,
    input wire [31:0] hwdata,
    input wire        hwrite,
    input wire [1:0]  htrans,
    input wire [2:0]  hburst_out,
    input wire [2:0]  hsize_out,
    input wire [31:0] rd_data,
    input wire        burst_done,

    // Internal DUT signals
    input wire [2:0]  state
);

    default clocking def_clk @(posedge hclk);
    endclocking

    default disable iff (!hresetn);

    // NONSEQ or SEQ is on the bus
    wire active = htrans[1];

    // number of beats for the current burst type (0 = not fixed length)
    wire [4:0] exp_beats = (hburst_out == 3'b000)? 5'd1  :(hburst_out == 3'b010 || hburst_out == 3'b011)? 5'd4:(hburst_out == 3'b100 || hburst_out == 3'b101)? 5'd8:(hburst_out == 3'b110 || hburst_out == 3'b111)? 5'd16: 5'd0;

    wire [31:0] bytes     = 32'd1 << hsize_out;
    wire [31:0] wrap_mask = (bytes * exp_beats) - 32'd1;
    
    reg [4:0] beat_cnt;

    always @(posedge hclk or negedge hresetn) begin
        if (!hresetn)
            beat_cnt <= 5'd0;
        else if (active && hready)
            beat_cnt <= (htrans == 2'b10) ? 5'd1 : beat_cnt + 5'd1;
        else if (htrans == 2'b00)
            beat_cnt <= 5'd0;
    end

    property rst_bus_idle;
        @(posedge hclk) disable iff (1'b0)
        !hresetn |-> (htrans == 2'b00 && hwrite == 1'b0);
    endproperty

    assert property (rst_bus_idle)
        else begin $error("SVA ERROR: Bus is not IDLE during reset");
        end

    property ctrl_known;
        !$isunknown({htrans, haddr, hwrite, hburst_out, hsize_out, burst_done});
    endproperty

    assert property (ctrl_known)
        else begin 
			$error("SVA ERROR: X/Z on a control output");
        end

    property no_seq_after_idle;
        (htrans == 2'b11 || htrans == 2'b01) |-> ($past(htrans) != 2'b00);
    endproperty

    assert property (no_seq_after_idle)
        else begin 
			$error("SVA ERROR: SEQ/BUSY came right after IDLE, burst must start with NONSEQ");
        end

    // BUSY MUST BE FOLLOWED BY SEQ OR BUSY IN A FIXED BURST
    property busy_then_seq;
        ($past(htrans) == 2'b01 && $past(exp_beats) != 0) |-> (htrans == 2'b01 || htrans == 2'b11);
    endproperty

    assert property (busy_then_seq)
        else begin 
			$error("SVA ERROR: Fixed burst left BUSY into something other than SEQ/BUSY");
        end

    property single_one_beat;
        (htrans == 2'b10 && hburst_out == 3'b000 && hready) |=> (htrans != 2'b11);
    endproperty

    assert property (single_one_beat)
        else begin 
			$error("SVA ERROR: SEQ beat after a SINGLE transfer");
        end


    // TRANSFER CAN START ONLY WITH START AND GRANT
    property start_needs_grant;
		($past(htrans) == 2'b00 && htrans == 2'b10) |-> ($past(start) && $past(hgrant));
    endproperty

    assert property (start_needs_grant)
        else begin 
			$error("SVA ERROR: Transfer started without START and HGRANT");
        end

    property addr_stable_on_wait;
        (active && !hready) |=> $stable(haddr);
    endproperty

    assert property (addr_stable_on_wait)
        else begin 
			$error("SVA ERROR: HADDR changed while HREADY was low");
        end

    property ctrl_stable_on_wait;
        (active && !hready) |=> ($stable(hwrite) && $stable(hburst_out) && $stable(hsize_out));
    endproperty

    assert property (ctrl_stable_on_wait)
        else begin 
			$error("SVA ERROR: HWRITE/HBURST/HSIZE changed while HREADY was low");
        end
    
	property htrans_stable_on_wait;
        (active && !hready) |=> $stable(htrans);
    endproperty

    assert property (htrans_stable_on_wait)
        else begin 
			$error("SVA ERROR: HTRANS changed while HREADY was low");
        end

    // WAIT STATE: WRITE DATA MUST HOLD
    property hwdata_stable_on_wait;
        (hwrite && !hready) |=> $stable(hwdata);
    endproperty

    assert property (hwdata_stable_on_wait)
        else begin
			$error("SVA ERROR: HWDATA changed while HREADY was low");
        end


    // INSIDE A BURST, BURST TYPE / SIZE / DIRECTION MUST NOT CHANGE
    property burst_ctrl_constant;
        (htrans == 2'b11 || htrans == 2'b01) |-> ($stable(hburst_out) && $stable(hsize_out) && $stable(hwrite));
    endproperty

    assert property (burst_ctrl_constant)
        else begin
			$error("SVA ERROR: HBURST/HSIZE/HWRITE changed in the middle of a burst");
        end

   
    // HSIZE MUST FIT THE 32 BIT BUS
    property hsize_legal;
        active |-> (hsize_out <= 3'd2);
    endproperty

    assert property (hsize_legal)
        else begin 
			$error("SVA ERROR: HSIZE is wider than the 32 bit bus");
        end

    // INCR BURST: NEXT ADDRESS = PREVIOUS ADDRESS + SIZE
    property incr_next_addr;
        (htrans == 2'b11 && $past(active && hready) &&($past(hburst_out) == 3'b001 || $past(hburst_out) == 3'b011 ||$past(hburst_out) == 3'b101 || $past(hburst_out) == 3'b111))|-> (haddr == $past(haddr) + $past(bytes));
    endproperty

    assert property (incr_next_addr)
        else begin 
			$error("SVA ERROR: INCR burst address is not previous address + size");
        end
    
    property no_1kb_cross;
        (htrans == 2'b11 && $past(active && hready)) |-> (haddr[31:10] == $past(haddr[31:10]));
    endproperty

    assert property (no_1kb_cross)
        else begin 
			$error("SVA ERROR: Burst crossed a 1KB boundary");
        end

       // BURST MUST NOT SEND MORE BEATS THAN ITS TYPE ALLOWS
    property no_extra_beats;
        (htrans == 2'b11 && hready && exp_beats != 0) |-> (beat_cnt < exp_beats);
    endproperty

    assert property (no_extra_beats)
        else begin
			$error("SVA ERROR: More beats sent than the burst type allows");
        end

    property done_one_cycle;
        burst_done |=> !burst_done;
    endproperty

    assert property (done_one_cycle)
        else begin 
			$error("SVA ERROR: BURST_DONE remained HIGH for more than one clock cycle");
        end

    property idle_after_done;
        burst_done |-> ##[1:3] (htrans == 2'b00 || htrans == 2'b10);
    endproperty

    assert property (idle_after_done)
        else begin 
			$error("SVA ERROR: Bus still busy 3 cycles after BURST_DONE");
        end

	// FSM MUST BE IN A LEGAL STATE

    property fsm_legal;
        state inside {3'd0, 3'd1, 3'd2, 3'd3, 3'd4};
    endproperty

    assert property (fsm_legal)
        else begin
			$error("SVA ERROR: FSM is in an illegal state");
        end

   
    // FSM CAN LEAVE IDLE ONLY TO NONSEQ
    property fsm_idle_exit;
        (state == 3'd0) |=> (state == 3'd0 || state == 3'd1);
    endproperty

    assert property (fsm_idle_exit)
        else begin 
			$error("SVA ERROR: FSM left IDLE to a state other than NONSEQ");
        end

    // READ DATA MUST NOT BE X/Z WHEN A READ BEAT IS ACCEPTED

    property read_data_known;
        (active && hready && !hwrite) |-> !$isunknown(hrdata);
    endproperty

    assert property (read_data_known)
        else begin
			$error("SVA ERROR: HRDATA contains X/Z during an accepted READ beat");
        end

    endmodule

// attach to the DUT without touching the RTL
bind ahb_master_top ahb_sva u_ahb_sva (.*, .state(state));
