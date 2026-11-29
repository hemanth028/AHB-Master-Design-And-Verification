class ahb_cov;
  ahb_tx tx;

  covergroup cg_tx;
    option.per_instance = 1;
    cp_burst : coverpoint tx.hburst {
      	bins wrap4={3'b010}; 
	  	bins incr4={3'b011};
	  	bins wrap8={3'b100};
      	bins incr8={3'b101};
	  	bins wrap16={3'b110};
	  	bins incr16={3'b111};
      	bins single={3'b000}; 
	  }
    cp_size  : coverpoint tx.hsize  { 
		bins b={0};
		bins h={1};
		bins w={2};
		}
    cp_rw    : coverpoint tx.hwrite_in {
		bins rd={0};
		bins wr={1};
		}
    cp_resp  : coverpoint tx.hresp  {
		bins okay={0};
		bins err={1};
			}
	cp_align : coverpoint tx.base_addr[3:0] {
		bins a0={0};
		bins a4={4};
		bins a8={8};
		bins ac={12};
		}
    cp_kb    : coverpoint tx.base_addr[9:0] {
		bins near_end={[10'h3C0:10'h3FF]};
		bins start={[0:10'h03F]};
		}
    
    x_burst_rw   : cross cp_burst, cp_rw;
    x_burst_size : cross cp_burst, cp_size;
    x_burst_kb   : cross cp_burst, cp_kb;    
	x_burst_resp : cross cp_burst, cp_resp;
  endgroup

  function new();
    cg_tx = new();
  endfunction

  task run();
    forever begin
      mon2cov.get(tx);
      cg_tx.sample();
    end
  endtask
endclass
